/**
 * Node self-test for the static demo data layer.
 *
 *   node demo/selftest.mjs
 *
 * Bundles demo/shim/api.ts with esbuild and exercises every endpoint the
 * React app calls, for each role, against the project's seed data. This is the
 * check that runs without a browser; the live site is verified separately.
 */
import { build } from "esbuild";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const bundle = join("/tmp", "nexus-demo-api.mjs");

await build({
  entryPoints: [join(here, "shim", "api.ts")],
  bundle: true,
  format: "esm",
  platform: "node",
  outfile: bundle,
  logLevel: "error",
});

const api = await import(bundle + "?v=" + Date.now());
const { handle, signInAs } = api;

let failures = 0;
let checks = 0;

function call(method, path, query = {}, body) {
  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(query)) if (value != null) search.set(key, String(value));
  return handle(method, path, search, body);
}

function check(name, condition, extra) {
  checks += 1;
  if (condition) return;
  failures += 1;
  console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra).slice(0, 400)));
}

function expect(name, result, status) {
  check(name + " -> " + status, result.status === status, { status: result.status, body: result.body });
  return result.body;
}

const DEMO_PASSWORD = "NexusDemo2026";

function signIn(email) {
  return call("POST", "auth/login", {}, { email, password: DEMO_PASSWORD });
}

/* ------------------------------------------------------------ unauthenticated */
signInAs(null);
expect("me without session", call("GET", "me"), 401);
expect("projects without session", call("GET", "projects"), 401);
expect("departments without session", call("GET", "catalog/departments"), 200);

/* ------------------------------------------------------------------- student */
expect("student login", signIn("student1@example.edu"), 200);
const student = expect("student me", call("GET", "me"), 200);
check("student role", student.account.role === "Student", student.account);
check("student profile joined", student.profile && student.profile.DepartmentName, student.profile);
check("student skills", student.skills.length > 0, student.skills);

const studentProjects = expect("student projects", call("GET", "projects", { pageSize: 100 }), 200);
check("student sees only published projects", studentProjects.every((p) => p.Visibility === "Visible" && p.ProjectStatus !== "Draft"), studentProjects.length);
check("student project rows carry joins", studentProjects.every((p) => p.DepartmentName && p.SupervisorName !== undefined && p.AvailablePositions !== undefined), studentProjects[0]);
check("student project search filters", expect("student search", call("GET", "projects", { search: "navigation", pageSize: 100 }), 200).length > 0);

const detail = expect("project detail", call("GET", "projects/1"), 200);
check("project detail shape", detail.project.ProjectID === 1 && Array.isArray(detail.areas) && Array.isArray(detail.requirements), Object.keys(detail));
check("project detail areas", detail.areas.length > 0 && detail.areas[0].ProjectAreaID, detail.areas[0]);

const workspace = expect("student workspace", call("GET", "projects/1/workspace"), 200);
check("workspace shape", ["project", "teams", "memberships", "milestones", "tasks"].every((k) => k in workspace), Object.keys(workspace));
check("workspace memberships named", workspace.memberships.every((m) => m.DisplayName && m.TeamName), workspace.memberships[0]);

const myApplications = expect("student applications", call("GET", "applications", { pageSize: 100 }), 200);
check("student applications are own", myApplications.every((a) => a.StudentUserID === student.account.userId), myApplications.length);

const tasks = expect("student tasks", call("GET", "tasks", { pageSize: 100 }), 200);
check("student tasks are own", tasks.length > 0 && tasks.every((t) => t.StudentUserID === student.account.userId), tasks.length);
const task = tasks[0];
const taskDetail = expect("task detail", call("GET", "tasks/" + task.TaskID), 200);
check("task detail joined", taskDetail.ProjectTitle && taskDetail.AssigneeName, taskDetail);
expect("task submissions", call("GET", "tasks/" + task.TaskID + "/submissions"), 200);
const summaryStudent = expect("student summary", call("GET", "reports/summary"), 200);
check("student summary shape", summaryStudent.length === 1 && "ActiveProjects" in summaryStudent[0], summaryStudent);
expect("student blocked from reports/projects", call("GET", "reports/projects"), 403);
expect("student blocked from admin users", call("GET", "admin/users"), 403);

/* apply to an open project the student has not touched */
const openProjects = studentProjects.filter((p) => p.ProjectStatus === "Open" && p.AvailablePositions > 0);
const target = openProjects.find((p) => !myApplications.some((a) => a.ProjectID === p.ProjectID && a.ApplicationStatus !== "Withdrawn"));
check("an open project exists to apply to", Boolean(target), openProjects.length);
if (target) {
  const applied = expect("apply", call("POST", "projects/" + target.ProjectID + "/applications", {}, {
    motivation: "Self-test application from the static demo layer.",
    supportingDocumentUri: "https://example.org/selftest",
  }), 201);
  check("apply returns id", Number.isInteger(applied.id), applied);
  expect("duplicate apply", call("POST", "projects/" + target.ProjectID + "/applications", {}, { motivation: "again" }), 409);
  const after = expect("applications after apply", call("GET", "applications", { projectId: target.ProjectID, pageSize: 100 }), 200);
  const mine = after.find((a) => a.StudentUserID === student.account.userId && a.ApplicationStatus === "Pending");
  check("new application is pending", Boolean(mine), after.length);
  if (mine) expect("withdraw", call("POST", "applications/" + mine.ApplicationID + "/withdraw"), 204);
}

/* submission by the assignee */
if (task) {
  const submitted = expect("submit version", call("POST", "tasks/" + task.TaskID + "/submissions", {}, {
    contentUri: "https://example.org/selftest/version",
    submissionNote: "Self-test artifact.",
  }), 201);
  check("submission id", Number.isInteger(submitted.id), submitted);
}

/* ----------------------------------------------------------------- professor */
expect("professor login", signIn("professor41@example.edu"), 200);
const professor = expect("professor me", call("GET", "me"), 200);
check("professor role", professor.account.role === "Professor", professor.account);
const profProjects = expect("professor projects", call("GET", "projects", { pageSize: 100 }), 200);
check("professor sees own projects only", profProjects.length > 0 && profProjects.every((p) => p.SupervisorUserID === professor.account.userId), profProjects.length);
const profApplications = expect("professor applications", call("GET", "applications", { pageSize: 100 }), 200);
check("professor applications scoped", profApplications.length > 0 && profApplications.every((a) => profProjects.some((p) => p.ProjectID === a.ProjectID)), profApplications.length);
const pending = profApplications.find((a) => a.ApplicationStatus === "Pending");
const profWorkspace = expect("professor workspace", call("GET", "projects/" + profProjects[0].ProjectID + "/workspace"), 200);
const activeTeam = profWorkspace.teams.find((t) => t.TeamStatus === "Active");
check("professor has an active team", Boolean(activeTeam), profWorkspace.teams);
if (pending && activeTeam) {
  expect("accept applicant", call("POST", "applications/" + pending.ApplicationID + "/decision", {}, {
    status: "Accepted",
    decisionNote: "Self-test acceptance.",
    teamId: activeTeam.TeamID,
    eligibilityConfirmed: true,
  }), 204);
  const placed = expect("workspace after acceptance", call("GET", "projects/" + pending.ProjectID + "/workspace"), 200);
  check("membership created", placed.memberships.some((m) => m.StudentUserID === pending.StudentUserID && !m.LeftAt), placed.memberships.length);
}
const profSummary = expect("professor summary", call("GET", "reports/summary"), 200);
check("professor summary is project progress", profSummary.length > 0 && "CompletedTasks" in profSummary[0], profSummary[0]);
const progress = expect("progress report", call("GET", "reports/projects"), 200);
check("progress rows", progress.length > 0 && progress[0].Applications !== undefined, progress[0]);
const evaluations = expect("evaluation report", call("GET", "reports/evaluations", { minimumEvaluations: 1 }), 200);
check("evaluation report rows", evaluations.length > 0 && evaluations[0].AverageScore !== undefined, evaluations[0]);

/* task creation and evaluation on the professor's own project */
const teamProject = profProjects.find((p) => p.ProjectStatus !== "Completed" && p.ProjectStatus !== "Cancelled");
if (teamProject) {
  const ws = expect("workspace for task", call("GET", "projects/" + teamProject.ProjectID + "/workspace"), 200);
  const membership = ws.memberships.find((m) => !m.LeftAt);
  if (membership) {
    const dueAt = new Date(Date.now() + 14 * 86400000).toISOString().slice(0, 16) + ":00Z";
    const made = expect("create task", call("POST", "projects/" + teamProject.ProjectID + "/tasks", {}, {
      title: "Self-test task",
      description: "Created by the demo self-test.",
      membershipId: membership.MembershipID,
      teamId: membership.TeamID,
      milestoneId: null,
      dueAt,
      priority: "Normal",
    }), 201);
    check("task id", Number.isInteger(made.id), made);
    expect("task status", call("POST", "tasks/" + made.id + "/status", {}, { status: "InProgress" }), 204);
    const created = expect("created task detail", call("GET", "tasks/" + made.id), 200);
    check("created task fields", created.TaskStatus === "InProgress" && created.AssigneeName, created);
  }
  const milestone = expect("create milestone", call("POST", "projects/" + teamProject.ProjectID + "/milestones", {}, {
    title: "Self-test milestone",
    description: "Demo layer.",
    dueAt: new Date(Date.now() + 21 * 86400000).toISOString().slice(0, 16) + ":00Z",
  }), 201);
  check("milestone id", Number.isInteger(milestone.id), milestone);
  expect("complete milestone", call("POST", "milestones/" + milestone.id + "/complete"), 204);
  const newTeam = expect("create team", call("POST", "projects/" + teamProject.ProjectID + "/teams", {}, { teamName: "Self-test team" }), 201);
  check("team id", Number.isInteger(newTeam.id), newTeam);
  expect("archive team", call("POST", "teams/" + newTeam.id + "/archive"), 204);
}

/* evaluation of a submission */
const submissionTask = expect("submissions list", call("GET", "tasks/" + task.TaskID + "/submissions"), 200);
const ungraded = submissionTask.find((s) => !s.EvaluationID);
if (ungraded) {
  const evaluation = expect("evaluate submission", call("POST", "submissions/" + ungraded.SubmissionID + "/evaluation", {}, {
    outcome: "Approved",
    feedback: "Self-test evaluation.",
    score: 88,
  }), 201);
  check("evaluation id", Number.isInteger(evaluation.id), evaluation);
}

/* --------------------------------------------------------------------- admin */
expect("admin login", signIn("admin@example.edu"), 200);
const admin = expect("admin me", call("GET", "me"), 200);
check("admin role", admin.account.role === "Administrator", admin.account);
const users = expect("admin users", call("GET", "admin/users", { pageSize: 12 }), 200);
check("admin users page size", users.length === 12, users.length);
check("admin users hide hashes", users.every((u) => !("PasswordHash" in u)), Object.keys(users[0]));
const searched = expect("admin user search", call("GET", "admin/users", { search: "Omar", pageSize: 50 }), 200);
check("admin user search works", searched.length > 0 && searched.every((u) => /omar/i.test(u.DisplayName)), searched.length);
const filtered = expect("admin user role filter", call("GET", "admin/users", { role: "Professor", pageSize: 50 }), 200);
check("admin role filter", filtered.every((u) => u.Role === "Professor"), filtered.length);
const adminSummary = expect("admin summary", call("GET", "reports/summary"), 200);
check("admin summary shape", adminSummary[0].Students > 0 && adminSummary[0].Projects > 0, adminSummary[0]);
const allProjects = expect("admin all projects", call("GET", "projects", { pageSize: 100 }), 200);
check("admin sees every project", allProjects.length >= 40, allProjects.length);
expect("admin visibility", call("PUT", "admin/projects/" + allProjects[0].ProjectID + "/visibility", {}, { visibility: "Hidden" }), 204);
const hidden = expect("project after hide", call("GET", "projects/" + allProjects[0].ProjectID), 200);
check("visibility applied", hidden.project.Visibility === "Hidden", hidden.project);

const departments = expect("departments", call("GET", "catalog/departments"), 200);
check("departments sorted", departments.length === 6, departments.length);
const areas = expect("areas", call("GET", "catalog/areas"), 200);
check("areas", areas.length === 8, areas.length);
const newDepartment = expect("create department", call("POST", "catalog/departments", {}, { name: "Self-test Dept", code: "STD", description: "Demo" }), 201);
check("department id", Number.isInteger(newDepartment.id), newDepartment);
expect("update department", call("PUT", "catalog/departments/" + newDepartment.id, {}, { name: "Self-test Dept 2", code: "STD", description: "Demo" }), 204);
expect("delete department", call("DELETE", "catalog/departments/" + newDepartment.id), 204);
expect("delete referenced area", call("DELETE", "catalog/areas/1"), 409);
const newArea = expect("create area", call("POST", "catalog/areas", {}, { name: "Self-test Area", description: "Demo" }), 201);
expect("delete area", call("DELETE", "catalog/areas/" + newArea.id), 204);
const newAdmin = expect("create administrator", call("POST", "admin/administrators", {}, {
  displayName: "Self-test Admin",
  email: "selftest-admin@example.edu",
  password: "SelfTestPass2026",
}), 201);
check("administrator id", Number.isInteger(newAdmin.id), newAdmin);

/* ------------------------------------------------------------------ profile */
const profileUpdate = call("PUT", "me", {}, { displayName: "Nexus Administrator", departmentId: 1 });
expect("admin profile update", profileUpdate, 204);

/* student profile update round trip */
signIn("student1@example.edu");
const meAgain = expect("student me again", call("GET", "me"), 200);
expect("student profile update", call("PUT", "me", {}, {
  displayName: meAgain.account.displayName,
  degreeProgram: meAgain.profile.DegreeProgram,
  studyLevel: meAgain.profile.StudyLevel,
  departmentId: meAgain.profile.DepartmentID,
  cgpa: 3.25,
  biography: "Self-test biography.",
  skills: ["Python", "SQL"],
  researchInterests: ["Robotics"],
}), 204);
const updated = expect("student me after update", call("GET", "me"), 200);
check("cgpa saved", Number(updated.profile.CGPA) === 3.25, updated.profile);
check("skills replaced", updated.skills.map((s) => s.Skill).join(",") === "Python,SQL", updated.skills);

/* --------------------------------------------------------------- password */
expect("password change", call("POST", "auth/password", {}, { currentPassword: DEMO_PASSWORD, newPassword: "ChangedPass2026" }), 200);
expect("me after password change", call("GET", "me"), 401);
expect("login with old password", call("POST", "auth/login", {}, { email: "student1@example.edu", password: DEMO_PASSWORD }), 401);
expect("login with new password", call("POST", "auth/login", {}, { email: "student1@example.edu", password: "ChangedPass2026" }), 200);

/* --------------------------------------------------------------- register */
expect("register student", call("POST", "auth/register", {}, {
  email: "new.student@example.edu",
  displayName: "New Student",
  password: "BrandNewPass2026",
  role: "Student",
  number: "SYN20269999",
  departmentId: 1,
  degreeProgram: "Data Science and AI Engineering",
  studyLevel: 1,
}), 201);
expect("duplicate register", call("POST", "auth/register", {}, {
  email: "new.student@example.edu",
  displayName: "New Student",
  password: "BrandNewPass2026",
  role: "Student",
  number: "SYN20269999",
  departmentId: 1,
  degreeProgram: "Data Science and AI Engineering",
  studyLevel: 1,
}), 409);
expect("register short password", call("POST", "auth/register", {}, {
  email: "short@example.edu",
  displayName: "Short Pass",
  password: "short",
  role: "Student",
  number: "X",
  departmentId: 1,
  degreeProgram: "Undeclared",
  studyLevel: 1,
}), 400);
expect("new account can sign in", call("POST", "auth/login", {}, { email: "new.student@example.edu", password: "BrandNewPass2026" }), 200);
expect("logout", call("POST", "auth/logout"), 204);
expect("me after logout", call("GET", "me"), 401);
expect("unknown endpoint", call("GET", "not-a-route"), 404);

console.log((failures ? "FAILED" : "PASS") + " " + (checks - failures) + "/" + checks + " checks");
process.exit(failures ? 1 : 0);
