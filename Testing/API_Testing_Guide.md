# API Testing Guide

This API uses real Microsoft SQL Server tables. Start it from Backend/ZewailNexus.API with `dotnet run --launch-profile http`. The verified development base URL is **http://localhost:5080**. GET /api/health checks the process; authenticated GET /api/health/database actually queries SQL Server. The React portal is served at the same base URL.

## 1. Choose a testing mechanism

Import Postman_Collection.json into Postman, or import the running /openapi/v1.json contract. The collection covers all 51 operations. Set private variables email, password and newPassword locally; none are provided in the package. Keep Postman's cookie jar enabled. Login stores the HttpOnly cookie automatically. Sign in again when changing roles because one cookie jar/host holds one active identity. Use separate Postman sessions or the PowerShell sessions below when demonstrating different users simultaneously.

Set projectId, teamId, applicationId, membershipId, milestoneId, taskId and submissionId from the actual returned IDs. Seed IDs are examples; do not assume they belong to a newly registered professor. Collection items are individual examples, not a safe sequential collection runner. Some examples refer to historical records and intentionally conflict until suitable prerequisites exist.

All response examples below are representative shapes. IDs vary with the actual database. JSON property casing on DTO objects is camelCase; database row dictionaries retain SQL column names such as ProjectID and ApplicationStatus.

## 2. Prepare independent role sessions

First bootstrap the administrator using Setup_Guide.md. In PowerShell, define:

```powershell
$base = 'http://localhost:5080'
$adminEmail = Read-Host 'Bootstrap administrator email'
$adminPassword = Read-Host 'Private demo administrator password'
$studentEmail = 'demo-student@example.edu'
$facultyEmail = 'demo-professor@example.edu'
$demoPassword = Read-Host 'New synthetic-account password (12+ characters)'
$adminBody = @{ email=$adminEmail; password=$adminPassword } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/api/auth/login" -ContentType 'application/json' -Body $adminBody -SessionVariable adminSession
Invoke-RestMethod -Uri "$base/api/health/database" -WebSession $adminSession
```

Expected login: HTTP 200 with `{ "userId": 81, "displayName": "...", "role": "Administrator", "expiresInSeconds": 3600 }`. Database health returns an array containing DatabaseName, EngineVersion and TableCount. A fresh installation has 17 tables. User IDs are illustrative.

Register synthetic accounts once using unused emails and academic numbers:

```powershell
$studentBody = @{ email=$studentEmail; displayName='Synthetic Demo Student'; password=$demoPassword; role='Student'; number='SYN-DEMO-ST001'; departmentId=1; degreeProgram='Data Science and AI Engineering'; studyLevel=2 } | ConvertTo-Json
$student = Invoke-RestMethod -Method Post -Uri "$base/api/auth/register" -ContentType 'application/json' -Body $studentBody
$facultyBody = @{ email=$facultyEmail; displayName='Synthetic Demo Professor'; password=$demoPassword; role='Professor'; number='SYN-DEMO-PR001'; departmentId=1; degreeProgram='Faculty registration'; studyLevel=1 } | ConvertTo-Json
$faculty = Invoke-RestMethod -Method Post -Uri "$base/api/auth/register" -ContentType 'application/json' -Body $facultyBody
```

Expected: HTTP 201, `{ "id": ..., "status": "Active", ... }` for Student and Inactive for Professor. RegisterRequest is shared, so degreeProgram/studyLevel must be present for faculty registration but are not persisted as faculty attributes. The schema's AcademicRank is initially `Pending verification`; the current API does not expose rank editing.

Activate the faculty account as Administrator, then log in with independent sessions:

```powershell
$activation = @{ displayName='Synthetic Demo Professor'; email=$facultyEmail; role='Professor'; accountStatus='Active' } | ConvertTo-Json
Invoke-RestMethod -Method Put -Uri "$base/api/admin/users/$($faculty.id)" -ContentType 'application/json' -Body $activation -WebSession $adminSession
$login = @{ email=$facultyEmail; password=$demoPassword } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/api/auth/login" -ContentType 'application/json' -Body $login -SessionVariable facultySession
$login = @{ email=$studentEmail; password=$demoPassword } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/api/auth/login" -ContentType 'application/json' -Body $login -SessionVariable studentSession
```

Expected activation: HTTP 204, no body. Faculty login before activation returns 403. Student attempts at administrator endpoints return 403. Anonymous project access returns 401.

## 3. Create and publish a project as Professor

Adjust dates to future UTC values if demonstrating after January 2027:

```powershell
$projectBody = @{ title='Low-Cost Nile Water Quality Research'; description='Study affordable sensor calibration and reproducible data analysis.'; departmentId=1; positionCapacity=4; applicationDeadline='2027-01-30T20:00:00Z'; startDate='2027-02-01'; endDate='2027-05-31'; areaIds=@(1,2) } | ConvertTo-Json
$project = Invoke-RestMethod -Method Post -Uri "$base/api/projects" -ContentType 'application/json' -Body $projectBody -WebSession $facultySession
$criterion = @{ requirementType='Skill'; criterionText='Python data analysis'; isMandatory=$true } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/api/projects/$($project.id)/requirements" -ContentType 'application/json' -Body $criterion -WebSession $facultySession
Invoke-RestMethod -Method Post -Uri "$base/api/projects/$($project.id)/status" -ContentType 'application/json' -Body '{"status":"Open"}' -WebSession $facultySession
```

The project is initially Draft and Hidden. Publishing requires a future application deadline, start date, at least one area and positive capacity. Expected: create 201 with `{ "id": ... }`; status 204. Professor IDs come from the authenticated session, not an editable supervisorId body property.

## 4. Search and apply as Student

```powershell
Invoke-RestMethod -Uri "$base/api/projects?search=Nile&departmentId=1&areaId=1&page=1&pageSize=40" -WebSession $studentSession
Invoke-RestMethod -Uri "$base/api/projects/$($project.id)" -WebSession $studentSession
$applicationBody = @{ motivation='I can contribute Python and SQL analysis.'; supportingDocumentUri='https://example.org/synthetic/cv' } | ConvertTo-Json
$application = Invoke-RestMethod -Method Post -Uri "$base/api/projects/$($project.id)/applications" -ContentType 'application/json' -Body $applicationBody -WebSession $studentSession
Invoke-RestMethod -Uri "$base/api/applications" -WebSession $studentSession
```

Expected: search rows have ProjectID, Title and derived AvailablePositions; details contain project, areas and requirements. Application create returns 201 with an ID; GET shows Pending. Duplicate candidacy returns 409. A Pending application can be withdrawn using POST /api/applications/{id}/withdraw; do that on a separate application if you intend to continue acceptance here. Withdrawal preserves the unique candidacy history and cannot be reapplied under the same student/project pair.

## 5. Accept with atomic placement as Professor

```powershell
$teamBody = @{ teamName='Nile Research Team' } | ConvertTo-Json
$team = Invoke-RestMethod -Method Post -Uri "$base/api/projects/$($project.id)/teams" -ContentType 'application/json' -Body $teamBody -WebSession $facultySession
$decision = @{ status='Accepted'; decisionNote='Academic eligibility reviewed and confirmed.'; teamId=$team.id; eligibilityConfirmed=$true } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/api/applications/$($application.id)/decision" -ContentType 'application/json' -Body $decision -WebSession $facultySession
$workspace = Invoke-RestMethod -Uri "$base/api/projects/$($project.id)/workspace" -WebSession $facultySession
$workspace | ConvertTo-Json -Depth 8
```

Expected: decision 204. Accepted and initial TeamMembership commit together with equal ReviewedAt/JoinedAt timestamps. Capacity conflict returns 409 and leaves the application Pending. Inspect the workspace memberships array and take the actual MembershipID for the student. A rejection uses status=Rejected, a decisionNote, no teamId, and does not create membership. Textual eligibility is reviewed by the supervisor; the API does not pretend to infer it from free text.

## 6. Assign milestone and task, submit, then evaluate

```powershell
$membershipId = ($workspace.memberships | Where-Object { $_.StudentUserID -eq $student.id -and $null -eq $_.LeftAt } | Select-Object -First 1).MembershipID
$milestoneBody = @{ title='Literature Review'; description='Review water quality sensor calibration.'; dueAt='2027-02-15T18:00:00Z' } | ConvertTo-Json
$milestone = Invoke-RestMethod -Method Post -Uri "$base/api/projects/$($project.id)/milestones" -ContentType 'application/json' -Body $milestoneBody -WebSession $facultySession
$taskBody = @{ title='Prepare Literature Dataset'; description='Submit a reproducible methods document.'; teamId=$team.id; membershipId=$membershipId; milestoneId=$milestone.id; dueAt='2027-02-14T18:00:00Z'; priority='Normal' } | ConvertTo-Json
$task = Invoke-RestMethod -Method Post -Uri "$base/api/projects/$($project.id)/tasks" -ContentType 'application/json' -Body $taskBody -WebSession $facultySession
Invoke-RestMethod -Uri "$base/api/tasks" -WebSession $studentSession
$versionBody = @{ contentUri='https://example.org/synthetic/revision-1'; submissionNote='First reproducible version.' } | ConvertTo-Json
$version = Invoke-RestMethod -Method Post -Uri "$base/api/tasks/$($task.id)/submissions" -ContentType 'application/json' -Body $versionBody -WebSession $studentSession
$feedback = @{ feedback='Clear methodology; extend the limitations discussion.'; outcome='RevisionRequested'; score=85.5 } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/api/submissions/$($version.id)/evaluation" -ContentType 'application/json' -Body $feedback -WebSession $facultySession
Invoke-RestMethod -Uri "$base/api/tasks/$($task.id)/submissions" -WebSession $studentSession
```

Expected: creates 201, lists 200. Versions start at 1 and are immutable. Each version permits at most one evaluation. Another submitted revision can receive its own evaluation. Attempts to change a task assignment after any submission return 409. A former member cannot submit to old tasks after rejoining through a new interval. Document links are stored as HTTP(S) URIs; this phase does not upload files.

## 7. Verify CRUD and reports

Permitted hard deletion exists for unused catalog records and project requirements. Account history is deactivated, team history is archived and memberships are ended without deleting their rows. There is no unrestricted DELETE of accounts, projects, applications, submissions or evaluations.

As Administrator, POST /api/catalog/areas with a unique name -> 201 and new ID. PUT that ID with a new name -> 204. GET verifies the change. DELETE the unused ID -> 204. DELETE a referenced research area -> 409 and no broken relationship. Do not delete seed catalog records used by projects.

As Professor, GET /api/reports/projects computes owned project progress; GET /api/reports/evaluations?minimumEvaluations=1 executes GROUP BY/HAVING/AVG/MIN/MAX/SUM. As Administrator, GET /api/reports/summary returns institution statistics. As Student, the same summary route returns personal metrics only.

## 8. Inspect database changes in SSMS

Use actual IDs from the demonstration. Verification is read-only:

```sql
USE ZewailNexus;
SELECT TOP (10) ProjectID, Title, SupervisorUserID, PositionCapacity
FROM dbo.ResearchProject ORDER BY ProjectID DESC;
SELECT TOP (10) ApplicationID, ApplicationStatus, ReviewedAt, ProjectID, StudentUserID
FROM dbo.ResearchApplication ORDER BY ApplicationID DESC;
SELECT TOP (10) MembershipID, StudentUserID, TeamID, JoinedAt, LeftAt
FROM dbo.TeamMembership ORDER BY MembershipID DESC;
SELECT TOP (10) SubmissionID, TaskID, RevisionNumber, SubmittedAt
FROM dbo.TaskSubmission ORDER BY SubmissionID DESC;
SELECT TOP (10) EvaluationID, SubmissionID, Outcome, Score
FROM dbo.ProjectEvaluation ORDER BY EvaluationID DESC;
```

Then execute Database/05_Database_Validation.sql. No detected violation should be returned. Counts grow after API operations. Never display PasswordHash in screenshots.

## 9. Negative and injection tests

| Test | Request | Expected |
|---|---|---|
| No identity | GET /api/projects without cookie | 401 |
| Wrong role | Student GET /api/admin/users | 403 |
| Invalid input | GET /api/projects?page=0 | 400 validation problem |
| Invalid CGPA | Student PUT /api/me with cgpa=4.5 | 400 |
| Invalid score | Professor evaluation with score=100.5 | 400 |
| Duplicate candidacy | Apply twice to same project | 409 |
| Referenced deletion | DELETE used catalog item | 409 |
| Safe SQL-injection string | GET /api/projects?search=%27%3B%20DROP%20TABLE%20dbo.ResearchProject%3B-- | Text treated as parameter, no executed DDL |
| Unavailable SQL Server | Temporarily point a test process at an unused port | 503 generic problem details |

Do not change a live connection string to test an outage; use a separate local test process. Execute no destructive injection statements manually in SSMS. The supplied safe HTTP test only passes the string as data and checks all 17 tables still exist.

## 10. Reproduce the automated evidence

From Backend:

```powershell
dotnet run --project ZewailNexus.Tests -c Release
```

From the project root with the API running and private administrator credentials set:

```powershell
$env:NEXUS_BASE_URL = 'http://localhost:5080'
$env:NEXUS_ADMIN_EMAIL = $adminEmail
$env:NEXUS_ADMIN_PASSWORD = $adminPassword
python .\Testing\run_api_tests.py
```

Expected in the delivered revision: 20 C# PASS and 95 HTTP PASS. All 51 API operation routes were observed in the captured transcript. Run Testing/Database_Constraint_Tests.sql separately in SSMS for 11 expected rejection/rollback checks. The supplied integration test dates are valid for the December 2026 project; advance fixture deadlines when reproducing later.

Sessions expire in one hour and all sessions invalidate on API restart. A role/status/password change is rechecked against SQL Server on subsequent requests. Cookie authentication uses the current single-instance process; it does not provide multi-server logout revocation. Authentication rate limit is 30 requests/IP/minute.

For integrated browser verification see Testing_Report.md and browser_lifecycle.py. The published client uses same-origin cookies. Vite development forwards requests to the local backend. Browser writes send X-Nexus-Request: portal. The browser lifecycle runs against a disposable restored database.
