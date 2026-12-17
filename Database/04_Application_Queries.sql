-- Exact parameterized statements used by ADO.NET repositories.
-- Select ONE query and supply the parameters documented by its repository/DTO.
-- Parameters are bound with SqlParameter, never concatenated from requests.
USE ZewailNexus;
GO

-- Q001 UserByEmail | All | POST /api/auth/login
SELECT UserID,UniversityEmail,DisplayName,PasswordHash,Role,AccountStatus,CreatedAt FROM dbo.UserAccount WHERE UniversityEmail=@Email;
GO

-- Q002 UserById | All | Authenticated requests
SELECT UserID,UniversityEmail,DisplayName,PasswordHash,Role,AccountStatus,CreatedAt FROM dbo.UserAccount WHERE UserID=@UserID;
GO

-- Q003 CreateAccount | Student / Professor / Administrator | POST /api/auth/register; POST /api/admin/administrators
INSERT dbo.UserAccount(UniversityEmail,DisplayName,PasswordHash,Role,AccountStatus) OUTPUT INSERTED.UserID VALUES(@Email,@DisplayName,@PasswordHash,@Role,@Status);
GO

-- Q004 CreateStudentProfile | Student / Administrator | POST /api/auth/register; PUT /api/admin/users/{id}
INSERT dbo.StudentProfile(UserID,StudentNumber,DegreeProgram,StudyLevel,CGPA,Biography,DepartmentID) VALUES(@UserID,@Number,@DegreeProgram,@StudyLevel,@CGPA,@Biography,@DepartmentID);
GO

-- Q005 CreateProfessorProfile | Professor / Administrator | POST /api/auth/register; PUT /api/admin/users/{id}
INSERT dbo.ProfessorProfile(UserID,StaffNumber,AcademicRank,OfficeLocation,ResearchBiography,DepartmentID) VALUES(@UserID,@Number,@AcademicRank,@OfficeLocation,@ResearchBiography,@DepartmentID);
GO

-- Q006 PasswordCompareExchange | All | POST /api/auth/password
UPDATE dbo.UserAccount SET PasswordHash=@NewHash WHERE UserID=@UserID AND PasswordHash=@OldHash;
GO

-- Q007 AccountIdentity | All | PUT /api/me; PUT /api/admin/users/{id}
UPDATE dbo.UserAccount SET DisplayName=@DisplayName,UniversityEmail=@Email WHERE UserID=@UserID;
GO

-- Q008 StudentProfile | Student | GET /api/me
SELECT s.*,d.DepartmentName FROM dbo.StudentProfile s INNER JOIN dbo.Department d ON d.DepartmentID=s.DepartmentID WHERE s.UserID=@UserID;
GO

-- Q009 ProfessorProfile | Professor | GET /api/me
SELECT p.*,d.DepartmentName FROM dbo.ProfessorProfile p INNER JOIN dbo.Department d ON d.DepartmentID=p.DepartmentID WHERE p.UserID=@UserID;
GO

-- Q010 Skills | Student | GET /api/me
SELECT Skill FROM dbo.StudentSkill WHERE UserID=@UserID ORDER BY Skill;
GO

-- Q011 Interests | Student | GET /api/me
SELECT ResearchInterest FROM dbo.StudentResearchInterest WHERE UserID=@UserID ORDER BY ResearchInterest;
GO

-- Q012 UpdateStudentProfile | Student | PUT /api/me
UPDATE dbo.StudentProfile SET DegreeProgram=@DegreeProgram,StudyLevel=@StudyLevel,CGPA=@CGPA,Biography=@Biography,DepartmentID=@DepartmentID WHERE UserID=@UserID;
GO

-- Q013 UpdateProfessorProfile | Professor | PUT /api/me
UPDATE dbo.ProfessorProfile SET OfficeLocation=@OfficeLocation,ResearchBiography=@ResearchBiography WHERE UserID=@UserID;
GO

-- Q014 DeleteSkills | Student | PUT /api/me
DELETE dbo.StudentSkill WHERE UserID=@UserID;
GO

-- Q015 InsertSkill | Student | PUT /api/me
INSERT dbo.StudentSkill(UserID,Skill) VALUES(@UserID,@Value);
GO

-- Q016 DeleteInterests | Student | PUT /api/me
DELETE dbo.StudentResearchInterest WHERE UserID=@UserID;
GO

-- Q017 InsertInterest | Student | PUT /api/me
INSERT dbo.StudentResearchInterest(UserID,ResearchInterest) VALUES(@UserID,@Value);
GO

-- Q018 Users | Administrator | GET /api/admin/users
SELECT UserID,UniversityEmail,DisplayName,Role,AccountStatus,CreatedAt FROM dbo.UserAccount WHERE (DisplayName LIKE @Search OR UniversityEmail LIKE @Search) AND (@Role IS NULL OR Role=@Role) AND (@Status IS NULL OR AccountStatus=@Status) ORDER BY DisplayName OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;
GO

-- Q019 LockAccount | Administrator | PUT /api/admin/users/{id}
SELECT * FROM dbo.UserAccount WITH(UPDLOCK,HOLDLOCK) WHERE UserID=@UserID;
GO

-- Q020 AcademicProfileCount | Administrator | PUT /api/admin/users/{id}
SELECT (SELECT COUNT(*) FROM dbo.StudentProfile WHERE UserID=@UserID)+(SELECT COUNT(*) FROM dbo.ProfessorProfile WHERE UserID=@UserID);
GO

-- Q021 UpdateAccountAccess | Administrator | PUT /api/admin/users/{id}
UPDATE dbo.UserAccount SET Role=@Role,AccountStatus=@Status WHERE UserID=@UserID;
GO

-- Q022 CountAdministrators | Administrator bootstrap | CLI --bootstrap-admin
SELECT COUNT(*) FROM dbo.UserAccount WITH(UPDLOCK,HOLDLOCK) WHERE Role='Administrator';
GO

-- Q023 Departments | All | GET /api/catalog/departments
SELECT * FROM dbo.Department WHERE DepartmentName LIKE @Search ORDER BY DepartmentName;
GO

-- Q024 Areas | All | GET /api/catalog/areas
SELECT * FROM dbo.ResearchArea WHERE AreaName LIKE @Search ORDER BY AreaName;
GO

-- Q025 CreateDepartment | Administrator | POST /api/catalog/departments
INSERT dbo.Department(DepartmentCode,DepartmentName,Description) OUTPUT INSERTED.DepartmentID VALUES(@Code,@Name,@Description);
GO

-- Q026 UpdateDepartment | Administrator | PUT /api/catalog/departments/{id}
UPDATE dbo.Department SET DepartmentCode=@Code,DepartmentName=@Name,Description=@Description WHERE DepartmentID=@ID;
GO

-- Q027 DeleteDepartment | Administrator | DELETE /api/catalog/departments/{id}
DELETE dbo.Department WHERE DepartmentID=@ID;
GO

-- Q028 CreateArea | Administrator | POST /api/catalog/areas
INSERT dbo.ResearchArea(AreaName,Description) OUTPUT INSERTED.AreaID VALUES(@Name,@Description);
GO

-- Q029 UpdateArea | Administrator | PUT /api/catalog/areas/{id}
UPDATE dbo.ResearchArea SET AreaName=@Name,Description=@Description WHERE AreaID=@ID;
GO

-- Q030 DeleteArea | Administrator | DELETE /api/catalog/areas/{id}
DELETE dbo.ResearchArea WHERE AreaID=@ID;
GO

-- Q031 Projects | All | GET /api/projects; GET /api/projects/{id}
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
GO

-- Q032 ProjectAreas | All | GET /api/projects/{id}
SELECT a.AreaID,a.AreaName,pa.ProjectAreaID FROM dbo.ProjectArea pa JOIN dbo.ResearchArea a ON a.AreaID=pa.AreaID WHERE pa.ProjectID=@ProjectID ORDER BY a.AreaName;
GO

-- Q033 Requirements | All | GET /api/projects/{id}
SELECT * FROM dbo.ProjectRequirement WHERE ProjectID=@ProjectID ORDER BY IsMandatory DESC,RequirementID;
GO

-- Q034 LockProject | Student / Professor / Administrator | Project mutation transactions
SELECT * FROM dbo.ResearchProject WITH(UPDLOCK,HOLDLOCK) WHERE ProjectID=@ProjectID;
GO

-- Q035 CreateProject | Professor | POST /api/projects
INSERT dbo.ResearchProject(Title,Description,ProjectStatus,Visibility,PositionCapacity,ApplicationDeadline,StartDate,EndDate,DepartmentID,SupervisorUserID) OUTPUT INSERTED.ProjectID VALUES(@Title,@Description,'Draft','Hidden',@Capacity,@Deadline,@StartDate,@EndDate,@DepartmentID,@ActorID);
GO

-- Q036 UpdateProject | Professor | PUT /api/projects/{id}
UPDATE dbo.ResearchProject SET Title=@Title,Description=@Description,PositionCapacity=@Capacity,ApplicationDeadline=@Deadline,StartDate=@StartDate,EndDate=@EndDate,DepartmentID=@DepartmentID WHERE ProjectID=@ProjectID;
GO

-- Q037 DeleteProjectAreas | Professor | PUT /api/projects/{id}
DELETE dbo.ProjectArea WHERE ProjectID=@ProjectID;
GO

-- Q038 InsertProjectArea | Professor | POST /api/projects; PUT /api/projects/{id}
INSERT dbo.ProjectArea(ProjectID,AreaID) VALUES(@ProjectID,@AreaID);
GO

-- Q039 CreateRequirement | Professor | POST /api/projects/{id}/requirements
INSERT dbo.ProjectRequirement(RequirementType,CriterionText,IsMandatory,ProjectID) OUTPUT INSERTED.RequirementID VALUES(@Type,@Text,@Mandatory,@ProjectID);
GO

-- Q040 UpdateRequirement | Professor | PUT /api/projects/{id}/requirements/{requirementId}
UPDATE dbo.ProjectRequirement SET RequirementType=@Type,CriterionText=@Text,IsMandatory=@Mandatory WHERE RequirementID=@ID AND ProjectID=@ProjectID;
GO

-- Q041 DeleteRequirement | Professor | DELETE /api/projects/{id}/requirements/{requirementId}
DELETE dbo.ProjectRequirement WHERE RequirementID=@ID AND ProjectID=@ProjectID;
GO

-- Q042 ProjectOccupancy | Professor | Admission and project update transactions
SELECT COUNT(*) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=@ProjectID AND m.LeftAt IS NULL;
GO

-- Q043 UpdateProjectLifecycle | Professor | POST /api/projects/{id}/status
UPDATE dbo.ResearchProject SET ProjectStatus=@Status,Visibility=@Visibility WHERE ProjectID=@ProjectID;
GO

-- Q044 CloseProjectMemberships | Professor | POST /api/projects/{id}/status
UPDATE m SET LeftAt=@Now FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=@ProjectID AND m.LeftAt IS NULL;
GO

-- Q045 CancelProjectTasks | Professor | POST /api/projects/{id}/status
UPDATE task SET TaskStatus='Cancelled',CompletedAt=NULL FROM dbo.Task task JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID WHERE t.ProjectID=@ProjectID AND task.TaskStatus<>'Completed';
GO

-- Q046 ArchiveProjectTeams | Professor | POST /api/projects/{id}/status
UPDATE dbo.ResearchTeam SET TeamStatus='Archived' WHERE ProjectID=@ProjectID;
GO

-- Q047 SetVisibility | Administrator | PUT /api/admin/projects/{id}/visibility
UPDATE dbo.ResearchProject SET Visibility=@Visibility,ProjectStatus=CASE WHEN @Visibility='Hidden' AND ProjectStatus='Open' THEN 'Closed' ELSE ProjectStatus END WHERE ProjectID=@ProjectID;
GO

-- Q048 Applications | All | GET /api/applications
SELECT a.*,p.Title,u.DisplayName AS StudentName,s.CGPA,s.DegreeProgram FROM dbo.ResearchApplication a JOIN dbo.ResearchProject p ON p.ProjectID=a.ProjectID JOIN dbo.UserAccount u ON u.UserID=a.StudentUserID JOIN dbo.StudentProfile s ON s.UserID=u.UserID WHERE (@Role='Administrator' OR (@Role='Professor' AND p.SupervisorUserID=@ActorID) OR (@Role='Student' AND a.StudentUserID=@ActorID)) AND (@ProjectID IS NULL OR a.ProjectID=@ProjectID) AND (@Status IS NULL OR a.ApplicationStatus=@Status) ORDER BY a.ApplicationID OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;
GO

-- Q049 CreateApplication | Student | POST /api/projects/{id}/applications
INSERT dbo.ResearchApplication(AppliedAt,Motivation,SupportingDocumentURI,ApplicationStatus,StudentUserID,ProjectID) OUTPUT INSERTED.ApplicationID VALUES(@Now,@Motivation,@URI,'Pending',@ActorID,@ProjectID);
GO

-- Q050 ApplicationById | Professor / Student | Application mutation transactions
SELECT * FROM dbo.ResearchApplication WHERE ApplicationID=@ID;
GO

-- Q051 LockApplication | Professor / Student | POST /api/applications/{id}/decision; POST /api/applications/{id}/withdraw
SELECT * FROM dbo.ResearchApplication WITH(UPDLOCK,HOLDLOCK) WHERE ApplicationID=@ID;
GO

-- Q052 WithdrawApplication | Student | POST /api/applications/{id}/withdraw
UPDATE dbo.ResearchApplication SET ApplicationStatus='Withdrawn' WHERE ApplicationID=@ID AND StudentUserID=@ActorID AND ApplicationStatus='Pending';
GO

-- Q053 DecideApplication | Professor | POST /api/applications/{id}/decision
UPDATE dbo.ResearchApplication SET ApplicationStatus=@Status,ReviewedAt=@Now,ReviewerUserID=@ActorID,DecisionNote=@Note WHERE ApplicationID=@ID AND ApplicationStatus='Pending';
GO

-- Q054 AcceptedApplication | Professor | POST /api/teams/{id}/memberships
SELECT * FROM dbo.ResearchApplication WHERE StudentUserID=@StudentID AND ProjectID=@ProjectID AND ApplicationStatus='Accepted';
GO

-- Q055 Teams | All | GET /api/projects/{id}/workspace
SELECT * FROM dbo.ResearchTeam WHERE ProjectID=@ProjectID ORDER BY TeamID;
GO

-- Q056 TeamById | Professor | Team and membership transactions
SELECT * FROM dbo.ResearchTeam WHERE TeamID=@ID;
GO

-- Q057 CreateTeam | Professor | POST /api/projects/{id}/teams
INSERT dbo.ResearchTeam(TeamName,CreatedAt,TeamStatus,ProjectID) OUTPUT INSERTED.TeamID VALUES(@Name,@Now,'Active',@ProjectID);
GO

-- Q058 Memberships | All | GET /api/projects/{id}/workspace
SELECT m.*,u.DisplayName,t.TeamName FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID JOIN dbo.UserAccount u ON u.UserID=m.StudentUserID WHERE t.ProjectID=@ProjectID ORDER BY m.JoinedAt;
GO

-- Q059 CurrentStudentMembership | Professor | Admission and rejoining transactions
SELECT m.* FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=@ProjectID AND m.StudentUserID=@StudentID AND (m.LeftAt IS NULL OR m.LeftAt>@Now);
GO

-- Q060 CreateMembership | Professor | POST /api/applications/{id}/decision; POST /api/teams/{id}/memberships
INSERT dbo.TeamMembership(JoinedAt,MembershipRole,StudentUserID,TeamID) OUTPUT INSERTED.MembershipID VALUES(@Now,@MembershipRole,@StudentID,@TeamID);
GO

-- Q061 MembershipById | Professor | DELETE /api/memberships/{id}; POST /api/projects/{id}/tasks
SELECT m.*,t.ProjectID,t.TeamStatus FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE m.MembershipID=@ID;
GO

-- Q062 EndMembership | Professor | DELETE /api/memberships/{id}
UPDATE dbo.TeamMembership SET LeftAt=@Now WHERE MembershipID=@ID AND LeftAt IS NULL;
GO

-- Q063 CloseTeamMemberships | Professor | POST /api/teams/{id}/archive
UPDATE dbo.TeamMembership SET LeftAt=@Now WHERE TeamID=@ID AND LeftAt IS NULL;
GO

-- Q064 ArchiveTeam | Professor | POST /api/teams/{id}/archive
UPDATE dbo.ResearchTeam SET TeamStatus='Archived' WHERE TeamID=@ID;
GO

-- Q065 CancelTeamTasks | Professor | POST /api/teams/{id}/archive
UPDATE dbo.Task SET TaskStatus='Cancelled',CompletedAt=NULL WHERE TeamID=@ID AND TaskStatus<>'Completed';
GO

-- Q066 LatestProjectSubmission | Professor | Membership and project closure transactions
SELECT MAX(s.SubmittedAt) FROM dbo.TaskSubmission s JOIN dbo.Task task ON task.TaskID=s.TaskID JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID WHERE t.ProjectID=@ProjectID;
GO

-- Q067 LatestProjectJoin | Professor | Membership and project closure transactions
SELECT MAX(m.JoinedAt) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=@ProjectID AND m.LeftAt IS NULL;
GO

-- Q068 Milestones | All | GET /api/projects/{id}/workspace
SELECT * FROM dbo.Milestone WHERE ProjectID=@ProjectID ORDER BY DueAt;
GO

-- Q069 CreateMilestone | Professor | POST /api/projects/{id}/milestones
INSERT dbo.Milestone(Title,Description,DueAt,ProjectID) OUTPUT INSERTED.MilestoneID VALUES(@Title,@Description,@DueAt,@ProjectID);
GO

-- Q070 MilestoneById | Professor | PUT /api/milestones/{id}; POST /api/milestones/{id}/complete
SELECT * FROM dbo.Milestone WHERE MilestoneID=@ID;
GO

-- Q071 UpdateMilestone | Professor | PUT /api/milestones/{id}
UPDATE dbo.Milestone SET Title=@Title,Description=@Description,DueAt=@DueAt WHERE MilestoneID=@ID;
GO

-- Q072 CompleteMilestone | Professor | POST /api/milestones/{id}/complete
UPDATE dbo.Milestone SET CompletedAt=@Now WHERE MilestoneID=@ID;
GO

-- Q073 Tasks | All | GET /api/tasks; GET /api/tasks/{id}
SELECT task.*,p.ProjectID,p.Title AS ProjectTitle,u.DisplayName AS AssigneeName,m.StudentUserID,m.LeftAt,ms.Title AS MilestoneTitle FROM dbo.Task task JOIN dbo.TeamMembership m ON m.MembershipID=task.MembershipID JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID JOIN dbo.ResearchProject p ON p.ProjectID=t.ProjectID JOIN dbo.UserAccount u ON u.UserID=m.StudentUserID LEFT JOIN dbo.Milestone ms ON ms.MilestoneID=task.MilestoneID WHERE (@ID IS NULL OR task.TaskID=@ID) AND (@Role='Administrator' OR (@Role='Professor' AND p.SupervisorUserID=@ActorID) OR (@Role='Student' AND m.StudentUserID=@ActorID)) AND (@ProjectID IS NULL OR p.ProjectID=@ProjectID) ORDER BY task.DueAt OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;
GO

-- Q074 TaskById | Professor / Student | Task mutation transactions
SELECT task.*,t.ProjectID,t.TeamStatus,m.StudentUserID,m.LeftAt,m.JoinedAt FROM dbo.Task task JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID JOIN dbo.TeamMembership m ON m.MembershipID=task.MembershipID WHERE task.TaskID=@ID;
GO

-- Q075 CreateTask | Professor | POST /api/projects/{id}/tasks
INSERT dbo.Task(Title,Description,TaskStatus,Priority,AssignedAt,DueAt,TeamID,MembershipID,MilestoneID) OUTPUT INSERTED.TaskID VALUES(@Title,@Description,'Assigned',@Priority,@Now,@DueAt,@TeamID,@MembershipID,@MilestoneID);
GO

-- Q076 UpdateTask | Professor | PUT /api/tasks/{id}
UPDATE dbo.Task SET Title=@Title,Description=@Description,Priority=@Priority,DueAt=@DueAt,TeamID=@TeamID,MembershipID=@MembershipID,MilestoneID=@MilestoneID,AssignedAt=@AssignedAt WHERE TaskID=@ID;
GO

-- Q077 TaskStatus | Professor | POST /api/tasks/{id}/status
UPDATE dbo.Task SET TaskStatus=@Status,CompletedAt=CASE WHEN @Status='Completed' THEN @Now ELSE NULL END WHERE TaskID=@ID;
GO

-- Q078 Submissions | All | GET /api/tasks/{id}/submissions
SELECT s.*,e.EvaluationID,e.EvaluatedAt,e.Feedback,e.Outcome,e.Score,e.ProfessorUserID FROM dbo.TaskSubmission s LEFT JOIN dbo.ProjectEvaluation e ON e.SubmissionID=s.SubmissionID WHERE s.TaskID=@ID ORDER BY s.RevisionNumber DESC;
GO

-- Q079 NextRevision | Student | POST /api/tasks/{id}/submissions
SELECT ISNULL(MAX(RevisionNumber),0)+1 FROM dbo.TaskSubmission WHERE TaskID=@ID;
GO

-- Q080 CreateSubmission | Student | POST /api/tasks/{id}/submissions
INSERT dbo.TaskSubmission(RevisionNumber,SubmittedAt,ContentURI,SubmissionNote,TaskID) OUTPUT INSERTED.SubmissionID VALUES(@Revision,@Now,@URI,@Note,@ID);
GO

-- Q081 SubmissionById | Professor | POST /api/submissions/{id}/evaluation
SELECT s.*,t.ProjectID FROM dbo.TaskSubmission s JOIN dbo.Task task ON task.TaskID=s.TaskID JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID WHERE s.SubmissionID=@ID;
GO

-- Q082 CreateEvaluation | Professor | POST /api/submissions/{id}/evaluation
INSERT dbo.ProjectEvaluation(EvaluatedAt,Feedback,Outcome,Score,ProfessorUserID,SubmissionID) OUTPUT INSERTED.EvaluationID VALUES(@Now,@Feedback,@Outcome,@Score,@ActorID,@ID);
GO

-- Q083 ProgressReport | Professor / Administrator | GET /api/reports/projects; GET /api/reports/summary (Professor)
SELECT p.ProjectID,p.Title,p.ProjectStatus,p.PositionCapacity,
(SELECT COUNT(*) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=p.ProjectID AND m.LeftAt IS NULL) AS ActiveParticipants,
(SELECT COUNT(*) FROM dbo.ResearchApplication a WHERE a.ProjectID=p.ProjectID) AS Applications,
COUNT(task.TaskID) AS TaskCount,SUM(CASE WHEN task.TaskStatus='Completed' THEN 1 ELSE 0 END) AS CompletedTasks
FROM dbo.ResearchProject p LEFT JOIN dbo.ResearchTeam t ON t.ProjectID=p.ProjectID LEFT JOIN dbo.Task task ON task.TeamID=t.TeamID
WHERE @Role='Administrator' OR p.SupervisorUserID=@ActorID
GROUP BY p.ProjectID,p.Title,p.ProjectStatus,p.PositionCapacity ORDER BY p.ProjectID;
GO

-- Q084 EvaluationReport | Professor / Administrator | GET /api/reports/evaluations
SELECT p.ProjectID,p.Title,COUNT(*) AS EvaluationCount,AVG(e.Score) AS AverageScore,MIN(e.Score) AS MinimumScore,MAX(e.Score) AS MaximumScore FROM dbo.ProjectEvaluation e JOIN dbo.TaskSubmission s ON s.SubmissionID=e.SubmissionID JOIN dbo.Task task ON task.TaskID=s.TaskID JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID JOIN dbo.ResearchProject p ON p.ProjectID=t.ProjectID WHERE @Role='Administrator' OR p.SupervisorUserID=@ActorID GROUP BY p.ProjectID,p.Title HAVING COUNT(*)>=@MinimumEvaluations ORDER BY p.ProjectID;
GO

-- Q085 InstitutionSummary | Administrator | GET /api/reports/summary
SELECT (SELECT COUNT(*) FROM dbo.ResearchProject) AS Projects,(SELECT COUNT(*) FROM dbo.UserAccount WHERE Role='Student') AS Students,(SELECT COUNT(*) FROM dbo.UserAccount WHERE Role='Professor') AS Professors,(SELECT COUNT(*) FROM dbo.ResearchApplication) AS Applications,(SELECT COUNT(DISTINCT StudentUserID) FROM dbo.TeamMembership WHERE LeftAt IS NULL) AS CurrentStudentParticipants;
GO

-- Q086 StudentSummary | Student | GET /api/reports/summary
SELECT (SELECT COUNT(*) FROM dbo.ResearchApplication WHERE StudentUserID=@ActorID) AS Applications,(SELECT COUNT(DISTINCT t.ProjectID) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE m.StudentUserID=@ActorID AND m.LeftAt IS NULL) AS ActiveProjects,(SELECT COUNT(*) FROM dbo.Task task JOIN dbo.TeamMembership m ON m.MembershipID=task.MembershipID WHERE m.StudentUserID=@ActorID AND task.TaskStatus='Completed') AS CompletedTasks;
GO

-- Q087 DatabaseHealth | All | GET /api/health/database
SELECT DB_NAME() AS DatabaseName,CAST(SERVERPROPERTY('ProductVersion') AS NVARCHAR(40)) AS EngineVersion,(SELECT COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('dbo')) AS TableCount;
GO

-- Q088 ActiveAdministrators | Administrator | PUT /api/admin/users/{id}
SELECT COUNT(*) FROM dbo.UserAccount WITH(UPDLOCK,HOLDLOCK) WHERE Role='Administrator' AND AccountStatus='Active';
GO

