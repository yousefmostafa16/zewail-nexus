using Microsoft.Data.SqlClient;
using ZewailNexus.API.Data;
using ZewailNexus.API.DTOs;
using ZewailNexus.API.Models;
using ZewailNexus.API.Services;

namespace ZewailNexus.API.Repositories;

public sealed class ResearchRepository(SqlStore db)
{
    private static SqlParameter[] Identity(Actor actor) => [P.Int("@ActorID", actor.UserId), P.Text("@Role", actor.Role, 16)];
    private static SqlParameter[] Id(int id) => [P.Int("@ID", id)];
    private static SqlParameter[] ProjectId(int id) => [P.Int("@ProjectID", id)];
    private static Row Required(List<Row> rows, string name) => rows.FirstOrDefault() ?? throw ApiException.NotFound(name);

    private async Task ActiveAsync(int id, string role, DbSession session, CancellationToken ct)
    {
        var user = Required(await db.ReadAsync(SqlQueries.UserById, [P.Int("@UserID", id)], session, ct), "Account");
        if (user.Text("Role") != role || user.Text("AccountStatus") != "Active") throw ApiException.Conflict("The required academic account is not active.");
    }

    private async Task<Row> LockOwnedAsync(Actor actor, int id, DbSession session, CancellationToken ct)
    {
        var p = Required(await db.ReadAsync(SqlQueries.LockProject, ProjectId(id), session, ct), "Research project");
        if (actor.Role != "Professor" || p.Int("SupervisorUserID") != actor.UserId) throw ApiException.Forbidden();
        await ActiveAsync(actor.UserId, "Professor", session, ct);
        return p;
    }

    private Task<object?> OccupancyAsync(int projectId, DbSession session, CancellationToken ct) => db.ScalarAsync(SqlQueries.ProjectOccupancy, ProjectId(projectId), session, ct);

    public Task<List<Row>> ProjectsAsync(Actor actor, ProjectSearchRequest search, int? id, CancellationToken ct) =>
        db.ReadAsync(SqlQueries.Projects,
            [.. Identity(actor), P.Int("@ID", id), P.Text("@Search", "%" + (search.Search?.Trim() ?? "") + "%", 500),
             P.Int("@DepartmentID", search.DepartmentId), P.Int("@AreaID", search.AreaId), P.Text("@Status", search.Status, 16),
             P.Text("@Criteria", search.Criteria is null ? null : "%" + search.Criteria.Trim() + "%", 500),
             P.Int("@Offset", search.Offset), P.Int("@PageSize", search.PageSize)], ct: ct);

    public async Task<object> ProjectDetailsAsync(Actor actor, int id, CancellationToken ct)
    {
        var p = Required(await ProjectsAsync(actor, new ProjectSearchRequest(), id, ct), "Research project");
        return new
        {
            project = p,
            areas = await db.ReadAsync(SqlQueries.ProjectAreas, ProjectId(id), ct: ct),
            requirements = await db.ReadAsync(SqlQueries.Requirements, ProjectId(id), ct: ct)
        };
    }

    private static void ValidateProject(ProjectRequest request, bool open)
    {
        if (request.EndDate is not null && (request.StartDate is null || request.EndDate < request.StartDate))
            throw new ApiException(400, "EndDate requires a StartDate and cannot precede it.");
        if (request.AreaIds.Length > 50 || request.AreaIds.Any(x => x < 1)) throw new ApiException(400, "Select at most 50 existing research areas.");
        if (open && (request.ApplicationDeadline is null || BusinessRules.Utc(request.ApplicationDeadline.Value) <= DateTime.UtcNow || request.StartDate is null || request.AreaIds.Length == 0))
            throw ApiException.Conflict("Open recruitment requires a future deadline, a start date and at least one research area.");
    }

    private static SqlParameter[] ProjectArgs(Actor actor, int? id, ProjectRequest r) =>
        [P.Int("@ProjectID", id), P.Int("@ActorID", actor.UserId), P.Text("@Title", r.Title.Trim(), 240), P.Text("@Description", r.Description.Trim(), -1),
         P.Int("@Capacity", r.PositionCapacity), P.Time("@Deadline", r.ApplicationDeadline is null ? null : BusinessRules.Utc(r.ApplicationDeadline.Value)),
         P.Date("@StartDate", r.StartDate), P.Date("@EndDate", r.EndDate), P.Int("@DepartmentID", r.DepartmentId)];

    public async Task<int> SaveProjectAsync(Actor actor, int? id, ProjectRequest request, CancellationToken ct)
    {
        await using var session = await db.BeginAsync(ct);
        Row? existing = id is null ? null : await LockOwnedAsync(actor, id.Value, session, ct);
        if (existing is not null) BusinessRules.Writable(existing.Text("ProjectStatus"));
        else await ActiveAsync(actor.UserId, "Professor", session, ct);
        ValidateProject(request, existing?.Text("ProjectStatus") == "Open");
        if (id is not null) BusinessRules.Capacity(request.PositionCapacity, Convert.ToInt32(await OccupancyAsync(id.Value, session, ct)));
        var projectId = id ?? Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateProject, ProjectArgs(actor, null, request), session, ct));
        if (id is not null)
        {
            await db.WriteAsync(SqlQueries.UpdateProject, ProjectArgs(actor, id, request), session, ct);
            await db.WriteAsync(SqlQueries.DeleteProjectAreas, ProjectId(projectId), session, ct);
        }
        foreach (var area in request.AreaIds.Distinct()) await db.WriteAsync(SqlQueries.InsertProjectArea,
            [P.Int("@ProjectID", projectId), P.Int("@AreaID", area)], session, ct);
        await session.CommitAsync(ct);
        return projectId;
    }

    public async Task<int> RequirementAsync(Actor actor, int projectId, int? id, RequirementRequest? request, CancellationToken ct)
    {
        await using var session = await db.BeginAsync(ct);
        var project = await LockOwnedAsync(actor, projectId, session, ct);
        BusinessRules.Writable(project.Text("ProjectStatus"));
        var args = new[] { P.Int("@ID", id), P.Int("@ProjectID", projectId), P.Text("@Type", request?.RequirementType, 16), P.Text("@Text", request?.CriterionText.Trim(), -1), P.Bit("@Mandatory", request?.IsMandatory ?? false) };
        int result;
        if (request is null)
        {
            if (await db.WriteAsync(SqlQueries.DeleteRequirement, args, session, ct) != 1) throw ApiException.NotFound("Eligibility criterion");
            result = id!.Value;
        }
        else if (id is null) result = Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateRequirement, args, session, ct));
        else
        {
            if (await db.WriteAsync(SqlQueries.UpdateRequirement, args, session, ct) != 1) throw ApiException.NotFound("Eligibility criterion");
            result = id.Value;
        }
        await session.CommitAsync(ct);
        return result;
    }

    private async Task EnsureClosureTimeAsync(int projectId, DateTime now, DbSession session, CancellationToken ct)
    {
        var latestSubmission = await db.ScalarAsync(SqlQueries.LatestProjectSubmission, ProjectId(projectId), session, ct);
        var latestJoin = await db.ScalarAsync(SqlQueries.LatestProjectJoin, ProjectId(projectId), session, ct);
        if ((latestSubmission is DateTime submission && submission >= now) || (latestJoin is DateTime joined && joined >= now))
            throw ApiException.Conflict("Closure must follow every recorded submission and participation start. Retry after the current instant.");
    }

    public async Task ProjectStatusAsync(Actor actor, int id, string status, CancellationToken ct)
    {
        await using var session = await db.BeginAsync(ct);
        var project = await LockOwnedAsync(actor, id, session, ct);
        BusinessRules.CheckTransition(project.Text("ProjectStatus"), status);
        var visibility = project.Text("Visibility");
        var now = DateTime.UtcNow;
        if (status == "Open")
        {
            if (project.Date("ApplicationDeadline") is not DateTime deadline || deadline <= now || project["StartDate"] is null ||
                (await db.ReadAsync(SqlQueries.ProjectAreas, ProjectId(id), session, ct)).Count == 0)
                throw ApiException.Conflict("Publication requires a future deadline, a start date and at least one classification.");
            visibility = "Visible";
        }
        if (status is "Completed" or "Cancelled")
        {
            await EnsureClosureTimeAsync(id, now, session, ct);
            await db.WriteAsync(SqlQueries.CloseProjectMemberships, [P.Int("@ProjectID", id), P.Time("@Now", now)], session, ct);
            await db.WriteAsync(SqlQueries.CancelProjectTasks, ProjectId(id), session, ct);
            await db.WriteAsync(SqlQueries.ArchiveProjectTeams, ProjectId(id), session, ct);
        }
        await db.WriteAsync(SqlQueries.UpdateProjectLifecycle, [P.Int("@ProjectID", id), P.Text("@Status", status, 16), P.Text("@Visibility", visibility, 16)], session, ct);
        await session.CommitAsync(ct);
    }

    public async Task VisibilityAsync(int id, string visibility, CancellationToken ct)
    {
        await using var session = await db.BeginAsync(ct);
        Required(await db.ReadAsync(SqlQueries.LockProject, ProjectId(id), session, ct), "Research project");
        await db.WriteAsync(SqlQueries.SetVisibility, [P.Int("@ProjectID", id), P.Text("@Visibility", visibility, 16)], session, ct);
        await session.CommitAsync(ct);
    }

    public Task<List<Row>> ApplicationsAsync(Actor actor, int? projectId, string? status, PageRequestBase page, CancellationToken ct) =>
        db.ReadAsync(SqlQueries.Applications, [.. Identity(actor), P.Int("@ProjectID", projectId), P.Text("@Status", status, 16), P.Int("@Offset", page.Offset), P.Int("@PageSize", page.PageSize)], ct: ct);

    public async Task<int> ApplyAsync(Actor actor, int projectId, ApplyRequest request, CancellationToken ct)
    {
        await using var session = await db.BeginAsync(ct);
        var project = Required(await db.ReadAsync(SqlQueries.LockProject, ProjectId(projectId), session, ct), "Research project");
        await ActiveAsync(actor.UserId, "Student", session, ct);
        var now = DateTime.UtcNow;
        if (project.Text("Visibility") != "Visible" || project.Text("ProjectStatus") != "Open" || project.Date("ApplicationDeadline") is not DateTime deadline || deadline <= now)
            throw ApiException.Conflict("The project is not accepting applications.");
        var id = Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateApplication,
            [P.Int("@ActorID", actor.UserId), P.Int("@ProjectID", projectId), P.Time("@Now", now), P.Text("@Motivation", request.Motivation.Trim(), -1), P.Text("@URI", BusinessRules.HttpUri(request.SupportingDocumentUri), 2048)], session, ct));
        await session.CommitAsync(ct);
        return id;
    }

    public async Task WithdrawAsync(Actor actor, int id, CancellationToken ct)
    {
        var located = Required(await db.ReadAsync(SqlQueries.ApplicationById, Id(id), ct: ct), "Application");
        await using var session = await db.BeginAsync(ct);
        Required(await db.ReadAsync(SqlQueries.LockProject, ProjectId(located.Int("ProjectID")), session, ct), "Research project");
        var app = Required(await db.ReadAsync(SqlQueries.LockApplication, Id(id), session, ct), "Application");
        if (app.Int("StudentUserID") != actor.UserId) throw ApiException.Forbidden();
        if (app.Text("ApplicationStatus") != "Pending") throw ApiException.Conflict("Only pending candidacies can be withdrawn.");
        await db.WriteAsync(SqlQueries.WithdrawApplication, [P.Int("@ID", id), P.Int("@ActorID", actor.UserId)], session, ct);
        await session.CommitAsync(ct);
    }

    public async Task DecideAsync(Actor actor, int id, DecisionRequest request, CancellationToken ct)
    {
        var located = Required(await db.ReadAsync(SqlQueries.ApplicationById, Id(id), ct: ct), "Application");
        await using var session = await db.BeginAsync(ct);
        var projectId = located.Int("ProjectID");
        var project = await LockOwnedAsync(actor, projectId, session, ct);
        var app = Required(await db.ReadAsync(SqlQueries.LockApplication, Id(id), session, ct), "Application");
        if (app.Text("ApplicationStatus") != "Pending") throw ApiException.Conflict("Only pending applications can receive an admission decision.");
        if (project.Text("Visibility") != "Visible" || project.Text("ProjectStatus") is not ("Open" or "Closed" or "InProgress"))
            throw ApiException.Conflict("Admissions are not available for this project.");
        var now = DateTime.UtcNow;
        if (request.Status == "Accepted")
        {
            if (!request.EligibilityConfirmed || request.TeamId is null) throw new ApiException(400, "Acceptance requires confirmed mandatory eligibility and a placement team.");
            await ActiveAsync(app.Int("StudentUserID"), "Student", session, ct);
            await CheckPlacementAsync(project, app.Int("StudentUserID"), request.TeamId.Value, now, session, ct);
            await db.ScalarAsync(SqlQueries.CreateMembership, [P.Time("@Now", now), P.Text("@MembershipRole", "Member", 16), P.Int("@StudentID", app.Int("StudentUserID")), P.Int("@TeamID", request.TeamId)], session, ct);
        }
        await db.WriteAsync(SqlQueries.DecideApplication,
            [P.Int("@ID", id), P.Int("@ActorID", actor.UserId), P.Text("@Status", request.Status, 16), P.Time("@Now", now), P.Text("@Note", request.DecisionNote.Trim(), -1)], session, ct);
        await session.CommitAsync(ct);
    }

    private async Task CheckPlacementAsync(Row project, int studentId, int teamId, DateTime now, DbSession session, CancellationToken ct)
    {
        var team = Required(await db.ReadAsync(SqlQueries.TeamById, Id(teamId), session, ct), "Research team");
        if (team.Int("ProjectID") != project.Int("ProjectID") || team.Text("TeamStatus") != "Active")
            throw ApiException.Conflict("Placement requires an active team in this project.");
        if ((await db.ReadAsync(SqlQueries.CurrentStudentMembership, [P.Int("@ProjectID", project.Int("ProjectID")), P.Int("@StudentID", studentId), P.Time("@Now", now)], session, ct)).Count != 0)
            throw ApiException.Conflict("The student already participates in this project; intervals cannot overlap.");
        if (Convert.ToInt32(await OccupancyAsync(project.Int("ProjectID"), session, ct)) >= project.Int("PositionCapacity"))
            throw ApiException.Conflict("No position is available. The pending application is unchanged.");
    }

    public async Task<object> WorkspaceAsync(Actor actor, int id, CancellationToken ct)
    {
        var project = Required(await ProjectsAsync(actor, new ProjectSearchRequest(), id, ct), "Research project");
        var members = await db.ReadAsync(SqlQueries.Memberships, ProjectId(id), ct: ct);
        if (actor.Role == "Student" && !members.Any(m => m.Int("StudentUserID") == actor.UserId)) throw ApiException.Forbidden();
        return new { project, teams = await db.ReadAsync(SqlQueries.Teams, ProjectId(id), ct: ct), memberships = members,
            milestones = await db.ReadAsync(SqlQueries.Milestones, ProjectId(id), ct: ct),
            tasks = await TasksAsync(actor, id, null, new PageRequestBase { PageSize = 100 }, ct) };
    }

    public async Task<int> CreateTeamAsync(Actor actor, int projectId, TeamRequest request, CancellationToken ct)
    {
        await using var session = await db.BeginAsync(ct);
        var project = await LockOwnedAsync(actor, projectId, session, ct);
        BusinessRules.Writable(project.Text("ProjectStatus"));
        var id = Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateTeam,
            [P.Text("@Name", request.TeamName.Trim(), 160), P.Time("@Now", DateTime.UtcNow), P.Int("@ProjectID", projectId)], session, ct));
        await session.CommitAsync(ct);
        return id;
    }

    public async Task<int> RejoinAsync(Actor actor, int teamId, MembershipRequest request, CancellationToken ct)
    {
        var team = Required(await db.ReadAsync(SqlQueries.TeamById, Id(teamId), ct: ct), "Research team");
        await using var session = await db.BeginAsync(ct);
        var projectId = team.Int("ProjectID");
        var project = await LockOwnedAsync(actor, projectId, session, ct);
        if (project.Text("Visibility") != "Visible" || project.Text("ProjectStatus") is not ("Open" or "Closed" or "InProgress"))
            throw ApiException.Conflict("The project cannot admit returning participants.");
        await ActiveAsync(request.StudentId, "Student", session, ct);
        var now = DateTime.UtcNow;
        var accepted = Required(await db.ReadAsync(SqlQueries.AcceptedApplication, [P.Int("@StudentID", request.StudentId), P.Int("@ProjectID", projectId)], session, ct), "Accepted application");
        if (accepted.Date("ReviewedAt") > now || !(await db.ReadAsync(SqlQueries.Memberships, ProjectId(projectId), session, ct)).Any(m => m.Int("StudentUserID") == request.StudentId && m.Date("LeftAt") is not null))
            throw ApiException.Conflict("Rejoining requires an accepted candidacy and an ended participation interval.");
        await CheckPlacementAsync(project, request.StudentId, teamId, now, session, ct);
        var id = Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateMembership,
            [P.Time("@Now", now), P.Text("@MembershipRole", request.MembershipRole, 16), P.Int("@StudentID", request.StudentId), P.Int("@TeamID", teamId)], session, ct));
        await session.CommitAsync(ct);
        return id;
    }

    public async Task EndMembershipAsync(Actor actor, int id, CancellationToken ct)
    {
        var located = Required(await db.ReadAsync(SqlQueries.MembershipById, Id(id), ct: ct), "Membership");
        await using var session = await db.BeginAsync(ct);
        await LockOwnedAsync(actor, located.Int("ProjectID"), session, ct);
        var membership = Required(await db.ReadAsync(SqlQueries.MembershipById, Id(id), session, ct), "Membership");
        if (membership.Date("LeftAt") is not null) throw ApiException.Conflict("This participation interval has already ended.");
        var now = DateTime.UtcNow;
        await EnsureClosureTimeAsync(located.Int("ProjectID"), now, session, ct);
        await db.WriteAsync(SqlQueries.EndMembership, [P.Int("@ID", id), P.Time("@Now", now)], session, ct);
        await session.CommitAsync(ct);
    }

    public async Task ArchiveTeamAsync(Actor actor, int id, CancellationToken ct)
    {
        var team = Required(await db.ReadAsync(SqlQueries.TeamById, Id(id), ct: ct), "Research team");
        await using var session = await db.BeginAsync(ct);
        await LockOwnedAsync(actor, team.Int("ProjectID"), session, ct);
        var now = DateTime.UtcNow;
        await EnsureClosureTimeAsync(team.Int("ProjectID"), now, session, ct);
        await db.WriteAsync(SqlQueries.CloseTeamMemberships, [P.Int("@ID", id), P.Time("@Now", now)], session, ct);
        await db.WriteAsync(SqlQueries.CancelTeamTasks, Id(id), session, ct);
        await db.WriteAsync(SqlQueries.ArchiveTeam, Id(id), session, ct);
        await session.CommitAsync(ct);
    }

    public async Task<int> SaveMilestoneAsync(Actor actor, int projectId, int? id, MilestoneRequest request, CancellationToken ct)
    {
        await using var session = await db.BeginAsync(ct);
        var project = await LockOwnedAsync(actor, projectId, session, ct);
        BusinessRules.Writable(project.Text("ProjectStatus"));
        if (id is not null && Required(await db.ReadAsync(SqlQueries.MilestoneById, Id(id.Value), session, ct), "Milestone").Int("ProjectID") != projectId) throw ApiException.Forbidden();
        var args = new[] { P.Int("@ID", id), P.Int("@ProjectID", projectId), P.Text("@Title", request.Title.Trim(), 240), P.Text("@Description", request.Description, -1), P.Time("@DueAt", BusinessRules.Utc(request.DueAt)) };
        var result = id ?? Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateMilestone, args, session, ct));
        if (id is not null) await db.WriteAsync(SqlQueries.UpdateMilestone, args, session, ct);
        await session.CommitAsync(ct);
        return result;
    }

    public async Task<Row> MilestoneAsync(int id, CancellationToken ct) => Required(await db.ReadAsync(SqlQueries.MilestoneById, Id(id), ct: ct), "Milestone");
    public async Task CompleteMilestoneAsync(Actor actor, int id, CancellationToken ct)
    {
        var m = await MilestoneAsync(id, ct);
        await using var session = await db.BeginAsync(ct);
        await LockOwnedAsync(actor, m.Int("ProjectID"), session, ct);
        await db.WriteAsync(SqlQueries.CompleteMilestone, [P.Int("@ID", id), P.Time("@Now", DateTime.UtcNow)], session, ct);
        await session.CommitAsync(ct);
    }

    public Task<List<Row>> TasksAsync(Actor actor, int? projectId, int? id, PageRequestBase page, CancellationToken ct) =>
        db.ReadAsync(SqlQueries.Tasks, [.. Identity(actor), P.Int("@ProjectID", projectId), P.Int("@ID", id), P.Int("@Offset", page.Offset), P.Int("@PageSize", page.PageSize)], ct: ct);

    public async Task<int> SaveTaskAsync(Actor actor, int projectId, int? id, TaskRequest request, CancellationToken ct)
    {
        await using var session = await db.BeginAsync(ct);
        var project = await LockOwnedAsync(actor, projectId, session, ct);
        BusinessRules.Writable(project.Text("ProjectStatus"));
        var now = DateTime.UtcNow;
        Row? old = null;
        if (id is not null)
        {
            old = Required(await db.ReadAsync(SqlQueries.TaskById, Id(id.Value), session, ct), "Task");
            if (old.Int("ProjectID") != projectId) throw ApiException.Forbidden();
            if (Convert.ToInt32(await db.ScalarAsync(SqlQueries.NextRevision, Id(id.Value), session, ct)) > 1)
                throw ApiException.Conflict("Tasks with submitted versions cannot be reassigned or overwritten. Create a new task.");
        }
        var membership = Required(await db.ReadAsync(SqlQueries.MembershipById, Id(request.MembershipId), session, ct), "Assigned membership");
        if (membership.Int("ProjectID") != projectId || membership.Int("TeamID") != request.TeamId || membership.Date("LeftAt") is not null || membership.Text("TeamStatus") != "Active")
            throw ApiException.Conflict("Task assignment requires an active member of the selected active project team.");
        await ActiveAsync(membership.Int("StudentUserID"), "Student", session, ct);
        if (request.MilestoneId is int milestoneId && Required(await db.ReadAsync(SqlQueries.MilestoneById, Id(milestoneId), session, ct), "Milestone").Int("ProjectID") != projectId)
            throw ApiException.Conflict("The milestone must belong to the same research project.");
        var assignedAt = old is not null && old.Int("MembershipID") == request.MembershipId && old.Int("TeamID") == request.TeamId ? old.Date("AssignedAt")!.Value : now;
        var due = BusinessRules.Utc(request.DueAt);
        if (due < assignedAt) throw new ApiException(400, "A task deadline cannot precede assignment.");
        var args = new[] { P.Int("@ID", id), P.Text("@Title", request.Title.Trim(), 240), P.Text("@Description", request.Description, -1), P.Text("@Priority", request.Priority, 16),
            P.Time("@Now", now), P.Time("@AssignedAt", assignedAt), P.Time("@DueAt", due), P.Int("@TeamID", request.TeamId), P.Int("@MembershipID", request.MembershipId), P.Int("@MilestoneID", request.MilestoneId) };
        var result = id ?? Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateTask, args, session, ct));
        if (id is not null) await db.WriteAsync(SqlQueries.UpdateTask, args, session, ct);
        await session.CommitAsync(ct);
        return result;
    }

    public async Task<Row> LocateTaskAsync(int id, CancellationToken ct) => Required(await db.ReadAsync(SqlQueries.TaskById, Id(id), ct: ct), "Task");
    public async Task TaskStatusAsync(Actor actor, int id, string status, CancellationToken ct)
    {
        var task = await LocateTaskAsync(id, ct);
        await using var session = await db.BeginAsync(ct);
        var project = await LockOwnedAsync(actor, task.Int("ProjectID"), session, ct);
        BusinessRules.Writable(project.Text("ProjectStatus"));
        await db.WriteAsync(SqlQueries.TaskStatus, [P.Int("@ID", id), P.Text("@Status", status, 16), P.Time("@Now", DateTime.UtcNow)], session, ct);
        await session.CommitAsync(ct);
    }

    public async Task<List<Row>> SubmissionsAsync(Actor actor, int id, CancellationToken ct)
    {
        Required(await TasksAsync(actor, null, id, new PageRequestBase(), ct), "Task");
        return await db.ReadAsync(SqlQueries.Submissions, Id(id), ct: ct);
    }

    public async Task<int> SubmitAsync(Actor actor, int id, SubmissionRequest request, CancellationToken ct)
    {
        var located = await LocateTaskAsync(id, ct);
        await using var session = await db.BeginAsync(ct);
        Required(await db.ReadAsync(SqlQueries.LockProject, ProjectId(located.Int("ProjectID")), session, ct), "Research project");
        await ActiveAsync(actor.UserId, "Student", session, ct);
        var task = Required(await db.ReadAsync(SqlQueries.TaskById, Id(id), session, ct), "Task");
        if (task.Int("StudentUserID") != actor.UserId) throw ApiException.Forbidden();
        var now = DateTime.UtcNow;
        if (task.Date("LeftAt") is not null || task.Text("TeamStatus") != "Active" || task.Text("TaskStatus") is not ("Assigned" or "InProgress") || task.Date("AssignedAt") > now)
            throw ApiException.Conflict("Only the current eligible assignee can submit work on an active task.");
        var revision = Convert.ToInt32(await db.ScalarAsync(SqlQueries.NextRevision, Id(id), session, ct));
        var result = Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateSubmission,
            [P.Int("@ID", id), P.Int("@Revision", revision), P.Time("@Now", now), P.Text("@URI", BusinessRules.HttpUri(request.ContentUri), 2048), P.Text("@Note", request.SubmissionNote, -1)], session, ct));
        await session.CommitAsync(ct);
        return result;
    }

    public async Task<int> EvaluateAsync(Actor actor, int id, EvaluationRequest request, CancellationToken ct)
    {
        var sub = Required(await db.ReadAsync(SqlQueries.SubmissionById, Id(id), ct: ct), "Submission");
        await using var session = await db.BeginAsync(ct);
        await LockOwnedAsync(actor, sub.Int("ProjectID"), session, ct);
        var now = DateTime.UtcNow;
        if (sub.Date("SubmittedAt") > now) throw ApiException.Conflict("An evaluation cannot precede the submission time.");
        var result = Convert.ToInt32(await db.ScalarAsync(SqlQueries.CreateEvaluation,
            [P.Int("@ID", id), P.Int("@ActorID", actor.UserId), P.Time("@Now", now), P.Text("@Feedback", request.Feedback.Trim(), -1),
             P.Text("@Outcome", request.Outcome, 24), P.Decimal("@Score", request.Score, 5, 2)], session, ct));
        await session.CommitAsync(ct);
        return result;
    }

    public Task<List<Row>> ProgressAsync(Actor actor, CancellationToken ct) => db.ReadAsync(SqlQueries.ProgressReport, Identity(actor), ct: ct);
    public Task<List<Row>> EvaluationsAsync(Actor actor, int minimum, CancellationToken ct) => db.ReadAsync(SqlQueries.EvaluationReport, [.. Identity(actor), P.Int("@MinimumEvaluations", minimum)], ct: ct);
    public Task<List<Row>> SummaryAsync(Actor actor, CancellationToken ct) => actor.Role switch
    {
        "Administrator" => db.ReadAsync(SqlQueries.InstitutionSummary, [], ct: ct),
        "Student" => db.ReadAsync(SqlQueries.StudentSummary, [P.Int("@ActorID", actor.UserId)], ct: ct),
        _ => ProgressAsync(actor, ct)
    };
}
