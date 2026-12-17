namespace ZewailNexus.API.Data;

public static class SqlQueries
{
    public const string UserByEmail = """
        SELECT UserID,UniversityEmail,DisplayName,PasswordHash,Role,AccountStatus,CreatedAt FROM dbo.UserAccount WHERE UniversityEmail=@Email;
        """;

    public const string UserById = """
        SELECT UserID,UniversityEmail,DisplayName,PasswordHash,Role,AccountStatus,CreatedAt FROM dbo.UserAccount WHERE UserID=@UserID;
        """;

    public const string CreateAccount = """
        INSERT dbo.UserAccount(UniversityEmail,DisplayName,PasswordHash,Role,AccountStatus) OUTPUT INSERTED.UserID VALUES(@Email,@DisplayName,@PasswordHash,@Role,@Status);
        """;

    public const string CreateStudentProfile = """
        INSERT dbo.StudentProfile(UserID,StudentNumber,DegreeProgram,StudyLevel,CGPA,Biography,DepartmentID) VALUES(@UserID,@Number,@DegreeProgram,@StudyLevel,@CGPA,@Biography,@DepartmentID);
        """;

    public const string CreateProfessorProfile = """
        INSERT dbo.ProfessorProfile(UserID,StaffNumber,AcademicRank,OfficeLocation,ResearchBiography,DepartmentID) VALUES(@UserID,@Number,@AcademicRank,@OfficeLocation,@ResearchBiography,@DepartmentID);
        """;

    public const string PasswordCompareExchange = """
        UPDATE dbo.UserAccount SET PasswordHash=@NewHash WHERE UserID=@UserID AND PasswordHash=@OldHash;
        """;

    public const string AccountIdentity = """
        UPDATE dbo.UserAccount SET DisplayName=@DisplayName,UniversityEmail=@Email WHERE UserID=@UserID;
        """;

    public const string StudentProfile = """
        SELECT s.*,d.DepartmentName FROM dbo.StudentProfile s INNER JOIN dbo.Department d ON d.DepartmentID=s.DepartmentID WHERE s.UserID=@UserID;
        """;

    public const string ProfessorProfile = """
        SELECT p.*,d.DepartmentName FROM dbo.ProfessorProfile p INNER JOIN dbo.Department d ON d.DepartmentID=p.DepartmentID WHERE p.UserID=@UserID;
        """;

    public const string Skills = """
        SELECT Skill FROM dbo.StudentSkill WHERE UserID=@UserID ORDER BY Skill;
        """;

    public const string Interests = """
        SELECT ResearchInterest FROM dbo.StudentResearchInterest WHERE UserID=@UserID ORDER BY ResearchInterest;
        """;

    public const string UpdateStudentProfile = """
        UPDATE dbo.StudentProfile SET DegreeProgram=@DegreeProgram,StudyLevel=@StudyLevel,CGPA=@CGPA,Biography=@Biography,DepartmentID=@DepartmentID WHERE UserID=@UserID;
        """;

    public const string UpdateProfessorProfile = """
        UPDATE dbo.ProfessorProfile SET OfficeLocation=@OfficeLocation,ResearchBiography=@ResearchBiography WHERE UserID=@UserID;
        """;

    public const string DeleteSkills = """
        DELETE dbo.StudentSkill WHERE UserID=@UserID;
        """;

    public const string InsertSkill = """
        INSERT dbo.StudentSkill(UserID,Skill) VALUES(@UserID,@Value);
        """;

    public const string DeleteInterests = """
        DELETE dbo.StudentResearchInterest WHERE UserID=@UserID;
        """;

    public const string InsertInterest = """
        INSERT dbo.StudentResearchInterest(UserID,ResearchInterest) VALUES(@UserID,@Value);
        """;

    public const string Users = """
        SELECT UserID,UniversityEmail,DisplayName,Role,AccountStatus,CreatedAt FROM dbo.UserAccount WHERE (DisplayName LIKE @Search OR UniversityEmail LIKE @Search) AND (@Role IS NULL OR Role=@Role) AND (@Status IS NULL OR AccountStatus=@Status) ORDER BY DisplayName OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;
        """;

    public const string LockAccount = """
        SELECT * FROM dbo.UserAccount WITH(UPDLOCK,HOLDLOCK) WHERE UserID=@UserID;
        """;

    public const string AcademicProfileCount = """
        SELECT (SELECT COUNT(*) FROM dbo.StudentProfile WHERE UserID=@UserID)+(SELECT COUNT(*) FROM dbo.ProfessorProfile WHERE UserID=@UserID);
        """;

    public const string UpdateAccountAccess = """
        UPDATE dbo.UserAccount SET Role=@Role,AccountStatus=@Status WHERE UserID=@UserID;
        """;

    public const string CountAdministrators = """
        SELECT COUNT(*) FROM dbo.UserAccount WITH(UPDLOCK,HOLDLOCK) WHERE Role='Administrator';
        """;

    public const string Departments = """
        SELECT * FROM dbo.Department WHERE DepartmentName LIKE @Search ORDER BY DepartmentName;
        """;

    public const string Areas = """
        SELECT * FROM dbo.ResearchArea WHERE AreaName LIKE @Search ORDER BY AreaName;
        """;

    public const string CreateDepartment = """
        INSERT dbo.Department(DepartmentCode,DepartmentName,Description) OUTPUT INSERTED.DepartmentID VALUES(@Code,@Name,@Description);
        """;

    public const string UpdateDepartment = """
        UPDATE dbo.Department SET DepartmentCode=@Code,DepartmentName=@Name,Description=@Description WHERE DepartmentID=@ID;
        """;

    public const string DeleteDepartment = """
        DELETE dbo.Department WHERE DepartmentID=@ID;
        """;

    public const string CreateArea = """
        INSERT dbo.ResearchArea(AreaName,Description) OUTPUT INSERTED.AreaID VALUES(@Name,@Description);
        """;

    public const string UpdateArea = """
        UPDATE dbo.ResearchArea SET AreaName=@Name,Description=@Description WHERE AreaID=@ID;
        """;

    public const string DeleteArea = """
        DELETE dbo.ResearchArea WHERE AreaID=@ID;
        """;

    public const string Projects = """
        SELECT p.*,d.DepartmentName,u.DisplayName AS SupervisorName,
            p.PositionCapacity-(SELECT COUNT(*) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=p.ProjectID AND m.LeftAt IS NULL) AS AvailablePositions
        FROM dbo.ResearchProject p JOIN dbo.Department d ON d.DepartmentID=p.DepartmentID JOIN dbo.UserAccount u ON u.UserID=p.SupervisorUserID
        WHERE (@ID IS NULL OR p.ProjectID=@ID)
        AND (@Role='Administrator' OR (@Role='Professor' AND p.SupervisorUserID=@ActorID)
         OR (@Role='Student' AND ((p.Visibility='Visible' AND p.ProjectStatus<>'Draft') OR (@ID IS NOT NULL AND EXISTS(SELECT 1 FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=p.ProjectID AND m.StudentUserID=@ActorID)))))
        AND (p.Title LIKE @Search OR p.Description LIKE @Search)
        AND (@DepartmentID IS NULL OR p.DepartmentID=@DepartmentID)
        AND (@AreaID IS NULL OR EXISTS(SELECT 1 FROM dbo.ProjectArea a WHERE a.ProjectID=p.ProjectID AND a.AreaID=@AreaID))
        AND (@Status IS NULL OR p.ProjectStatus=@Status)
        AND (@Criteria IS NULL OR EXISTS(SELECT 1 FROM dbo.ProjectRequirement r WHERE r.ProjectID=p.ProjectID AND r.CriterionText LIKE @Criteria))
        ORDER BY p.ProjectID OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;
        """;

    public const string ProjectAreas = """
        SELECT a.AreaID,a.AreaName,pa.ProjectAreaID FROM dbo.ProjectArea pa JOIN dbo.ResearchArea a ON a.AreaID=pa.AreaID WHERE pa.ProjectID=@ProjectID ORDER BY a.AreaName;
        """;

    public const string Requirements = """
        SELECT * FROM dbo.ProjectRequirement WHERE ProjectID=@ProjectID ORDER BY IsMandatory DESC,RequirementID;
        """;

    public const string LockProject = """
        SELECT * FROM dbo.ResearchProject WITH(UPDLOCK,HOLDLOCK) WHERE ProjectID=@ProjectID;
        """;

    public const string CreateProject = """
        INSERT dbo.ResearchProject(Title,Description,ProjectStatus,Visibility,PositionCapacity,ApplicationDeadline,StartDate,EndDate,DepartmentID,SupervisorUserID) OUTPUT INSERTED.ProjectID VALUES(@Title,@Description,'Draft','Hidden',@Capacity,@Deadline,@StartDate,@EndDate,@DepartmentID,@ActorID);
        """;

    public const string UpdateProject = """
        UPDATE dbo.ResearchProject SET Title=@Title,Description=@Description,PositionCapacity=@Capacity,ApplicationDeadline=@Deadline,StartDate=@StartDate,EndDate=@EndDate,DepartmentID=@DepartmentID WHERE ProjectID=@ProjectID;
        """;

    public const string DeleteProjectAreas = """
        DELETE dbo.ProjectArea WHERE ProjectID=@ProjectID;
        """;

    public const string InsertProjectArea = """
        INSERT dbo.ProjectArea(ProjectID,AreaID) VALUES(@ProjectID,@AreaID);
        """;

    public const string CreateRequirement = """
        INSERT dbo.ProjectRequirement(RequirementType,CriterionText,IsMandatory,ProjectID) OUTPUT INSERTED.RequirementID VALUES(@Type,@Text,@Mandatory,@ProjectID);
        """;

    public const string UpdateRequirement = """
        UPDATE dbo.ProjectRequirement SET RequirementType=@Type,CriterionText=@Text,IsMandatory=@Mandatory WHERE RequirementID=@ID AND ProjectID=@ProjectID;
        """;

    public const string DeleteRequirement = """
        DELETE dbo.ProjectRequirement WHERE RequirementID=@ID AND ProjectID=@ProjectID;
        """;

    public const string ProjectOccupancy = """
        SELECT COUNT(*) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=@ProjectID AND m.LeftAt IS NULL;
        """;

    public const string UpdateProjectLifecycle = """
        UPDATE dbo.ResearchProject SET ProjectStatus=@Status,Visibility=@Visibility WHERE ProjectID=@ProjectID;
        """;

    public const string CloseProjectMemberships = """
        UPDATE m SET LeftAt=@Now FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=@ProjectID AND m.LeftAt IS NULL;
        """;

    public const string CancelProjectTasks = """
        UPDATE task SET TaskStatus='Cancelled',CompletedAt=NULL FROM dbo.Task task JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID WHERE t.ProjectID=@ProjectID AND task.TaskStatus<>'Completed';
        """;

    public const string ArchiveProjectTeams = """
        UPDATE dbo.ResearchTeam SET TeamStatus='Archived' WHERE ProjectID=@ProjectID;
        """;

    public const string SetVisibility = """
        UPDATE dbo.ResearchProject SET Visibility=@Visibility,ProjectStatus=CASE WHEN @Visibility='Hidden' AND ProjectStatus='Open' THEN 'Closed' ELSE ProjectStatus END WHERE ProjectID=@ProjectID;
        """;

    public const string Applications = """
        SELECT a.*,p.Title,u.DisplayName AS StudentName,s.CGPA,s.DegreeProgram FROM dbo.ResearchApplication a JOIN dbo.ResearchProject p ON p.ProjectID=a.ProjectID JOIN dbo.UserAccount u ON u.UserID=a.StudentUserID JOIN dbo.StudentProfile s ON s.UserID=u.UserID WHERE (@Role='Administrator' OR (@Role='Professor' AND p.SupervisorUserID=@ActorID) OR (@Role='Student' AND a.StudentUserID=@ActorID)) AND (@ProjectID IS NULL OR a.ProjectID=@ProjectID) AND (@Status IS NULL OR a.ApplicationStatus=@Status) ORDER BY a.ApplicationID OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;
        """;

    public const string CreateApplication = """
        INSERT dbo.ResearchApplication(AppliedAt,Motivation,SupportingDocumentURI,ApplicationStatus,StudentUserID,ProjectID) OUTPUT INSERTED.ApplicationID VALUES(@Now,@Motivation,@URI,'Pending',@ActorID,@ProjectID);
        """;

    public const string ApplicationById = """
        SELECT * FROM dbo.ResearchApplication WHERE ApplicationID=@ID;
        """;

    public const string LockApplication = """
        SELECT * FROM dbo.ResearchApplication WITH(UPDLOCK,HOLDLOCK) WHERE ApplicationID=@ID;
        """;

    public const string WithdrawApplication = """
        UPDATE dbo.ResearchApplication SET ApplicationStatus='Withdrawn' WHERE ApplicationID=@ID AND StudentUserID=@ActorID AND ApplicationStatus='Pending';
        """;

    public const string DecideApplication = """
        UPDATE dbo.ResearchApplication SET ApplicationStatus=@Status,ReviewedAt=@Now,ReviewerUserID=@ActorID,DecisionNote=@Note WHERE ApplicationID=@ID AND ApplicationStatus='Pending';
        """;

    public const string AcceptedApplication = """
        SELECT * FROM dbo.ResearchApplication WHERE StudentUserID=@StudentID AND ProjectID=@ProjectID AND ApplicationStatus='Accepted';
        """;

    public const string Teams = """
        SELECT * FROM dbo.ResearchTeam WHERE ProjectID=@ProjectID ORDER BY TeamID;
        """;

    public const string TeamById = """
        SELECT * FROM dbo.ResearchTeam WHERE TeamID=@ID;
        """;

    public const string CreateTeam = """
        INSERT dbo.ResearchTeam(TeamName,CreatedAt,TeamStatus,ProjectID) OUTPUT INSERTED.TeamID VALUES(@Name,@Now,'Active',@ProjectID);
        """;

    public const string Memberships = """
        SELECT m.*,u.DisplayName,t.TeamName FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID JOIN dbo.UserAccount u ON u.UserID=m.StudentUserID WHERE t.ProjectID=@ProjectID ORDER BY m.JoinedAt;
        """;

    public const string CurrentStudentMembership = """
        SELECT m.* FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=@ProjectID AND m.StudentUserID=@StudentID AND (m.LeftAt IS NULL OR m.LeftAt>@Now);
        """;

    public const string CreateMembership = """
        INSERT dbo.TeamMembership(JoinedAt,MembershipRole,StudentUserID,TeamID) OUTPUT INSERTED.MembershipID VALUES(@Now,@MembershipRole,@StudentID,@TeamID);
        """;

    public const string MembershipById = """
        SELECT m.*,t.ProjectID,t.TeamStatus FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE m.MembershipID=@ID;
        """;

    public const string EndMembership = """
        UPDATE dbo.TeamMembership SET LeftAt=@Now WHERE MembershipID=@ID AND LeftAt IS NULL;
        """;

    public const string CloseTeamMemberships = """
        UPDATE dbo.TeamMembership SET LeftAt=@Now WHERE TeamID=@ID AND LeftAt IS NULL;
        """;

    public const string ArchiveTeam = """
        UPDATE dbo.ResearchTeam SET TeamStatus='Archived' WHERE TeamID=@ID;
        """;

    public const string CancelTeamTasks = """
        UPDATE dbo.Task SET TaskStatus='Cancelled',CompletedAt=NULL WHERE TeamID=@ID AND TaskStatus<>'Completed';
        """;

    public const string LatestProjectSubmission = """
        SELECT MAX(s.SubmittedAt) FROM dbo.TaskSubmission s JOIN dbo.Task task ON task.TaskID=s.TaskID JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID WHERE t.ProjectID=@ProjectID;
        """;

    public const string LatestProjectJoin = """
        SELECT MAX(m.JoinedAt) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=@ProjectID AND m.LeftAt IS NULL;
        """;

    public const string Milestones = """
        SELECT * FROM dbo.Milestone WHERE ProjectID=@ProjectID ORDER BY DueAt;
        """;

    public const string CreateMilestone = """
        INSERT dbo.Milestone(Title,Description,DueAt,ProjectID) OUTPUT INSERTED.MilestoneID VALUES(@Title,@Description,@DueAt,@ProjectID);
        """;

    public const string MilestoneById = """
        SELECT * FROM dbo.Milestone WHERE MilestoneID=@ID;
        """;

    public const string UpdateMilestone = """
        UPDATE dbo.Milestone SET Title=@Title,Description=@Description,DueAt=@DueAt WHERE MilestoneID=@ID;
        """;

    public const string CompleteMilestone = """
        UPDATE dbo.Milestone SET CompletedAt=@Now WHERE MilestoneID=@ID;
        """;

    public const string Tasks = """
        SELECT task.*,p.ProjectID,p.Title AS ProjectTitle,u.DisplayName AS AssigneeName,m.StudentUserID,m.LeftAt,ms.Title AS MilestoneTitle FROM dbo.Task task JOIN dbo.TeamMembership m ON m.MembershipID=task.MembershipID JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID JOIN dbo.ResearchProject p ON p.ProjectID=t.ProjectID JOIN dbo.UserAccount u ON u.UserID=m.StudentUserID LEFT JOIN dbo.Milestone ms ON ms.MilestoneID=task.MilestoneID WHERE (@ID IS NULL OR task.TaskID=@ID) AND (@Role='Administrator' OR (@Role='Professor' AND p.SupervisorUserID=@ActorID) OR (@Role='Student' AND m.StudentUserID=@ActorID)) AND (@ProjectID IS NULL OR p.ProjectID=@ProjectID) ORDER BY task.DueAt OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;
        """;

    public const string TaskById = """
        SELECT task.*,t.ProjectID,t.TeamStatus,m.StudentUserID,m.LeftAt,m.JoinedAt FROM dbo.Task task JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID JOIN dbo.TeamMembership m ON m.MembershipID=task.MembershipID WHERE task.TaskID=@ID;
        """;

    public const string CreateTask = """
        INSERT dbo.Task(Title,Description,TaskStatus,Priority,AssignedAt,DueAt,TeamID,MembershipID,MilestoneID) OUTPUT INSERTED.TaskID VALUES(@Title,@Description,'Assigned',@Priority,@Now,@DueAt,@TeamID,@MembershipID,@MilestoneID);
        """;

    public const string UpdateTask = """
        UPDATE dbo.Task SET Title=@Title,Description=@Description,Priority=@Priority,DueAt=@DueAt,TeamID=@TeamID,MembershipID=@MembershipID,MilestoneID=@MilestoneID,AssignedAt=@AssignedAt WHERE TaskID=@ID;
        """;

    public const string TaskStatus = """
        UPDATE dbo.Task SET TaskStatus=@Status,CompletedAt=CASE WHEN @Status='Completed' THEN @Now ELSE NULL END WHERE TaskID=@ID;
        """;

    public const string Submissions = """
        SELECT s.*,e.EvaluationID,e.EvaluatedAt,e.Feedback,e.Outcome,e.Score,e.ProfessorUserID FROM dbo.TaskSubmission s LEFT JOIN dbo.ProjectEvaluation e ON e.SubmissionID=s.SubmissionID WHERE s.TaskID=@ID ORDER BY s.RevisionNumber DESC;
        """;

    public const string NextRevision = """
        SELECT ISNULL(MAX(RevisionNumber),0)+1 FROM dbo.TaskSubmission WHERE TaskID=@ID;
        """;

    public const string CreateSubmission = """
        INSERT dbo.TaskSubmission(RevisionNumber,SubmittedAt,ContentURI,SubmissionNote,TaskID) OUTPUT INSERTED.SubmissionID VALUES(@Revision,@Now,@URI,@Note,@ID);
        """;

    public const string SubmissionById = """
        SELECT s.*,t.ProjectID FROM dbo.TaskSubmission s JOIN dbo.Task task ON task.TaskID=s.TaskID JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID WHERE s.SubmissionID=@ID;
        """;

    public const string CreateEvaluation = """
        INSERT dbo.ProjectEvaluation(EvaluatedAt,Feedback,Outcome,Score,ProfessorUserID,SubmissionID) OUTPUT INSERTED.EvaluationID VALUES(@Now,@Feedback,@Outcome,@Score,@ActorID,@ID);
        """;

    public const string ProgressReport = """
        SELECT p.ProjectID,p.Title,p.ProjectStatus,p.PositionCapacity,
        (SELECT COUNT(*) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=p.ProjectID AND m.LeftAt IS NULL) AS ActiveParticipants,
        (SELECT COUNT(*) FROM dbo.ResearchApplication a WHERE a.ProjectID=p.ProjectID) AS Applications,
        COUNT(task.TaskID) AS TaskCount,SUM(CASE WHEN task.TaskStatus='Completed' THEN 1 ELSE 0 END) AS CompletedTasks
        FROM dbo.ResearchProject p LEFT JOIN dbo.ResearchTeam t ON t.ProjectID=p.ProjectID LEFT JOIN dbo.Task task ON task.TeamID=t.TeamID
        WHERE @Role='Administrator' OR p.SupervisorUserID=@ActorID
        GROUP BY p.ProjectID,p.Title,p.ProjectStatus,p.PositionCapacity ORDER BY p.ProjectID;
        """;

    public const string EvaluationReport = """
        SELECT p.ProjectID,p.Title,COUNT(*) AS EvaluationCount,AVG(e.Score) AS AverageScore,MIN(e.Score) AS MinimumScore,MAX(e.Score) AS MaximumScore FROM dbo.ProjectEvaluation e JOIN dbo.TaskSubmission s ON s.SubmissionID=e.SubmissionID JOIN dbo.Task task ON task.TaskID=s.TaskID JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID JOIN dbo.ResearchProject p ON p.ProjectID=t.ProjectID WHERE @Role='Administrator' OR p.SupervisorUserID=@ActorID GROUP BY p.ProjectID,p.Title HAVING COUNT(*)>=@MinimumEvaluations ORDER BY p.ProjectID;
        """;

    public const string InstitutionSummary = """
        SELECT (SELECT COUNT(*) FROM dbo.ResearchProject) AS Projects,(SELECT COUNT(*) FROM dbo.UserAccount WHERE Role='Student') AS Students,(SELECT COUNT(*) FROM dbo.UserAccount WHERE Role='Professor') AS Professors,(SELECT COUNT(*) FROM dbo.ResearchApplication) AS Applications,(SELECT COUNT(DISTINCT StudentUserID) FROM dbo.TeamMembership WHERE LeftAt IS NULL) AS CurrentStudentParticipants;
        """;

    public const string StudentSummary = """
        SELECT (SELECT COUNT(*) FROM dbo.ResearchApplication WHERE StudentUserID=@ActorID) AS Applications,(SELECT COUNT(DISTINCT t.ProjectID) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE m.StudentUserID=@ActorID AND m.LeftAt IS NULL) AS ActiveProjects,(SELECT COUNT(*) FROM dbo.Task task JOIN dbo.TeamMembership m ON m.MembershipID=task.MembershipID WHERE m.StudentUserID=@ActorID AND task.TaskStatus='Completed') AS CompletedTasks;
        """;

    public const string DatabaseHealth = """
        SELECT DB_NAME() AS DatabaseName,CAST(SERVERPROPERTY('ProductVersion') AS NVARCHAR(40)) AS EngineVersion,(SELECT COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('dbo')) AS TableCount;
        """;

    public const string ActiveAdministrators = """
        SELECT COUNT(*) FROM dbo.UserAccount WITH(UPDLOCK,HOLDLOCK) WHERE Role='Administrator' AND AccountStatus='Active';
        """;

}
