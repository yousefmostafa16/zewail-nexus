USE ZewailNexus;
GO
SET XACT_ABORT ON;
IF OBJECT_ID(N'dbo.UserAccount',N'U') IS NOT NULL THROW 50000,'Tables already exist. Use the installed database; this script never deletes it.',1;
GO
BEGIN TRANSACTION;
CREATE TABLE dbo.[UserAccount] (
    [UserID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [UniversityEmail] NVARCHAR(254) COLLATE Latin1_General_100_CI_AS NOT NULL UNIQUE,
    [DisplayName] NVARCHAR(180) NOT NULL,
    [PasswordHash] NVARCHAR(512) NOT NULL,
    [Role] NVARCHAR(16) NOT NULL,
    [AccountStatus] NVARCHAR(16) NOT NULL,
    [CreatedAt] DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT CK_UserAccount_1 CHECK (Role IN ('Student','Professor','Administrator')),
    CONSTRAINT CK_UserAccount_2 CHECK (AccountStatus IN ('Active','Inactive','Restricted')),
    CONSTRAINT CK_UserAccount_3 CHECK (DATALENGTH(UniversityEmail)=DATALENGTH(LTRIM(RTRIM(UniversityEmail))) AND UniversityEmail LIKE N'%_@_%._%')
);

CREATE TABLE dbo.[Department] (
    [DepartmentID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [DepartmentCode] NVARCHAR(32) NOT NULL UNIQUE,
    [DepartmentName] NVARCHAR(160) NOT NULL UNIQUE,
    [Description] NVARCHAR(MAX) NULL
);

CREATE TABLE dbo.[ResearchArea] (
    [AreaID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [AreaName] NVARCHAR(160) NOT NULL UNIQUE,
    [Description] NVARCHAR(MAX) NULL
);

CREATE TABLE dbo.[StudentProfile] (
    [UserID] INT NOT NULL PRIMARY KEY REFERENCES dbo.UserAccount(UserID),
    [StudentNumber] NVARCHAR(40) NOT NULL UNIQUE,
    [DegreeProgram] NVARCHAR(160) NOT NULL,
    [StudyLevel] INT NOT NULL,
    [CGPA] DECIMAL(5,4) NULL,
    [Biography] NVARCHAR(MAX) NULL,
    [DepartmentID] INT NOT NULL REFERENCES dbo.Department(DepartmentID),
    CONSTRAINT CK_StudentProfile_1 CHECK (StudyLevel>0),
    CONSTRAINT CK_StudentProfile_2 CHECK (CGPA BETWEEN 0 AND 4)
);

CREATE TABLE dbo.[ProfessorProfile] (
    [UserID] INT NOT NULL PRIMARY KEY REFERENCES dbo.UserAccount(UserID),
    [StaffNumber] NVARCHAR(40) NOT NULL UNIQUE,
    [AcademicRank] NVARCHAR(100) NOT NULL,
    [OfficeLocation] NVARCHAR(160) NULL,
    [ResearchBiography] NVARCHAR(MAX) NULL,
    [DepartmentID] INT NOT NULL REFERENCES dbo.Department(DepartmentID)
);

CREATE TABLE dbo.[StudentSkill] (
    [UserID] INT NOT NULL REFERENCES dbo.StudentProfile(UserID),
    [Skill] NVARCHAR(200) NOT NULL,
    PRIMARY KEY(UserID,Skill)
);

CREATE TABLE dbo.[StudentResearchInterest] (
    [UserID] INT NOT NULL REFERENCES dbo.StudentProfile(UserID),
    [ResearchInterest] NVARCHAR(200) NOT NULL,
    PRIMARY KEY(UserID,ResearchInterest)
);

CREATE TABLE dbo.[ResearchProject] (
    [ProjectID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [Title] NVARCHAR(240) NOT NULL,
    [Description] NVARCHAR(MAX) NOT NULL,
    [ProjectStatus] NVARCHAR(16) NOT NULL,
    [Visibility] NVARCHAR(16) NOT NULL,
    [PositionCapacity] INT NOT NULL,
    [ApplicationDeadline] DATETIME2(3) NULL,
    [StartDate] DATE NULL,
    [EndDate] DATE NULL,
    [DepartmentID] INT NOT NULL REFERENCES dbo.Department(DepartmentID),
    [SupervisorUserID] INT NOT NULL REFERENCES dbo.ProfessorProfile(UserID),
    UNIQUE(ProjectID,SupervisorUserID),
    CONSTRAINT CK_ResearchProject_1 CHECK (ProjectStatus IN ('Draft','Open','Closed','InProgress','Completed','Cancelled')),
    CONSTRAINT CK_ResearchProject_2 CHECK (Visibility IN ('Visible','Hidden')),
    CONSTRAINT CK_ResearchProject_3 CHECK (PositionCapacity>0),
    CONSTRAINT CK_ResearchProject_4 CHECK (ProjectStatus<>'Open' OR (Visibility='Visible' AND ApplicationDeadline IS NOT NULL AND StartDate IS NOT NULL)),
    CONSTRAINT CK_ResearchProject_5 CHECK (EndDate IS NULL OR (StartDate IS NOT NULL AND EndDate>=StartDate))
);

CREATE TABLE dbo.[ProjectArea] (
    [ProjectAreaID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [ProjectID] INT NOT NULL REFERENCES dbo.ResearchProject(ProjectID),
    [AreaID] INT NOT NULL REFERENCES dbo.ResearchArea(AreaID),
    UNIQUE(ProjectID,AreaID)
);

CREATE TABLE dbo.[ProjectRequirement] (
    [RequirementID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [RequirementType] NVARCHAR(16) NOT NULL,
    [CriterionText] NVARCHAR(MAX) NOT NULL,
    [IsMandatory] BIT NOT NULL,
    [ProjectID] INT NOT NULL REFERENCES dbo.ResearchProject(ProjectID),
    CONSTRAINT CK_ProjectRequirement_1 CHECK (RequirementType IN ('Skill','Academic','Other'))
);

CREATE TABLE dbo.[ResearchApplication] (
    [ApplicationID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [AppliedAt] DATETIME2(3) NOT NULL,
    [Motivation] NVARCHAR(MAX) NOT NULL,
    [SupportingDocumentURI] NVARCHAR(2048) NULL,
    [ApplicationStatus] NVARCHAR(16) NOT NULL,
    [ReviewedAt] DATETIME2(3) NULL,
    [DecisionNote] NVARCHAR(MAX) NULL,
    [StudentUserID] INT NOT NULL REFERENCES dbo.StudentProfile(UserID),
    [ProjectID] INT NOT NULL REFERENCES dbo.ResearchProject(ProjectID),
    [ReviewerUserID] INT NULL REFERENCES dbo.ProfessorProfile(UserID),
    UNIQUE(StudentUserID,ProjectID),
    FOREIGN KEY(ProjectID,ReviewerUserID) REFERENCES dbo.ResearchProject(ProjectID,SupervisorUserID),
    CONSTRAINT CK_ResearchApplication_1 CHECK (ApplicationStatus IN ('Pending','Accepted','Rejected','Withdrawn')),
    CONSTRAINT CK_ResearchApplication_2 CHECK ((ApplicationStatus IN ('Pending','Withdrawn') AND ReviewerUserID IS NULL AND ReviewedAt IS NULL) OR (ApplicationStatus IN ('Accepted','Rejected') AND ReviewerUserID IS NOT NULL AND ReviewedAt IS NOT NULL AND ReviewedAt>=AppliedAt))
);

CREATE TABLE dbo.[ResearchTeam] (
    [TeamID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [TeamName] NVARCHAR(160) NOT NULL,
    [CreatedAt] DATETIME2(3) NOT NULL,
    [TeamStatus] NVARCHAR(16) NOT NULL,
    [ProjectID] INT NOT NULL REFERENCES dbo.ResearchProject(ProjectID),
    UNIQUE(ProjectID,TeamName),
    CONSTRAINT CK_ResearchTeam_1 CHECK (TeamStatus IN ('Active','Archived'))
);

CREATE TABLE dbo.[TeamMembership] (
    [MembershipID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [JoinedAt] DATETIME2(3) NOT NULL,
    [LeftAt] DATETIME2(3) NULL,
    [MembershipRole] NVARCHAR(16) NOT NULL,
    [StudentUserID] INT NOT NULL REFERENCES dbo.StudentProfile(UserID),
    [TeamID] INT NOT NULL REFERENCES dbo.ResearchTeam(TeamID),
    UNIQUE(MembershipID,TeamID),
    CONSTRAINT CK_TeamMembership_1 CHECK (MembershipRole IN ('Member','Leader')),
    CONSTRAINT CK_TeamMembership_2 CHECK (LeftAt IS NULL OR LeftAt>JoinedAt)
);

CREATE TABLE dbo.[Milestone] (
    [MilestoneID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [Title] NVARCHAR(240) NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    [DueAt] DATETIME2(3) NOT NULL,
    [CompletedAt] DATETIME2(3) NULL,
    [ProjectID] INT NOT NULL REFERENCES dbo.ResearchProject(ProjectID)
);

CREATE TABLE dbo.[Task] (
    [TaskID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [Title] NVARCHAR(240) NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    [TaskStatus] NVARCHAR(16) NOT NULL,
    [Priority] NVARCHAR(16) NOT NULL,
    [AssignedAt] DATETIME2(3) NOT NULL,
    [DueAt] DATETIME2(3) NOT NULL,
    [CompletedAt] DATETIME2(3) NULL,
    [TeamID] INT NOT NULL REFERENCES dbo.ResearchTeam(TeamID),
    [MembershipID] INT NOT NULL,
    [MilestoneID] INT NULL REFERENCES dbo.Milestone(MilestoneID),
    FOREIGN KEY(MembershipID,TeamID) REFERENCES dbo.TeamMembership(MembershipID,TeamID),
    CONSTRAINT CK_Task_1 CHECK (TaskStatus IN ('Assigned','InProgress','Completed','Cancelled')),
    CONSTRAINT CK_Task_2 CHECK (Priority IN ('Low','Normal','High')),
    CONSTRAINT CK_Task_3 CHECK (DueAt>=AssignedAt),
    CONSTRAINT CK_Task_4 CHECK ((TaskStatus='Completed' AND CompletedAt IS NOT NULL AND CompletedAt>=AssignedAt) OR (TaskStatus<>'Completed' AND CompletedAt IS NULL))
);

CREATE TABLE dbo.[TaskSubmission] (
    [SubmissionID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [RevisionNumber] INT NOT NULL,
    [SubmittedAt] DATETIME2(3) NOT NULL,
    [ContentURI] NVARCHAR(2048) NOT NULL,
    [SubmissionNote] NVARCHAR(MAX) NULL,
    [TaskID] INT NOT NULL REFERENCES dbo.Task(TaskID),
    UNIQUE(TaskID,RevisionNumber),
    CONSTRAINT CK_TaskSubmission_1 CHECK (RevisionNumber>0)
);

CREATE TABLE dbo.[ProjectEvaluation] (
    [EvaluationID] INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    [EvaluatedAt] DATETIME2(3) NOT NULL,
    [Feedback] NVARCHAR(MAX) NOT NULL,
    [Outcome] NVARCHAR(24) NOT NULL,
    [Score] DECIMAL(5,2) NULL,
    [ProfessorUserID] INT NOT NULL REFERENCES dbo.ProfessorProfile(UserID),
    [SubmissionID] INT NOT NULL UNIQUE REFERENCES dbo.TaskSubmission(SubmissionID),
    CONSTRAINT CK_ProjectEvaluation_1 CHECK (Outcome IN ('Approved','RevisionRequested','NotApproved')),
    CONSTRAINT CK_ProjectEvaluation_2 CHECK (Score BETWEEN 0 AND 100)
);

CREATE INDEX IX_ResearchProject_Discovery ON dbo.ResearchProject(Visibility,ProjectStatus,DepartmentID);
CREATE INDEX IX_ResearchApplication_Inbox ON dbo.ResearchApplication(ProjectID,ApplicationStatus);
CREATE INDEX IX_TeamMembership_Current ON dbo.TeamMembership(TeamID,LeftAt,StudentUserID);
CREATE INDEX IX_Task_Assignee ON dbo.Task(MembershipID,TaskStatus,DueAt);
CREATE INDEX IX_Milestone_Project ON dbo.Milestone(ProjectID);
COMMIT;
GO
CREATE TRIGGER dbo.TR_StudentProfile_Role ON dbo.StudentProfile AFTER INSERT,UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS(SELECT 1 FROM inserted i JOIN dbo.UserAccount u ON u.UserID=i.UserID WHERE u.Role<>'Student')
        THROW 50001,'Profile type must match account role.',1;
END;
GO
CREATE TRIGGER dbo.TR_ProfessorProfile_Role ON dbo.ProfessorProfile AFTER INSERT,UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS(SELECT 1 FROM inserted i JOIN dbo.UserAccount u ON u.UserID=i.UserID WHERE u.Role<>'Professor')
        THROW 50001,'Profile type must match account role.',1;
END;
GO
CREATE TRIGGER dbo.TR_UserAccount_Role ON dbo.UserAccount AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS(SELECT 1 FROM inserted i WHERE
        (i.Role<>'Student' AND EXISTS(SELECT 1 FROM dbo.StudentProfile s WHERE s.UserID=i.UserID)) OR
        (i.Role<>'Professor' AND EXISTS(SELECT 1 FROM dbo.ProfessorProfile p WHERE p.UserID=i.UserID)))
        THROW 50002,'Incompatible academic profile prevents role reassignment.',1;
END;
GO
