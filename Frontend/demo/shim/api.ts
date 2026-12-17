/**
 * In-browser stand-in for the Zewail Nexus ASP.NET Core API.
 *
 * The React app is unchanged and still calls `/api/...`. On GitHub Pages there
 * is no server, so this module answers those calls from the project's own seed
 * data, reproducing the API's shapes, role scoping and business rules closely
 * enough that the real screens, sign-in and workflows operate.
 *
 * Not part of the original application. See demo/README.md.
 */
import { db, DEMO_PASSWORD, nextId, Row, utc } from "./data";

export interface Result {
  status: number;
  body?: any;
}

class HttpError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

const conflict = (message: string) => new HttpError(409, message);
const notFound = (what: string) => new HttpError(404, what + " was not found in your authorized scope.");
const forbidden = () => new HttpError(403, "Your role or record ownership does not authorize this operation.");

/* ------------------------------------------------------------------ session */

const SESSION_KEY = "nexus.demo.session";
let sessionUserId: number | null = null;

export function signInAs(userId: number | null) {
  sessionUserId = userId;
  try {
    if (userId == null) sessionStorage.removeItem(SESSION_KEY);
    else sessionStorage.setItem(SESSION_KEY, String(userId));
  } catch {
    /* private mode: memory only */
  }
}

export function sessionUser(): number | null {
  if (sessionUserId != null) return sessionUserId;
  try {
    const stored = sessionStorage.getItem(SESSION_KEY);
    if (stored) sessionUserId = Number(stored);
  } catch {
    /* ignore */
  }
  return sessionUserId;
}

/** Demo credentials: seeded accounts share DEMO_PASSWORD; new ones keep theirs. */
const passwords = new Map<number, string>();

function verify(userId: number, password: string) {
  return password === (passwords.get(userId) ?? DEMO_PASSWORD);
}

/* ------------------------------------------------------------------ helpers */

const account = (id: number): Row | undefined => db.UserAccount.find((u) => u.UserID === id);
const lower = (value: unknown) => String(value ?? "").toLowerCase();
const like = (value: unknown, pattern: unknown) =>
  lower(value).includes(lower(String(pattern ?? "")).replace(/%/g, ""));
const eq = (a: unknown, b: unknown) => String(a) === String(b);
const sorted = (rows: Row[], key: string, dir: 1 | -1 = 1) =>
  [...rows].sort((a, b) => (String(a[key] ?? "") < String(b[key] ?? "") ? -dir : String(a[key] ?? "") > String(b[key] ?? "") ? dir : 0));

function page(query: URLSearchParams) {
  const pageNo = Math.max(1, Number(query.get("page") || 1));
  const size = Math.min(100, Math.max(1, Number(query.get("pageSize") || 40)));
  return { offset: (pageNo - 1) * size, size };
}

interface Actor {
  userId: number;
  role: string;
}

function actor(): Actor | null {
  const id = sessionUser();
  const row = id == null ? undefined : account(id);
  return row ? { userId: row.UserID, role: row.Role } : null;
}

function requireActor(): Actor {
  const me = actor();
  if (!me) throw new HttpError(401, "Sign in to continue.");
  return me;
}

function requireRole(role: string): Actor {
  const me = requireActor();
  if (me.role !== role) throw forbidden();
  return me;
}

function activeAcademic(id: number, role: string) {
  const row = account(id);
  if (!row || row.Role !== role || row.AccountStatus !== "Active")
    throw conflict("The required academic account is not active.");
}

function text(value: unknown, field: string, max: number, min = 0): string {
  const out = String(value ?? "").trim();
  if (out.length < min || out.length > max)
    throw new HttpError(400, min > 0 ? `${field} must contain ${min} to ${max} characters.` : `${field} is required.`);
  return out;
}

function positive(value: unknown, field: string): number {
  const number = Number(value);
  if (!Number.isInteger(number) || number < 1) throw new HttpError(400, `${field} must be a positive whole number.`);
  return number;
}

function httpUri(value: unknown): string | null {
  const out = String(value ?? "").trim();
  if (!out) return null;
  if (!/^https?:\/\/[^\s]+$/i.test(out)) throw new HttpError(400, "Artifact links must be absolute HTTP or HTTPS URLs.");
  return out;
}

const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const now = () => new Date().toISOString().slice(0, 19);

/* --------------------------------------------------------------- projects */

function occupancy(projectId: number) {
  const teams = new Set(db.ResearchTeam.filter((t) => t.ProjectID === projectId).map((t) => t.TeamID));
  return db.TeamMembership.filter((m) => m.LeftAt == null && teams.has(m.TeamID)).length;
}

function projectRow(project: Row) {
  const dept = db.Department.find((d) => d.DepartmentID === project.DepartmentID);
  const supervisor = account(project.SupervisorUserID);
  return {
    ...project,
    DepartmentName: dept ? dept.DepartmentName : null,
    SupervisorName: supervisor ? supervisor.DisplayName : null,
    AvailablePositions: Number(project.PositionCapacity) - occupancy(project.ProjectID),
  };
}

function projectScope(me: Actor, id: number | null, query?: URLSearchParams) {
  const search = query?.get("search") ?? "";
  const criteria = query?.get("criteria");
  const departmentId = query?.get("departmentId");
  const areaId = query?.get("areaId");
  const status = query?.get("status");
  const myProjects = new Set(
    db.TeamMembership.filter((m) => m.StudentUserID === me.userId).map(
      (m) => db.ResearchTeam.find((t) => t.TeamID === m.TeamID)?.ProjectID,
    ),
  );
  return db.ResearchProject.filter((project) => {
    if (id != null && project.ProjectID !== id) return false;
    const roleOk =
      me.role === "Administrator"
        ? true
        : me.role === "Professor"
          ? project.SupervisorUserID === me.userId
          : (project.Visibility === "Visible" && project.ProjectStatus !== "Draft") ||
            (id != null && myProjects.has(project.ProjectID));
    if (!roleOk) return false;
    if (search && !(like(project.Title, search) || like(project.Description, search))) return false;
    if (departmentId && !eq(project.DepartmentID, departmentId)) return false;
    if (areaId && !db.ProjectArea.some((a) => a.ProjectID === project.ProjectID && eq(a.AreaID, areaId))) return false;
    if (status && !eq(project.ProjectStatus, status)) return false;
    if (criteria && !db.ProjectRequirement.some((r) => r.ProjectID === project.ProjectID && like(r.CriterionText, criteria)))
      return false;
    return true;
  })
    .sort((a, b) => a.ProjectID - b.ProjectID)
    .map(projectRow);
}

function ownedProject(me: Actor, id: number) {
  const project = db.ResearchProject.find((p) => p.ProjectID === id);
  if (!project) throw notFound("Research project");
  if (me.role !== "Professor" || project.SupervisorUserID !== me.userId) throw forbidden();
  activeAcademic(me.userId, "Professor");
  return project;
}

function writable(project: Row) {
  if (project.ProjectStatus === "Completed" || project.ProjectStatus === "Cancelled")
    throw conflict("The project has ended; its research history is preserved.");
}

const TRANSITIONS: Record<string, string[]> = {
  Draft: ["Open", "Cancelled"],
  Open: ["Closed", "InProgress", "Cancelled"],
  Closed: ["Open", "InProgress", "Cancelled"],
  InProgress: ["Completed", "Cancelled"],
  Completed: [],
  Cancelled: [],
};

function projectAreas(projectId: number) {
  return db.ProjectArea.filter((a) => a.ProjectID === projectId)
    .map((a) => {
      const area = db.ResearchArea.find((x) => x.AreaID === a.AreaID);
      return { AreaID: a.AreaID, AreaName: area ? area.AreaName : null, ProjectAreaID: a.ProjectAreaID };
    })
    .sort((a, b) => String(a.AreaName).localeCompare(String(b.AreaName)));
}

function validateProject(body: any, open: boolean) {
  const end = utc(body.endDate);
  const start = utc(body.startDate);
  if (end && (!start || end < start)) throw new HttpError(400, "EndDate requires a StartDate and cannot precede it.");
  const areas: number[] = Array.isArray(body.areaIds) ? body.areaIds.map(Number) : [];
  if (areas.length > 50 || areas.some((x) => !Number.isInteger(x) || x < 1))
    throw new HttpError(400, "Select at most 50 existing research areas.");
  if (open && (!body.applicationDeadline || utc(body.applicationDeadline)! <= now() || !start || areas.length === 0))
    throw conflict("Open recruitment requires a future deadline, a start date and at least one research area.");
  return { areas, start, end };
}

function saveProject(me: Actor, id: number | null, body: any): number {
  const existing = id == null ? null : ownedProject(me, id);
  if (existing) writable(existing);
  else activeAcademic(me.userId, "Professor");
  const { areas, start, end } = validateProject(body, existing?.ProjectStatus === "Open");
  const title = text(body.title, "Project title", 240, 1);
  const description = text(body.description, "Research description", 20000, 1);
  const capacity = positive(body.positionCapacity, "Research positions");
  const departmentId = positive(body.departmentId, "Department");
  if (!db.Department.some((d) => d.DepartmentID === departmentId)) throw new HttpError(400, "Select an existing department.");
  if (existing && capacity < occupancy(id!)) throw conflict("Capacity cannot be below the current occupancy.");
  const deadline = utc(body.applicationDeadline);
  const fields = {
    Title: title,
    Description: description,
    PositionCapacity: capacity,
    ApplicationDeadline: deadline,
    StartDate: start,
    EndDate: end,
    DepartmentID: departmentId,
  };
  let projectId = id;
  if (existing) {
    Object.assign(existing, fields);
    db.ProjectArea = db.ProjectArea.filter((a) => a.ProjectID !== id);
  } else {
    projectId = nextId("ResearchProject", "ProjectID");
    db.ResearchProject.push({
      ProjectID: projectId,
      ...fields,
      ProjectStatus: "Draft",
      Visibility: "Hidden",
      SupervisorUserID: me.userId,
    });
  }
  for (const area of [...new Set(areas)]) {
    if (!db.ResearchArea.some((a) => a.AreaID === area)) continue;
    db.ProjectArea.push({ ProjectAreaID: nextId("ProjectArea", "ProjectAreaID"), ProjectID: projectId, AreaID: area });
  }
  return projectId!;
}

function projectStatus(me: Actor, id: number, status: string) {
  const project = ownedProject(me, id);
  const allowed = TRANSITIONS[project.ProjectStatus] ?? [];
  if (!allowed.includes(status)) throw conflict("This project lifecycle transition is not permitted.");
  let visibility = project.Visibility;
  if (status === "Open") {
    if (!project.ApplicationDeadline || project.ApplicationDeadline <= now() || !project.StartDate || projectAreas(id).length === 0)
      throw conflict("Publication requires a future deadline, a start date and at least one classification.");
    visibility = "Visible";
  }
  if (status === "Completed" || status === "Cancelled") {
    const teams = new Set(db.ResearchTeam.filter((t) => t.ProjectID === id).map((t) => t.TeamID));
    const stamp = now();
    db.TeamMembership.forEach((m) => {
      if (teams.has(m.TeamID) && m.LeftAt == null) m.LeftAt = stamp;
    });
    db.Task.forEach((t) => {
      if (teams.has(t.TeamID) && t.TaskStatus !== "Completed") {
        t.TaskStatus = "Cancelled";
        t.CompletedAt = null;
      }
    });
    db.ResearchTeam.forEach((t) => {
      if (t.ProjectID === id) t.TeamStatus = "Archived";
    });
  }
  project.ProjectStatus = status;
  project.Visibility = visibility;
}

function requirement(me: Actor, projectId: number, id: number | null, body: any) {
  const project = ownedProject(me, projectId);
  writable(project);
  if (body == null) {
    const index = db.ProjectRequirement.findIndex((r) => r.RequirementID === id && r.ProjectID === projectId);
    if (index < 0) throw notFound("Eligibility criterion");
    db.ProjectRequirement.splice(index, 1);
    return id;
  }
  const type = String(body.requirementType || "");
  if (!["Skill", "Academic", "Other"].includes(type)) throw new HttpError(400, "Choose a criterion type.");
  const fields = {
    RequirementType: type,
    CriterionText: text(body.criterionText, "Criterion", 10000, 1),
    IsMandatory: Boolean(body.isMandatory),
  };
  if (id == null) {
    const newId = nextId("ProjectRequirement", "RequirementID");
    db.ProjectRequirement.push({ RequirementID: newId, ProjectID: projectId, ...fields });
    return newId;
  }
  const row = db.ProjectRequirement.find((r) => r.RequirementID === id && r.ProjectID === projectId);
  if (!row) throw notFound("Eligibility criterion");
  Object.assign(row, fields);
  return id;
}

/* ----------------------------------------------------------- applications */

function applicationRows(me: Actor, projectId: number | null, status: string | null) {
  return db.ResearchApplication.filter((application) => {
    const project = db.ResearchProject.find((p) => p.ProjectID === application.ProjectID);
    if (!project) return false;
    const roleOk =
      me.role === "Administrator" ||
      (me.role === "Professor" && project.SupervisorUserID === me.userId) ||
      (me.role === "Student" && application.StudentUserID === me.userId);
    if (!roleOk) return false;
    if (projectId != null && application.ProjectID !== projectId) return false;
    if (status && application.ApplicationStatus !== status) return false;
    return true;
  })
    .sort((a, b) => a.ApplicationID - b.ApplicationID)
    .map((application) => {
      const project = db.ResearchProject.find((p) => p.ProjectID === application.ProjectID)!;
      const student = account(application.StudentUserID);
      const profile = db.StudentProfile.find((p) => p.UserID === application.StudentUserID);
      return {
        ...application,
        Title: project.Title,
        StudentName: student ? student.DisplayName : null,
        CGPA: profile ? profile.CGPA : null,
        DegreeProgram: profile ? profile.DegreeProgram : null,
      };
    });
}

function apply(me: Actor, projectId: number, body: any) {
  const project = db.ResearchProject.find((p) => p.ProjectID === projectId);
  if (!project) throw notFound("Research project");
  activeAcademic(me.userId, "Student");
  if (project.Visibility !== "Visible" || project.ProjectStatus !== "Open" || !project.ApplicationDeadline || project.ApplicationDeadline <= now())
    throw conflict("The project is not accepting applications.");
  if (db.ResearchApplication.some((a) => a.StudentUserID === me.userId && a.ProjectID === projectId && a.ApplicationStatus === "Pending"))
    throw conflict("A record with this unique identity already exists.");
  const id = nextId("ResearchApplication", "ApplicationID");
  db.ResearchApplication.push({
    ApplicationID: id,
    AppliedAt: now(),
    Motivation: text(body.motivation, "Motivation", 10000, 1),
    SupportingDocumentURI: httpUri(body.supportingDocumentUri),
    ApplicationStatus: "Pending",
    ReviewedAt: null,
    DecisionNote: null,
    StudentUserID: me.userId,
    ProjectID: projectId,
    ReviewerUserID: null,
  });
  return id;
}

function withdraw(me: Actor, id: number) {
  const application = db.ResearchApplication.find((a) => a.ApplicationID === id);
  if (!application) throw notFound("Application");
  if (application.StudentUserID !== me.userId) throw forbidden();
  if (application.ApplicationStatus !== "Pending") throw conflict("Only pending candidacies can be withdrawn.");
  application.ApplicationStatus = "Withdrawn";
}

function placementCheck(project: Row, studentId: number, teamId: number) {
  const team = db.ResearchTeam.find((t) => t.TeamID === teamId);
  if (!team) throw notFound("Research team");
  if (team.ProjectID !== project.ProjectID || team.TeamStatus !== "Active")
    throw conflict("Placement requires an active team in this project.");
  const teams = new Set(db.ResearchTeam.filter((t) => t.ProjectID === project.ProjectID).map((t) => t.TeamID));
  if (db.TeamMembership.some((m) => teams.has(m.TeamID) && m.StudentUserID === studentId && m.LeftAt == null))
    throw conflict("The student already participates in this project; intervals cannot overlap.");
  if (occupancy(project.ProjectID) >= Number(project.PositionCapacity))
    throw conflict("No position is available. The pending application is unchanged.");
}

function decide(me: Actor, id: number, body: any) {
  const located = db.ResearchApplication.find((a) => a.ApplicationID === id);
  if (!located) throw notFound("Application");
  const project = ownedProject(me, located.ProjectID);
  const application = db.ResearchApplication.find((a) => a.ApplicationID === id)!;
  if (application.ApplicationStatus !== "Pending")
    throw conflict("Only pending applications can receive an admission decision.");
  if (project.Visibility !== "Visible" || !["Open", "Closed", "InProgress"].includes(project.ProjectStatus))
    throw conflict("Admissions are not available for this project.");
  const status = String(body.status || "");
  if (!["Accepted", "Rejected"].includes(status)) throw new HttpError(400, "Choose a decision.");
  const note = text(body.decisionNote, "Decision note", 10000, 1);
  if (status === "Accepted") {
    if (!body.eligibilityConfirmed || body.teamId == null)
      throw new HttpError(400, "Acceptance requires confirmed mandatory eligibility and a placement team.");
    activeAcademic(application.StudentUserID, "Student");
    placementCheck(project, application.StudentUserID, Number(body.teamId));
    db.TeamMembership.push({
      MembershipID: nextId("TeamMembership", "MembershipID"),
      JoinedAt: now(),
      LeftAt: null,
      MembershipRole: "Member",
      StudentUserID: application.StudentUserID,
      TeamID: Number(body.teamId),
    });
  }
  application.ApplicationStatus = status;
  application.ReviewedAt = now();
  application.ReviewerUserID = me.userId;
  application.DecisionNote = note;
}

/* ------------------------------------------------------------------ teams */

function createTeam(me: Actor, projectId: number, body: any) {
  const project = ownedProject(me, projectId);
  writable(project);
  const id = nextId("ResearchTeam", "TeamID");
  db.ResearchTeam.push({
    TeamID: id,
    TeamName: text(body.teamName, "Team name", 160, 1),
    CreatedAt: now(),
    TeamStatus: "Active",
    ProjectID: projectId,
  });
  return id;
}

function archiveTeam(me: Actor, id: number) {
  const team = db.ResearchTeam.find((t) => t.TeamID === id);
  if (!team) throw notFound("Research team");
  ownedProject(me, team.ProjectID);
  const stamp = now();
  db.TeamMembership.forEach((m) => {
    if (m.TeamID === id && m.LeftAt == null) m.LeftAt = stamp;
  });
  db.Task.forEach((t) => {
    if (t.TeamID === id && t.TaskStatus !== "Completed") {
      t.TaskStatus = "Cancelled";
      t.CompletedAt = null;
    }
  });
  team.TeamStatus = "Archived";
}

function rejoin(me: Actor, teamId: number, body: any) {
  const team = db.ResearchTeam.find((t) => t.TeamID === teamId);
  if (!team) throw notFound("Research team");
  const project = ownedProject(me, team.ProjectID);
  if (project.Visibility !== "Visible" || !["Open", "Closed", "InProgress"].includes(project.ProjectStatus))
    throw conflict("The project cannot admit returning participants.");
  const studentId = positive(body.studentId, "Student");
  activeAcademic(studentId, "Student");
  const accepted = db.ResearchApplication.find(
    (a) => a.StudentUserID === studentId && a.ProjectID === project.ProjectID && a.ApplicationStatus === "Accepted",
  );
  if (!accepted) throw notFound("Accepted application");
  const ended = db.TeamMembership.some((m) => {
    const t = db.ResearchTeam.find((x) => x.TeamID === m.TeamID);
    return t && t.ProjectID === project.ProjectID && m.StudentUserID === studentId && m.LeftAt != null;
  });
  if (!ended) throw conflict("Rejoining requires an accepted candidacy and an ended participation interval.");
  placementCheck(project, studentId, teamId);
  const role = String(body.membershipRole || "Member");
  if (!["Member", "Leader"].includes(role)) throw new HttpError(400, "Choose a membership role.");
  const id = nextId("TeamMembership", "MembershipID");
  db.TeamMembership.push({
    MembershipID: id,
    JoinedAt: now(),
    LeftAt: null,
    MembershipRole: role,
    StudentUserID: studentId,
    TeamID: teamId,
  });
  return id;
}

function endMembership(me: Actor, id: number) {
  const located = db.TeamMembership.find((m) => m.MembershipID === id);
  if (!located) throw notFound("Membership");
  const team = db.ResearchTeam.find((t) => t.TeamID === located.TeamID);
  if (!team) throw notFound("Research team");
  ownedProject(me, team.ProjectID);
  if (located.LeftAt != null) throw conflict("This participation interval has already ended.");
  located.LeftAt = now();
}

/* ------------------------------------------------------------- milestones */

function saveMilestone(me: Actor, projectId: number, id: number | null, body: any) {
  const project = ownedProject(me, projectId);
  writable(project);
  const fields = {
    Title: text(body.title, "Milestone title", 240, 1),
    Description: String(body.description ?? "").trim() || null,
    DueAt: utc(body.dueAt),
  };
  if (id == null) {
    const newId = nextId("Milestone", "MilestoneID");
    db.Milestone.push({ MilestoneID: newId, ProjectID: projectId, CompletedAt: null, ...fields });
    return newId;
  }
  const row = db.Milestone.find((m) => m.MilestoneID === id);
  if (!row) throw notFound("Milestone");
  if (row.ProjectID !== projectId) throw forbidden();
  Object.assign(row, fields);
  return id;
}

function completeMilestone(me: Actor, id: number) {
  const row = db.Milestone.find((m) => m.MilestoneID === id);
  if (!row) throw notFound("Milestone");
  ownedProject(me, row.ProjectID);
  row.CompletedAt = now();
}

/* ------------------------------------------------------------------ tasks */

function taskRows(me: Actor, projectId: number | null, id: number | null) {
  return db.Task.filter((task) => {
    const membership = db.TeamMembership.find((m) => m.MembershipID === task.MembershipID);
    const team = db.ResearchTeam.find((t) => t.TeamID === task.TeamID);
    if (!membership || !team) return false;
    const project = db.ResearchProject.find((p) => p.ProjectID === team.ProjectID);
    if (!project) return false;
    const roleOk =
      me.role === "Administrator" ||
      (me.role === "Professor" && project.SupervisorUserID === me.userId) ||
      (me.role === "Student" && membership.StudentUserID === me.userId);
    if (!roleOk) return false;
    if (id != null && task.TaskID !== id) return false;
    if (projectId != null && project.ProjectID !== projectId) return false;
    return true;
  })
    .sort((a, b) => String(a.DueAt).localeCompare(String(b.DueAt)) || a.TaskID - b.TaskID)
    .map((task) => {
      const membership = db.TeamMembership.find((m) => m.MembershipID === task.MembershipID)!;
      const team = db.ResearchTeam.find((t) => t.TeamID === task.TeamID)!;
      const project = db.ResearchProject.find((p) => p.ProjectID === team.ProjectID)!;
      const student = account(membership.StudentUserID);
      const milestone = db.Milestone.find((m) => m.MilestoneID === task.MilestoneID);
      return {
        ...task,
        ProjectID: project.ProjectID,
        ProjectTitle: project.Title,
        AssigneeName: student ? student.DisplayName : null,
        StudentUserID: membership.StudentUserID,
        LeftAt: membership.LeftAt ?? null,
        MilestoneTitle: milestone ? milestone.Title : null,
      };
    });
}

function saveTask(me: Actor, projectId: number, id: number | null, body: any) {
  const project = ownedProject(me, projectId);
  writable(project);
  if (id != null) {
    const existing = db.Task.find((t) => t.TaskID === id);
    if (!existing) throw notFound("Task");
    const team = db.ResearchTeam.find((t) => t.TeamID === existing.TeamID);
    if (!team || team.ProjectID !== projectId) throw forbidden();
    if (db.TaskSubmission.some((s) => s.TaskID === id))
      throw conflict("Tasks with submitted versions cannot be reassigned or overwritten. Create a new task.");
  }
  const membershipId = positive(body.membershipId, "Team and assignee");
  const membership = db.TeamMembership.find((m) => m.MembershipID === membershipId);
  if (!membership) throw notFound("Assigned membership");
  const team = db.ResearchTeam.find((t) => t.TeamID === membership.TeamID);
  if (!team || team.ProjectID !== projectId || Number(body.teamId) !== membership.TeamID || membership.LeftAt != null || team.TeamStatus !== "Active")
    throw conflict("Task assignment requires an active member of the selected active project team.");
  activeAcademic(membership.StudentUserID, "Student");
  if (body.milestoneId != null && body.milestoneId !== "") {
    const milestone = db.Milestone.find((m) => m.MilestoneID === Number(body.milestoneId));
    if (!milestone) throw notFound("Milestone");
    if (milestone.ProjectID !== projectId) throw conflict("The milestone must belong to the same research project.");
  }
  const priority = String(body.priority || "Normal");
  if (!["Low", "Normal", "High"].includes(priority)) throw new HttpError(400, "Choose a priority.");
  const dueAt = utc(body.dueAt);
  if (!dueAt) throw new HttpError(400, "A valid date and time are required.");
  const previous = id == null ? null : db.Task.find((t) => t.TaskID === id)!;
  const assignedAt =
    previous && previous.MembershipID === membershipId && previous.TeamID === membership.TeamID ? previous.AssignedAt : now();
  if (dueAt < assignedAt) throw new HttpError(400, "A task deadline cannot precede assignment.");
  const fields = {
    Title: text(body.title, "Task title", 240, 1),
    Description: String(body.description ?? "").trim() || null,
    Priority: priority,
    DueAt: dueAt,
    TeamID: membership.TeamID,
    MembershipID: membershipId,
    MilestoneID: body.milestoneId == null || body.milestoneId === "" ? null : Number(body.milestoneId),
    AssignedAt: assignedAt,
  };
  if (previous) {
    Object.assign(previous, fields);
    return previous.TaskID;
  }
  const newId = nextId("Task", "TaskID");
  db.Task.push({ TaskID: newId, TaskStatus: "Assigned", CompletedAt: null, ...fields });
  return newId;
}

function taskStatus(me: Actor, id: number, status: string) {
  const task = db.Task.find((t) => t.TaskID === id);
  if (!task) throw notFound("Task");
  const team = db.ResearchTeam.find((t) => t.TeamID === task.TeamID);
  if (!team) throw notFound("Research team");
  const project = ownedProject(me, team.ProjectID);
  writable(project);
  if (!["Assigned", "InProgress", "Completed", "Cancelled"].includes(status))
    throw new HttpError(400, "Choose a task status.");
  task.TaskStatus = status;
  task.CompletedAt = status === "Completed" ? now() : null;
}

function submissionRows(taskId: number) {
  return db.TaskSubmission.filter((s) => s.TaskID === taskId)
    .map((submission) => {
      const evaluation = db.ProjectEvaluation.filter((e) => e.SubmissionID === submission.SubmissionID).sort(
        (a, b) => a.EvaluationID - b.EvaluationID,
      )[0];
      return {
        ...submission,
        EvaluationID: evaluation ? evaluation.EvaluationID : null,
        EvaluatedAt: evaluation ? evaluation.EvaluatedAt : null,
        Feedback: evaluation ? evaluation.Feedback : null,
        Outcome: evaluation ? evaluation.Outcome : null,
        Score: evaluation ? evaluation.Score : null,
        ProfessorUserID: evaluation ? evaluation.ProfessorUserID : null,
      };
    })
    .sort((a, b) => b.RevisionNumber - a.RevisionNumber);
}

function submit(me: Actor, taskId: number, body: any) {
  const task = db.Task.find((t) => t.TaskID === taskId);
  if (!task) throw notFound("Task");
  const membership = db.TeamMembership.find((m) => m.MembershipID === task.MembershipID);
  const team = db.ResearchTeam.find((t) => t.TeamID === task.TeamID);
  if (!membership || !team) throw notFound("Task");
  activeAcademic(me.userId, "Student");
  if (membership.StudentUserID !== me.userId) throw forbidden();
  if (membership.LeftAt != null || team.TeamStatus !== "Active" || !["Assigned", "InProgress"].includes(task.TaskStatus))
    throw conflict("Only the current eligible assignee can submit work on an active task.");
  const revision = db.TaskSubmission.filter((s) => s.TaskID === taskId).length + 1;
  const id = nextId("TaskSubmission", "SubmissionID");
  db.TaskSubmission.push({
    SubmissionID: id,
    RevisionNumber: revision,
    SubmittedAt: now(),
    ContentURI: httpUri(body.contentUri),
    SubmissionNote: String(body.submissionNote ?? "").trim() || null,
    TaskID: taskId,
  });
  return id;
}

function evaluate(me: Actor, submissionId: number, body: any) {
  const submission = db.TaskSubmission.find((s) => s.SubmissionID === submissionId);
  if (!submission) throw notFound("Submission");
  const task = db.Task.find((t) => t.TaskID === submission.TaskID);
  const team = task ? db.ResearchTeam.find((t) => t.TeamID === task.TeamID) : undefined;
  if (!task || !team) throw notFound("Submission");
  ownedProject(me, team.ProjectID);
  if (db.ProjectEvaluation.some((e) => e.SubmissionID === submissionId))
    throw conflict("This version has already been evaluated.");
  const outcome = String(body.outcome || "");
  if (!["Approved", "RevisionRequested", "NotApproved"].includes(outcome))
    throw new HttpError(400, "Choose an evaluation outcome.");
  const score = body.score == null || body.score === "" ? null : Number(body.score);
  if (score != null && (Number.isNaN(score) || score < 0 || score > 100))
    throw new HttpError(400, "Score must be between 0 and 100.");
  const id = nextId("ProjectEvaluation", "EvaluationID");
  db.ProjectEvaluation.push({
    EvaluationID: id,
    EvaluatedAt: now(),
    Feedback: text(body.feedback, "Supervisor feedback", 10000, 1),
    Outcome: outcome,
    Score: score,
    ProfessorUserID: me.userId,
    SubmissionID: submissionId,
  });
  return id;
}

/* ------------------------------------------------------- accounts & catalog */

function userRows(query: URLSearchParams) {
  const search = query.get("search") ?? "";
  const role = query.get("role");
  const status = query.get("status");
  const { offset, size } = page(query);
  return sorted(
    db.UserAccount.filter(
      (user) =>
        (!search || like(user.DisplayName, search) || like(user.UniversityEmail, search)) &&
        (!role || user.Role === role) &&
        (!status || user.AccountStatus === status),
    ),
    "DisplayName",
  )
    .slice(offset, offset + size)
    .map(({ PasswordHash, ...rest }) => rest);
}

function updateUser(me: Actor, id: number, body: any) {
  const user = db.UserAccount.find((u) => u.UserID === id);
  if (!user) throw notFound("Account");
  const role = String(body.role || "");
  const status = String(body.accountStatus || "");
  if (!["Student", "Professor", "Administrator"].includes(role)) throw new HttpError(400, "Choose a role.");
  if (!["Active", "Inactive", "Restricted"].includes(status)) throw new HttpError(400, "Choose an account status.");
  if (id === me.userId && (role !== "Administrator" || status !== "Active"))
    throw conflict("You cannot deactivate your own administrator session or remove its role.");
  const activeAdmins = db.UserAccount.filter((u) => u.Role === "Administrator" && u.AccountStatus === "Active").length;
  if (user.Role === "Administrator" && user.AccountStatus === "Active" && (role !== "Administrator" || status !== "Active") && activeAdmins <= 1)
    throw conflict("The final active administrator must be preserved.");
  const hasProfile =
    db.StudentProfile.some((p) => p.UserID === id) || db.ProfessorProfile.some((p) => p.UserID === id);
  if (role !== user.Role) {
    if (hasProfile) throw conflict("An academic profile prevents role reassignment. Preserve its identity and research history.");
    if (role !== "Administrator" && (!body.academicNumber || body.departmentId == null))
      throw new HttpError(400, "A new academic role requires academicNumber and departmentId.");
    if (role === "Student") {
      db.StudentProfile.push({
        UserID: id,
        StudentNumber: String(body.academicNumber).trim(),
        DegreeProgram: String(body.degreeProgram || "Undeclared").trim(),
        StudyLevel: 1,
        CGPA: null,
        Biography: null,
        DepartmentID: Number(body.departmentId),
      });
    } else if (role === "Professor") {
      db.ProfessorProfile.push({
        UserID: id,
        StaffNumber: String(body.academicNumber).trim(),
        AcademicRank: "Pending verification",
        OfficeLocation: null,
        ResearchBiography: null,
        DepartmentID: Number(body.departmentId),
      });
    }
  }
  user.Role = role;
  user.AccountStatus = status;
  user.DisplayName = text(body.displayName, "Full name", 180, 1);
  const email = String(body.email ?? "").trim().toLowerCase();
  if (!EMAIL.test(email)) throw new HttpError(400, "Enter a valid university email address.");
  if (db.UserAccount.some((u) => u.UserID !== id && u.UniversityEmail === email))
    throw conflict("A record with this unique identity already exists.");
  user.UniversityEmail = email;
}

function profileOf(me: Actor) {
  const user = account(me.userId)!;
  const profile =
    me.role === "Student"
      ? db.StudentProfile.find((p) => p.UserID === me.userId)
      : me.role === "Professor"
        ? db.ProfessorProfile.find((p) => p.UserID === me.userId)
        : undefined;
  const department = profile ? db.Department.find((d) => d.DepartmentID === profile.DepartmentID) : undefined;
  return {
    account: {
      userId: user.UserID,
      displayName: user.DisplayName,
      universityEmail: user.UniversityEmail,
      role: user.Role,
      accountStatus: user.AccountStatus,
      createdAt: user.CreatedAt,
    },
    profile: profile ? { ...profile, DepartmentName: department ? department.DepartmentName : null } : null,
    skills:
      me.role === "Student"
        ? db.StudentSkill.filter((s) => s.UserID === me.userId)
            .sort((a, b) => String(a.Skill).localeCompare(String(b.Skill)))
            .map((s) => ({ Skill: s.Skill }))
        : [],
    researchInterests:
      me.role === "Student"
        ? db.StudentResearchInterest.filter((s) => s.UserID === me.userId)
            .sort((a, b) => String(a.ResearchInterest).localeCompare(String(b.ResearchInterest)))
            .map((s) => ({ ResearchInterest: s.ResearchInterest }))
        : [],
  };
}

function valueSet(values: unknown): string[] {
  const list = Array.isArray(values) ? values.map((v) => String(v ?? "").trim()) : [];
  if (list.length > 50 || list.some((v) => v.length < 1 || v.length > 200))
    throw new HttpError(400, "Provide at most 50 nonempty values, each with at most 200 characters.");
  return [...new Set(list)];
}

function updateProfile(me: Actor, body: any) {
  const user = account(me.userId)!;
  user.DisplayName = text(body.displayName, "Full name", 180, 1);
  if (me.role === "Student") {
    const profile = db.StudentProfile.find((p) => p.UserID === me.userId);
    if (!profile) throw notFound("Profile");
    if (!body.degreeProgram || body.studyLevel == null || body.departmentId == null)
      throw new HttpError(400, "Student updates require degreeProgram, studyLevel and departmentId.");
    profile.DegreeProgram = String(body.degreeProgram).trim();
    profile.StudyLevel = Number(body.studyLevel);
    profile.CGPA = body.cgpa == null ? null : Number(body.cgpa);
    profile.Biography = String(body.biography ?? "").trim() || null;
    profile.DepartmentID = Number(body.departmentId);
    const skills = valueSet(body.skills);
    const interests = valueSet(body.researchInterests);
    db.StudentSkill = db.StudentSkill.filter((s) => s.UserID !== me.userId);
    db.StudentResearchInterest = db.StudentResearchInterest.filter((s) => s.UserID !== me.userId);
    skills.forEach((skill) => db.StudentSkill.push({ UserID: me.userId, Skill: skill }));
    interests.forEach((interest) => db.StudentResearchInterest.push({ UserID: me.userId, ResearchInterest: interest }));
  } else if (me.role === "Professor") {
    const profile = db.ProfessorProfile.find((p) => p.UserID === me.userId);
    if (!profile) throw notFound("Profile");
    profile.OfficeLocation = String(body.officeLocation ?? "").trim() || null;
    profile.ResearchBiography = String(body.researchBiography ?? "").trim() || null;
  }
}

function catalogRows(kind: string, query: URLSearchParams) {
  const search = query.get("search") ?? "";
  const departments = kind === "departments";
  const rows = departments ? db.Department : db.ResearchArea;
  const key = departments ? "DepartmentName" : "AreaName";
  return sorted(rows.filter((row) => !search || like(row[key], search)), key);
}

function saveCatalog(kind: string, id: number | null, body: any) {
  const departments = kind === "departments";
  const name = text(body.name, "Name", 160, 1);
  const description = String(body.description ?? "").trim() || null;
  if (departments) {
    const code = String(body.code ?? "").trim();
    if (!code) throw new HttpError(400, "A department code is required.");
    if (id == null) {
      const newId = nextId("Department", "DepartmentID");
      db.Department.push({ DepartmentID: newId, DepartmentCode: code, DepartmentName: name, Description: description });
      return newId;
    }
    const row = db.Department.find((d) => d.DepartmentID === id);
    if (!row) throw notFound("Catalog record");
    Object.assign(row, { DepartmentCode: code, DepartmentName: name, Description: description });
    return id;
  }
  if (id == null) {
    const newId = nextId("ResearchArea", "AreaID");
    db.ResearchArea.push({ AreaID: newId, AreaName: name, Description: description });
    return newId;
  }
  const row = db.ResearchArea.find((a) => a.AreaID === id);
  if (!row) throw notFound("Catalog record");
  Object.assign(row, { AreaName: name, Description: description });
  return id;
}

function deleteCatalog(kind: string, id: number) {
  if (kind === "departments") {
    const referenced =
      db.StudentProfile.some((p) => p.DepartmentID === id) ||
      db.ProfessorProfile.some((p) => p.DepartmentID === id) ||
      db.ResearchProject.some((p) => p.DepartmentID === id);
    if (referenced) throw conflict("The request conflicts with a database constraint or referenced academic history.");
    const index = db.Department.findIndex((d) => d.DepartmentID === id);
    if (index < 0) throw notFound("Catalog record");
    db.Department.splice(index, 1);
    return;
  }
  if (db.ProjectArea.some((a) => a.AreaID === id))
    throw conflict("The request conflicts with a database constraint or referenced academic history.");
  const index = db.ResearchArea.findIndex((a) => a.AreaID === id);
  if (index < 0) throw notFound("Catalog record");
  db.ResearchArea.splice(index, 1);
}

/* ---------------------------------------------------------------- reports */

function progressRows(me: Actor) {
  return db.ResearchProject.filter((p) => me.role === "Administrator" || p.SupervisorUserID === me.userId)
    .sort((a, b) => a.ProjectID - b.ProjectID)
    .map((project) => {
      const teams = new Set(db.ResearchTeam.filter((t) => t.ProjectID === project.ProjectID).map((t) => t.TeamID));
      const tasks = db.Task.filter((t) => teams.has(t.TeamID));
      return {
        ProjectID: project.ProjectID,
        Title: project.Title,
        ProjectStatus: project.ProjectStatus,
        PositionCapacity: project.PositionCapacity,
        ActiveParticipants: occupancy(project.ProjectID),
        Applications: db.ResearchApplication.filter((a) => a.ProjectID === project.ProjectID).length,
        TaskCount: tasks.length,
        CompletedTasks: tasks.filter((t) => t.TaskStatus === "Completed").length,
      };
    });
}

function evaluationRows(me: Actor, minimum: number) {
  const scores = new Map<number, number[]>();
  for (const evaluation of db.ProjectEvaluation) {
    const submission = db.TaskSubmission.find((s) => s.SubmissionID === evaluation.SubmissionID);
    const task = submission ? db.Task.find((t) => t.TaskID === submission.TaskID) : undefined;
    const team = task ? db.ResearchTeam.find((t) => t.TeamID === task.TeamID) : undefined;
    const project = team ? db.ResearchProject.find((p) => p.ProjectID === team.ProjectID) : undefined;
    if (!project) continue;
    if (!(me.role === "Administrator" || project.SupervisorUserID === me.userId)) continue;
    if (evaluation.Score == null) continue;
    const list = scores.get(project.ProjectID) ?? [];
    list.push(Number(evaluation.Score));
    scores.set(project.ProjectID, list);
  }
  return [...scores.entries()]
    .filter(([, list]) => list.length >= minimum)
    .sort((a, b) => a[0] - b[0])
    .map(([projectId, list]) => {
      const project = db.ResearchProject.find((p) => p.ProjectID === projectId)!;
      const average = list.reduce((sum, value) => sum + value, 0) / list.length;
      return {
        ProjectID: projectId,
        Title: project.Title,
        EvaluationCount: list.length,
        AverageScore: Math.round(average * 10000) / 10000,
        MinimumScore: Math.min(...list),
        MaximumScore: Math.max(...list),
      };
    });
}

function summary(me: Actor) {
  if (me.role === "Administrator")
    return [
      {
        Projects: db.ResearchProject.length,
        Students: db.UserAccount.filter((u) => u.Role === "Student").length,
        Professors: db.UserAccount.filter((u) => u.Role === "Professor").length,
        Applications: db.ResearchApplication.length,
        CurrentStudentParticipants: new Set(
          db.TeamMembership.filter((m) => m.LeftAt == null).map((m) => m.StudentUserID),
        ).size,
      },
    ];
  if (me.role === "Student") {
    const mine = new Set(db.TeamMembership.filter((m) => m.StudentUserID === me.userId).map((m) => m.MembershipID));
    return [
      {
        Applications: db.ResearchApplication.filter((a) => a.StudentUserID === me.userId).length,
        ActiveProjects: new Set(
          db.TeamMembership.filter((m) => m.StudentUserID === me.userId && m.LeftAt == null).map(
            (m) => db.ResearchTeam.find((t) => t.TeamID === m.TeamID)?.ProjectID,
          ),
        ).size,
        CompletedTasks: db.Task.filter((t) => mine.has(t.MembershipID) && t.TaskStatus === "Completed").length,
      },
    ];
  }
  return progressRows(me);
}

/* ------------------------------------------------------------------- auth */

function login(body: any) {
  const email = String(body.email ?? "").trim().toLowerCase();
  const user = db.UserAccount.find((u) => u.UniversityEmail === email);
  if (!user || !verify(user.UserID, String(body.password ?? "")))
    throw new HttpError(401, "Email or password is incorrect.");
  if (user.AccountStatus !== "Active")
    throw new HttpError(403, "The account is inactive or restricted; administrator activation is required.");
  signInAs(user.UserID);
  return { userId: user.UserID, displayName: user.DisplayName, role: user.Role, expiresInSeconds: 3600 };
}

function register(body: any) {
  const role = String(body.role || "");
  if (!["Student", "Professor"].includes(role)) throw new HttpError(400, "Public registration allows Student or Professor only.");
  const email = String(body.email ?? "").trim().toLowerCase();
  if (!EMAIL.test(email)) throw new HttpError(400, "Enter a valid university email address.");
  if (db.UserAccount.some((u) => u.UniversityEmail === email))
    throw conflict("A record with this unique identity already exists.");
  const password = String(body.password ?? "");
  if (password.length < 12 || password.length > 128) throw new HttpError(400, "Use a password containing 12 to 128 characters.");
  const departmentId = Number(body.departmentId);
  if (!db.Department.some((d) => d.DepartmentID === departmentId)) throw new HttpError(400, "Select an existing department.");
  const id = nextId("UserAccount", "UserID");
  db.UserAccount.push({
    UserID: id,
    UniversityEmail: email,
    DisplayName: text(body.displayName, "Full name", 180, 1),
    PasswordHash: "",
    Role: role,
    AccountStatus: role === "Professor" ? "Inactive" : "Active",
    CreatedAt: now(),
  });
  passwords.set(id, password);
  if (role === "Student") {
    db.StudentProfile.push({
      UserID: id,
      StudentNumber: text(body.number, "Student number", 40, 1),
      DegreeProgram: text(body.degreeProgram, "Degree program", 160, 1),
      StudyLevel: positive(body.studyLevel ?? 1, "Study level"),
      CGPA: null,
      Biography: null,
      DepartmentID: departmentId,
    });
  } else {
    db.ProfessorProfile.push({
      UserID: id,
      StaffNumber: text(body.number, "Staff number", 40, 1),
      AcademicRank: "Pending verification",
      OfficeLocation: null,
      ResearchBiography: null,
      DepartmentID: departmentId,
    });
  }
  return {
    status: role === "Professor" ? "Inactive" : "Active",
    message:
      role === "Professor"
        ? "Faculty account created; administrator verification is required."
        : "Student account created.",
  };
}

function changePassword(me: Actor, body: any) {
  if (!verify(me.userId, String(body.currentPassword ?? "")))
    throw new HttpError(400, "Current password is incorrect.");
  const next = String(body.newPassword ?? "");
  if (next.length < 12 || next.length > 128) throw new HttpError(400, "Use a password containing 12 to 128 characters.");
  passwords.set(me.userId, next);
  signInAs(null);
  return { message: "Password updated. Sign in again; all previous credential versions are invalid." };
}

function createAdministrator(me: Actor, body: any) {
  requireRole("Administrator");
  const email = String(body.email ?? "").trim().toLowerCase();
  if (!EMAIL.test(email)) throw new HttpError(400, "Enter a valid university email address.");
  if (db.UserAccount.some((u) => u.UniversityEmail === email))
    throw conflict("A record with this unique identity already exists.");
  const password = String(body.password ?? "");
  if (password.length < 12 || password.length > 128) throw new HttpError(400, "Use a password containing 12 to 128 characters.");
  const id = nextId("UserAccount", "UserID");
  db.UserAccount.push({
    UserID: id,
    UniversityEmail: email,
    DisplayName: text(body.displayName, "Full name", 180, 1),
    PasswordHash: "",
    Role: "Administrator",
    AccountStatus: "Active",
    CreatedAt: now(),
  });
  passwords.set(id, password);
  return { id };
}

function visibility(me: Actor, projectId: number, value: string) {
  requireRole("Administrator");
  const project = db.ResearchProject.find((p) => p.ProjectID === projectId);
  if (!project) throw notFound("Research project");
  if (!["Visible", "Hidden"].includes(value)) throw new HttpError(400, "Choose a visibility value.");
  project.Visibility = value;
  if (value === "Hidden" && project.ProjectStatus === "Open") project.ProjectStatus = "Closed";
}

/* ----------------------------------------------------------------- router */

const created = (body: any): Result => ({ status: 201, body });
const noContent = (): Result => ({ status: 204 });
const ok = (body: any): Result => ({ status: 200, body });

function number(segment: string | undefined): number {
  const value = Number(segment);
  if (!Number.isInteger(value) || value < 1) throw notFound("Record");
  return value;
}

export function handle(method: string, path: string, query: URLSearchParams, body: any): Result {
  try {
    const parts = path.replace(/^\/+|\/+$/g, "").split("/").filter(Boolean);
    const head = parts[0] ?? "";
    const second = parts[1];
    const third = parts[2];

    if (head === "health")
      return ok({ status: "Running", databaseConnected: "Static demo: the seed dataset is served from the browser." });

    if (head === "auth") {
      if (method === "POST" && second === "login") return ok(login(body));
      if (method === "POST" && second === "register") return created(register(body));
      if (method === "POST" && second === "logout") {
        signInAs(null);
        return noContent();
      }
      if (method === "POST" && second === "password") return ok(changePassword(requireActor(), body));
      throw notFound("Endpoint");
    }

    if (head === "catalog") {
      const kind = second === "areas" ? "areas" : "departments";
      if (method === "GET" && (second === "departments" || second === "areas")) return ok(catalogRows(kind, query));
      requireActor();
      if (method === "POST" && !third) {
        requireRole("Administrator");
        return created({ id: saveCatalog(kind, null, body) });
      }
      if (method === "PUT" && third) {
        requireRole("Administrator");
        return noContentAfter(saveCatalog(kind, number(third), body));
      }
      if (method === "DELETE" && third) {
        requireRole("Administrator");
        deleteCatalog(kind, number(third));
        return noContent();
      }
      throw notFound("Endpoint");
    }

    if (head === "me") {
      const me = requireActor();
      if (method === "GET") return ok(profileOf(me));
      if (method === "PUT") {
        updateProfile(me, body);
        return noContent();
      }
      throw notFound("Endpoint");
    }

    if (head === "projects") {
      const me = requireActor();
      if (method === "GET" && !second) {
        const { offset, size } = page(query);
        return ok(projectScope(me, null, query).slice(offset, offset + size));
      }
      if (method === "POST" && !second) {
        requireRole("Professor");
        return created({ id: saveProject(me, null, body) });
      }
      const projectId = number(second);
      if (method === "GET" && !third) {
        const project = projectScope(me, projectId)[0];
        if (!project) throw notFound("Research project");
        return ok({
          project,
          areas: projectAreas(projectId),
          requirements: db.ProjectRequirement.filter((r) => r.ProjectID === projectId).sort(
            (a, b) => Number(b.IsMandatory) - Number(a.IsMandatory) || a.RequirementID - b.RequirementID,
          ),
        });
      }
      if (method === "PUT" && !third) {
        saveProject(me, projectId, body);
        return noContent();
      }
      if (method === "POST" && third === "status") {
        projectStatus(me, projectId, String(body.status || ""));
        return noContent();
      }
      if (third === "requirements") {
        requireRole("Professor");
        const requirementId = parts[3] ? number(parts[3]) : null;
        if (method === "POST" && !requirementId) return created({ id: requirement(me, projectId, null, body) });
        if (method === "PUT" && requirementId) {
          requirement(me, projectId, requirementId, body);
          return noContent();
        }
        if (method === "DELETE" && requirementId) {
          requirement(me, projectId, requirementId, null);
          return noContent();
        }
      }
      if (method === "GET" && third === "workspace") {
        const project = projectScope(me, projectId)[0];
        if (!project) throw notFound("Research project");
        const memberships = db.TeamMembership.filter((m) =>
          db.ResearchTeam.some((t) => t.TeamID === m.TeamID && t.ProjectID === projectId),
        )
          .sort((a, b) => String(a.JoinedAt).localeCompare(String(b.JoinedAt)))
          .map((membership) => {
            const team = db.ResearchTeam.find((t) => t.TeamID === membership.TeamID);
            const student = account(membership.StudentUserID);
            return {
              ...membership,
              DisplayName: student ? student.DisplayName : null,
              TeamName: team ? team.TeamName : null,
            };
          });
        if (me.role === "Student" && !memberships.some((m) => m.StudentUserID === me.userId)) throw forbidden();
        return ok({
          project,
          teams: db.ResearchTeam.filter((t) => t.ProjectID === projectId).sort((a, b) => a.TeamID - b.TeamID),
          memberships,
          milestones: db.Milestone.filter((m) => m.ProjectID === projectId).sort((a, b) =>
            String(a.DueAt).localeCompare(String(b.DueAt)),
          ),
          tasks: taskRows(me, projectId, null).slice(0, 100),
        });
      }
      if (method === "POST" && third === "applications") {
        requireRole("Student");
        return created({ id: apply(me, projectId, body) });
      }
      if (method === "POST" && third === "teams") {
        requireRole("Professor");
        return created({ id: createTeam(me, projectId, body) });
      }
      if (method === "POST" && third === "milestones") {
        requireRole("Professor");
        return created({ id: saveMilestone(me, projectId, null, body) });
      }
      if (method === "POST" && third === "tasks") {
        requireRole("Professor");
        return created({ id: saveTask(me, projectId, null, body) });
      }
      throw notFound("Endpoint");
    }

    if (head === "applications") {
      const me = requireActor();
      if (method === "GET" && !second) {
        const { offset, size } = page(query);
        return ok(applicationRows(me, query.get("projectId") ? Number(query.get("projectId")) : null, query.get("status")).slice(offset, offset + size));
      }
      const id = number(second);
      if (method === "POST" && third === "withdraw") {
        requireRole("Student");
        withdraw(me, id);
        return noContent();
      }
      if (method === "POST" && third === "decision") {
        requireRole("Professor");
        decide(me, id, body);
        return noContent();
      }
      throw notFound("Endpoint");
    }

    if (head === "tasks") {
      const me = requireActor();
      if (method === "GET" && !second) {
        const { offset, size } = page(query);
        return ok(taskRows(me, query.get("projectId") ? Number(query.get("projectId")) : null, null).slice(offset, offset + size));
      }
      const taskId = number(second);
      if (method === "GET" && !third) {
        const task = taskRows(me, null, taskId)[0];
        if (!task) throw notFound("Task");
        return ok(task);
      }
      if (method === "PUT" && !third) {
        requireRole("Professor");
        saveTask(me, Number(taskRows(me, null, taskId)[0]?.ProjectID ?? 0), taskId, body);
        return noContent();
      }
      if (method === "POST" && third === "status") {
        requireRole("Professor");
        taskStatus(me, taskId, String(body.status || ""));
        return noContent();
      }
      if (third === "submissions") {
        if (method === "GET") {
          if (!taskRows(me, null, taskId)[0]) throw notFound("Task");
          return ok(submissionRows(taskId));
        }
        if (method === "POST") {
          requireRole("Student");
          return created({ id: submit(me, taskId, body) });
        }
      }
      throw notFound("Endpoint");
    }

    if (head === "submissions") {
      requireActor();
      const id = number(second);
      if (method === "POST" && third === "evaluation") {
        requireRole("Professor");
        return created({ id: evaluate(requireActor(), id, body) });
      }
      throw notFound("Endpoint");
    }

    if (head === "teams") {
      requireActor();
      const id = number(second);
      if (method === "POST" && third === "archive") {
        requireRole("Professor");
        archiveTeam(requireActor(), id);
        return noContent();
      }
      if (method === "POST" && third === "memberships") {
        requireRole("Professor");
        return created({ id: rejoin(requireActor(), id, body) });
      }
      throw notFound("Endpoint");
    }

    if (head === "memberships") {
      requireActor();
      const id = number(second);
      if (method === "DELETE") {
        requireRole("Professor");
        endMembership(requireActor(), id);
        return noContent();
      }
      throw notFound("Endpoint");
    }

    if (head === "milestones") {
      requireActor();
      const id = number(second);
      if (method === "PUT") {
        requireRole("Professor");
        const milestone = db.Milestone.find((m) => m.MilestoneID === id);
        if (!milestone) throw notFound("Milestone");
        saveMilestone(requireActor(), milestone.ProjectID, id, body);
        return noContent();
      }
      if (method === "POST" && third === "complete") {
        requireRole("Professor");
        completeMilestone(requireActor(), id);
        return noContent();
      }
      throw notFound("Endpoint");
    }

    if (head === "admin") {
      const me = requireActor();
      requireRole("Administrator");
      if (method === "GET" && second === "users" && !third) return ok(userRows(query));
      if (method === "PUT" && second === "users" && third) {
        updateUser(me, number(third), body);
        return noContent();
      }
      if (method === "POST" && second === "administrators") return created(createAdministrator(me, body));
      if (method === "PUT" && second === "projects" && parts[2] && parts[3] === "visibility") {
        visibility(me, number(parts[2]), String(body.visibility || ""));
        return noContent();
      }
      throw notFound("Endpoint");
    }

    if (head === "reports") {
      const me = requireActor();
      if (method === "GET" && second === "summary") return ok(summary(me));
      if (method === "GET" && second === "projects") {
        if (me.role === "Student") throw forbidden();
        return ok(progressRows(me));
      }
      if (method === "GET" && second === "evaluations") {
        if (me.role === "Student") throw forbidden();
        return ok(evaluationRows(me, Math.max(1, Number(query.get("minimumEvaluations") || 1))));
      }
      throw notFound("Endpoint");
    }

    throw notFound("Endpoint");
  } catch (error) {
    if (error instanceof HttpError) return { status: error.status, body: { detail: error.message } };
    return {
      status: 500,
      body: { detail: "The demo data layer could not complete this request: " + String((error as Error)?.message ?? error) },
    };
  }
}

/** PUT catalog endpoints answer 204 even though the save returns an id. */
function noContentAfter(_id: number): Result {
  return noContent();
}
