-- Fresh installation only. Does not drop, reset or overwrite an existing database.

-- 01_Create_Database.sql
USE master;
GO
IF DB_ID(N'ZewailNexus') IS NULL CREATE DATABASE ZewailNexus COLLATE Latin1_General_100_CI_AS;
GO
USE ZewailNexus;
GO

-- 02_Create_Tables.sql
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

-- 03_Insert_Sample_Data.sql
USE ZewailNexus;
GO
SET XACT_ABORT ON;
IF EXISTS(SELECT 1 FROM dbo.UserAccount) THROW 50003,'Seed already present. Reseeding would alter existing work.',1;
BEGIN TRANSACTION;
SET IDENTITY_INSERT dbo.[UserAccount] ON;
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (1, N'student1@example.edu', N'Omar El Masry', N'AQAAAAIAAzRQAAAAEBN86Bpk38WdGAbDrdNKTdBo+SEBerxohYsY+TChNJ5I004i6SI1i6D6y2mhAzWSQQ==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (2, N'student2@example.edu', N'Mariam El Masry', N'AQAAAAIAAzRQAAAAEHQTi8bBXY3GWYTr5fKEKqAHjKYBtY3iE2FikU6hi7lrj7OJCJWITKuPfXwX1YJs6Q==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (3, N'student3@example.edu', N'Ahmed El Masry', N'AQAAAAIAAzRQAAAAEGZDqDlKlOeHYGA7CT4cOGnBbUHNAYJgxPnymp23e3LfzgmdY+5PhpPU+MQGweVWrQ==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (4, N'student4@example.edu', N'Salma El Masry', N'AQAAAAIAAzRQAAAAEHUTZk1zeuid/DLxuQv4rqKN09uOqFm6TiaeIp8y6PDsxoUXyrt6G2kDgpGjOWYcwA==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (5, N'student5@example.edu', N'Youssef Hassan', N'AQAAAAIAAzRQAAAAEEOt/IExy/FYx1UJ05XMobemokCt7bg5Pua75NKM3LU9vP8Re8rbEonz5bYpsoQZTA==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (6, N'student6@example.edu', N'Nour Hassan', N'AQAAAAIAAzRQAAAAEIaG9M+7KQO92QcWdhReu24jQhCxVwyD/VJmLeOzCgK+cDGnxfu6Aq7RoeugOIzjIg==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (7, N'student7@example.edu', N'Mostafa Hassan', N'AQAAAAIAAzRQAAAAENaNx1l85yPthtAfWiY1emUhw5Yv9y8EIkGRNhqcGL5T3Idk9ZhdbjPlDiVqfzqoTQ==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (8, N'student8@example.edu', N'Hana Hassan', N'AQAAAAIAAzRQAAAAEKGV1/6Fd4HxzX6TbJ977ZpYGP6KXeZbOQ0YPxOdE0iYv+Zw1MDLBYs+tn3X0MK6XA==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (9, N'student9@example.edu', N'Karim Ibrahim', N'AQAAAAIAAzRQAAAAEEV740u6TpLoCbyXog3j23YkUzRVOKMlexTAcqHhOHO2/mgNTCIUMe1DKT2rNtH5iA==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (10, N'student10@example.edu', N'Farida Ibrahim', N'AQAAAAIAAzRQAAAAEPRrPmZyG1AAnnhyAzu3lOtX11Pzvdo3LUStIbsQnbAAhnSTifmlpgQlTHzDMcGIwQ==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (11, N'student11@example.edu', N'Mahmoud Ibrahim', N'AQAAAAIAAzRQAAAAEPQndPKr8x65wkZRHYerx2eQKkh+plu7ZHNhm57EpkljU80vTRw2GxqwauxzDmNtCw==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (12, N'student12@example.edu', N'Aya Ibrahim', N'AQAAAAIAAzRQAAAAEAW+SRZdR4WR6nXoz8wDXY2PS5kxOpfSuBWAcQAyl4YosH5p0PJtEvMvYsScN0WxVg==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (13, N'student13@example.edu', N'Khaled Fawzy', N'AQAAAAIAAzRQAAAAEKoRZTM8kC6kNjJFpzky+4qttCe7GNaY2nlbyk9Dgdiwu7bTFL4cVhA2hu5EyeclVA==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (14, N'student14@example.edu', N'Dina Fawzy', N'AQAAAAIAAzRQAAAAENmCdvE1G11ncb0W1O9visGVNbki3+kMdOsyQqXJMegv/3zPITuBZLpVtQhgINg2lQ==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (15, N'student15@example.edu', N'Amr Fawzy', N'AQAAAAIAAzRQAAAAEF3hHkOsfmUdVoACvoEycYOtdj+kAXJ2d/MFbaPTJyDBvz2DQW/mLdhnfY5j8ySWZw==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (16, N'student16@example.edu', N'Laila Fawzy', N'AQAAAAIAAzRQAAAAEAfEXx1JYIk8nRRi17PYLm9Mt3C0xPF6m/H0yS+LRZMhPbG7N9Vv+c6ZFDwlpyz1Hg==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (17, N'student17@example.edu', N'Hassan Abdelrahman', N'AQAAAAIAAzRQAAAAELIoDYl0I4laJE29WCw+bFBaAmYzWEN/ZwKt6KzNMPJOfJLEXbc/lAeXkHeDMBmoeA==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (18, N'student18@example.edu', N'Nada Abdelrahman', N'AQAAAAIAAzRQAAAAEHzx9rFfxUiXTTlXvy4PhHzthXJ9y7mNb9Ogqc4XxfgcVxi4Fvi8Gz13neUzt/lg9Q==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (19, N'student19@example.edu', N'Ali Abdelrahman', N'AQAAAAIAAzRQAAAAEOoeLCsbf61bfnRSmUeDC77U6zE+la3PbDooxlaOQnCXRNG6Zm+3EMSKgx8hwVPn8A==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (20, N'student20@example.edu', N'Malak Abdelrahman', N'AQAAAAIAAzRQAAAAELV4HlIFnJ4CxdUZNn7EagXOLRU0T5cfvXmbnJuy65ho2D//U0KBul25lER3AdDNyQ==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (21, N'student21@example.edu', N'Ibrahim Mostafa', N'AQAAAAIAAzRQAAAAELvrvvcaJ52rSpbHJyXIOrD+Pu+t9hKY4MCeSH4xIvHxHJABkk+0BoY0BEXMSylViw==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (22, N'student22@example.edu', N'Menna Mostafa', N'AQAAAAIAAzRQAAAAEF20EUziBUArt+pnkjvqfYSmppG/QhVfZeow9T9FgboYjN8aF4QzO6MzJAHNJ8+Nag==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (23, N'student23@example.edu', N'Tarek Mostafa', N'AQAAAAIAAzRQAAAAEKRHqjsoIa869aYRRuRubFNe6HQT6LRJf8yk+oYfyNOth2UBcRzYCFcziCCOWdZBLw==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (24, N'student24@example.edu', N'Reem Mostafa', N'AQAAAAIAAzRQAAAAEJ6d6VPmvAfT6darbu1v0vL+qVwpq5yLfKjTldy5IZRwLtsVMEq8PjZgixe/Nr33QA==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (25, N'student25@example.edu', N'Ziad Soliman', N'AQAAAAIAAzRQAAAAEA0kGKDuKMvwXEHXNVfYa5nGqAWPCcQZoe1x0+kwcUu3CGlC1wXE4DBYpHmYdX0lUg==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (26, N'student26@example.edu', N'Habiba Soliman', N'AQAAAAIAAzRQAAAAELwNs++WXAA6iwN5DFMNU+AiAuWEdFgT1RO2nG3WrsH1ISWvbQWgVLIfTXb7tgNoRw==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (27, N'student27@example.edu', N'Adham Soliman', N'AQAAAAIAAzRQAAAAEMSXUcP42miltghqwXYA8x21kiiU7eiinaBIkmc0EQ+D45z41x3LHpyOk92dkDge/g==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (28, N'student28@example.edu', N'Yasmin Soliman', N'AQAAAAIAAzRQAAAAEKrVYIyjfbPWUobSasdRgxQSofzZmMcXk50xYmXSIK477rApFXGTOO+aR7g8+frkkQ==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (29, N'student29@example.edu', N'Sherif Mahmoud', N'AQAAAAIAAzRQAAAAEBAdLGwJHO8xotU11ROZBo0eaaSIirRlkGJr2SKU9LuVYk8NZdEkJMfIIBnU/BXFxQ==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (30, N'student30@example.edu', N'Esraa Mahmoud', N'AQAAAAIAAzRQAAAAEGZzuggLcCMzuKy91crb+xmev4p5m3mSMcdOlySEAZg/dqbp/pFYO8Od4HO0iGW9Kw==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (31, N'student31@example.edu', N'Seif Mahmoud', N'AQAAAAIAAzRQAAAAEBHko1OSArK/Aqt2MIHer/h2mxKp6EDh9a9TwZfGCXukrTiwAajhYN8Z3ic50M40GA==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (32, N'student32@example.edu', N'Heba Mahmoud', N'AQAAAAIAAzRQAAAAEO86wLSz+3gxXFoV2xu2EBPZkew6cr2hyiHP8nkR/Ab7svnfC8xxC//ENEPF/etOSw==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (33, N'student33@example.edu', N'Fady Nabil', N'AQAAAAIAAzRQAAAAEK7JU7+NQUpHlIwsACMu0XQcjvb8TUthtu4OZcni+w29w6Xey1Cwzwg5bXO2yGEMbQ==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (34, N'student34@example.edu', N'Rana Nabil', N'AQAAAAIAAzRQAAAAEGuyBLjwXwXwLc92Sip5hcRebD+smVCMBl72kPYzl5SSQtsZH7B3OlerZXVB64f2mg==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (35, N'student35@example.edu', N'Mohamed Nabil', N'AQAAAAIAAzRQAAAAEFfQmNwtnZdlCWX0Wrv+x0ei5D3T1fhbrVSvzu9N8Bom5S3FxR4Hep4YgjRtkS6Xvw==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (36, N'student36@example.edu', N'Basma Nabil', N'AQAAAAIAAzRQAAAAEFWJ4wXOY/wkOBOB9hRTX02webiMLqAaPg2rlLXwiH2K3xvmrQ/d/y6ETdNYCrcEaw==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (37, N'student37@example.edu', N'Bassem Khalil', N'AQAAAAIAAzRQAAAAEA6b8OLk+MmFQpV6UYpkKOCErxlnpw+1KOJm3pLJ7mReXiGrxsUB29d9kqoiIEIm6Q==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (38, N'student38@example.edu', N'Shahd Khalil', N'AQAAAAIAAzRQAAAAEFUBXbQgpI9IxfouWpSI6IZKvEq3dp8K+JDscSiOwziOk16+OLELtPAAkFPXRcsUKg==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (39, N'student39@example.edu', N'Hossam Khalil', N'AQAAAAIAAzRQAAAAEJ/Rwlm8KkprYsYNpJxvr3+KEK1QovLKaXbMi4bFFRyXCsTNWBA3wTB3Om04aFs5fA==', N'Student', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (40, N'student40@example.edu', N'Rania Khalil', N'AQAAAAIAAzRQAAAAENUM9WXzypFrfJwM7CtC6ldwVvUU/MjwpPeZOW/KCNaHlShxRVEQUvyXhIQyfiRmLA==', N'Student', N'Restricted', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (41, N'professor41@example.edu', N'Omar El Masry', N'AQAAAAIAAzRQAAAAEOWkorSk3stj92E+YtPN1V4Fs6fH1HgwFgDv3mxZX6FdcHGXp1yqHth7mF69NNO9Sw==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (42, N'professor42@example.edu', N'Mariam El Masry', N'AQAAAAIAAzRQAAAAEMNioQGsL4ald1niQRDu/UWvtacR7lpcnLXc0BLFC30NlR+6hSTbVTa5Rq3NAd/N8g==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (43, N'professor43@example.edu', N'Ahmed El Masry', N'AQAAAAIAAzRQAAAAEPz6HjzEiZd8UxqmQQ4zQi9p+N2BwDlRANpFgWF7XACnDDjWE6XTb+/YgB+iZAeLgw==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (44, N'professor44@example.edu', N'Salma El Masry', N'AQAAAAIAAzRQAAAAEG0M159FhB0CdNl/46fO7K9ZyRiViotn6liq0rcm2hJZeEH+YNUq6chU48J48WOxkg==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (45, N'professor45@example.edu', N'Youssef Hassan', N'AQAAAAIAAzRQAAAAEHfxpDvOVBUvLglBGrZ3CflnpxwqKO3bokA4o2CLCe6ftrG4W7NvJLD0sbpRdkcjmA==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (46, N'professor46@example.edu', N'Nour Hassan', N'AQAAAAIAAzRQAAAAEPo2iMujTCQditCRO5hMPhnBhuWFsPPV06EfDflgPb7/mbA+lnHG5kROgbArKhFecA==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (47, N'professor47@example.edu', N'Mostafa Hassan', N'AQAAAAIAAzRQAAAAEJCYxzGFTbPJ/Fkrh1Gsg6SKFlLIoXpICDgkBOdtWt7UFRQRir2l/Fm9ZSAyOPScgA==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (48, N'professor48@example.edu', N'Hana Hassan', N'AQAAAAIAAzRQAAAAELWKQyISpFn2wzOF0cHbTXfeeZHNZZFGs7LWW3uXBLT3s3IVUf4mfsT2hxNNSq9Xow==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (49, N'professor49@example.edu', N'Karim Ibrahim', N'AQAAAAIAAzRQAAAAEFMcrmI6zNSZmpq09Bizedv7rFKSruVuccWRhK19kLtnrJTuLfgYCdctSA3TVoILSw==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (50, N'professor50@example.edu', N'Farida Ibrahim', N'AQAAAAIAAzRQAAAAEKBlTMNe6mra1vtN9fAmEpOheHtSP5a1hRk7+bnPR5P4Lb6IKWfYgS/CCJjiC0fsIA==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (51, N'professor51@example.edu', N'Mahmoud Ibrahim', N'AQAAAAIAAzRQAAAAECEwWSLRtKhtgXDqfJEZFOQqAezVRkC6ahvvY1l1+l8KkmI+S+5W1ZKxqRVZTyfF7A==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (52, N'professor52@example.edu', N'Aya Ibrahim', N'AQAAAAIAAzRQAAAAENwthLM0/kR08c8vRpBvqZRPAZ9Pn3DZTSqEMrY4pVB1Ecd7q35Pz2gcuJW8g6wHjg==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (53, N'professor53@example.edu', N'Khaled Fawzy', N'AQAAAAIAAzRQAAAAELJpd89tBTfn8WGTO3pqy+tX2vlmUGjK1BvVT/H9ZoFvGqjuwuVi9idVVu5VhfGH0w==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (54, N'professor54@example.edu', N'Dina Fawzy', N'AQAAAAIAAzRQAAAAEJRTjzgZ4aGFPHe/ONgf+LPt8PrCXLEQ/fmDnKMhil+o7gRZWtFfxYxIFRJ1CNMxRw==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (55, N'professor55@example.edu', N'Amr Fawzy', N'AQAAAAIAAzRQAAAAEMkQfwS4luCxjWLizgX0dzpTDWiG36Ed6dZSdAFysFjUAuwflhbywXQSoFsWsDBELg==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (56, N'professor56@example.edu', N'Laila Fawzy', N'AQAAAAIAAzRQAAAAEN9SIsMtSTm755jVLhfz5TnXD7NgiwZX8aAlc41Kntiy3gw5ZYO8r37ekV1bkGjEog==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (57, N'professor57@example.edu', N'Hassan Abdelrahman', N'AQAAAAIAAzRQAAAAEIAwUz66R+bzznNk1Ufl84v0mdlgPJOXsEBJAs1JCBN1PebqyRuo5yfuDS5iBwosoQ==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (58, N'professor58@example.edu', N'Nada Abdelrahman', N'AQAAAAIAAzRQAAAAEK1H6a3ewL9hOln3PLHbSvbXUYi3TzxsShEqyXOYaNSRphIYcjyUvklxOuPS01YdPA==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (59, N'professor59@example.edu', N'Ali Abdelrahman', N'AQAAAAIAAzRQAAAAECBQdnBKo9gpNMqi5FFSmyKADy60kduRiXn9FV9yON7XJOSWEIAIGbzsdQlRnzpg4Q==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (60, N'professor60@example.edu', N'Malak Abdelrahman', N'AQAAAAIAAzRQAAAAEA7oVh4d+ipeXrdFxN4d2Qf+9hdKQbknw++8HEctlTB+2OZM+q/xEwmPrGnY0BY61w==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (61, N'professor61@example.edu', N'Ibrahim Mostafa', N'AQAAAAIAAzRQAAAAEBrK03YD6yCJSrzZ9THgfd/oDOeZ0ltUD1SCyOG+ZbsShg19kRV9HPxLyL+MVpTXIQ==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (62, N'professor62@example.edu', N'Menna Mostafa', N'AQAAAAIAAzRQAAAAEFd0Py3H2vvEk3vn780i2Du24I1jhkfMNOlzWZ5C7UG1Zaj4TuP6rvRJZXI7w94ZHQ==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (63, N'professor63@example.edu', N'Tarek Mostafa', N'AQAAAAIAAzRQAAAAEK0qACjxTS+b4UPBQHBezERvz4TPCqfPb5giEZq10lOSovnUP2CPaC2yc7C1DtEo8g==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (64, N'professor64@example.edu', N'Reem Mostafa', N'AQAAAAIAAzRQAAAAEPzsg5ZDrGs9lkBukd5DDqvY7AYYHfZT0ByY+9UH61Xu6Dx+Dku25bF25wFZ3Y5xaQ==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (65, N'professor65@example.edu', N'Ziad Soliman', N'AQAAAAIAAzRQAAAAEHjSE+xHtI2QNHeRM/JcmD6ousD71NbkSjQPqaZaXIp8/bg/rWWZlPsPNxU/kABBfg==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (66, N'professor66@example.edu', N'Habiba Soliman', N'AQAAAAIAAzRQAAAAEHDYDnN2ixuDS0sI1av2s/Wi9Bqcbom6x03ku+kmbQbquN276tIXTIN2lvOOa/OpWg==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (67, N'professor67@example.edu', N'Adham Soliman', N'AQAAAAIAAzRQAAAAEK41J/DiEUBLKzx71+UHfdSsF7Tm+b6jGUdem/Y6ED+jhGj4wR5j85qq+Iicg62HzQ==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (68, N'professor68@example.edu', N'Yasmin Soliman', N'AQAAAAIAAzRQAAAAEJcCGL1Zm0GcNC6VMA8vpDGooLANyDUjlpqwDtPuMWrC49ZSZ3ziI1Gnww4RKwcaHQ==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (69, N'professor69@example.edu', N'Sherif Mahmoud', N'AQAAAAIAAzRQAAAAEBTRMy1f3f8XpXDh002vtHI9DKjH1oxvMJBXrbW5jd/nRc9Spd2+1zlQOXDdkEun+Q==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (70, N'professor70@example.edu', N'Esraa Mahmoud', N'AQAAAAIAAzRQAAAAEE5/r5/CEOylPu+2xDirMPq8WWcbqp1Xl1l11b5lSAVpIU/UOMKYQ5y90H5+0dIpBQ==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (71, N'professor71@example.edu', N'Seif Mahmoud', N'AQAAAAIAAzRQAAAAEHaOb69jYbBC+NzQ8ZHMFJUyTBRmlIMPuPwRlQmaaSUM3wejfq3jElYmf9DQ+Wt80w==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (72, N'professor72@example.edu', N'Heba Mahmoud', N'AQAAAAIAAzRQAAAAEENFV0GNpqbtYKwwbxJHR4GxO/lZIkRvKBYbK61L5m0hdESWpmjzDfedRPMEEacV9w==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (73, N'professor73@example.edu', N'Fady Nabil', N'AQAAAAIAAzRQAAAAELeO/KhJn1eZGh1UpRhPUwpXB7vofZoBB3Jy9y2ug+Yus93iodrAteaEKLbvtOoPWQ==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (74, N'professor74@example.edu', N'Rana Nabil', N'AQAAAAIAAzRQAAAAEBobZ3dUCPPRaWcqVw/3J1dnHyzjHORO1CO6btBWvwlcKTv55yyGdO6CMkrEGkv27w==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (75, N'professor75@example.edu', N'Mohamed Nabil', N'AQAAAAIAAzRQAAAAEIdrrncdFq1KDCUYReMavlRaqRUJ7CkND9NvLOWwEWKqvs7Dcceq6XhfYV53wziwJw==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (76, N'professor76@example.edu', N'Basma Nabil', N'AQAAAAIAAzRQAAAAEB4Ai4t/Eb2OVL9w2Ue8GbrnIyjxUCcvq9/RVJz0mqmAVMS89b+gJpgpXKF4tg+e7w==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (77, N'professor77@example.edu', N'Bassem Khalil', N'AQAAAAIAAzRQAAAAEIMiFViXTjgDoIq4PdNU0OU1VVIyWGwZnUtsyIxKIuJH75GZZKYJ/on9zluGQTqz4g==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (78, N'professor78@example.edu', N'Shahd Khalil', N'AQAAAAIAAzRQAAAAELBxAiz82X2M7JI2ZySOiuy/C05tiVkEphgl4ZySClczrsaMbPwuwVIJwnYUJKXIsQ==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (79, N'professor79@example.edu', N'Hossam Khalil', N'AQAAAAIAAzRQAAAAEBh1l1qYcfHmHpxrW8rPEkADrc2DimDQF3FPN/c/J4LL34hI0ZYWdSVxbcmyTy+HDg==', N'Professor', N'Active', N'2026-10-01T09:00:00.000');
INSERT dbo.[UserAccount] ([UserID], [UniversityEmail], [DisplayName], [PasswordHash], [Role], [AccountStatus], [CreatedAt])
VALUES (80, N'professor80@example.edu', N'Rania Khalil', N'AQAAAAIAAzRQAAAAEFUu2uXQ+V9OzJrylHxVOrFcalAimnTJp4m0XI1tRfgs+KkXC92p8kfw/7UFiGCKfw==', N'Professor', N'Inactive', N'2026-10-01T09:00:00.000');
SET IDENTITY_INSERT dbo.[UserAccount] OFF;
SET IDENTITY_INSERT dbo.[Department] ON;
INSERT dbo.[Department] ([DepartmentID], [DepartmentCode], [DepartmentName], [Description])
VALUES (1, N'DSAI', N'Data Science and AI', N'Interdisciplinary academic research in data science and ai.');
INSERT dbo.[Department] ([DepartmentID], [DepartmentCode], [DepartmentName], [Description])
VALUES (2, N'CS', N'Computer Science', N'Interdisciplinary academic research in computer science.');
INSERT dbo.[Department] ([DepartmentID], [DepartmentCode], [DepartmentName], [Description])
VALUES (3, N'ENG', N'Engineering', N'Interdisciplinary academic research in engineering.');
INSERT dbo.[Department] ([DepartmentID], [DepartmentCode], [DepartmentName], [Description])
VALUES (4, N'BIO', N'Biomedical Sciences', N'Interdisciplinary academic research in biomedical sciences.');
INSERT dbo.[Department] ([DepartmentID], [DepartmentCode], [DepartmentName], [Description])
VALUES (5, N'ENV', N'Environmental Sciences', N'Interdisciplinary academic research in environmental sciences.');
INSERT dbo.[Department] ([DepartmentID], [DepartmentCode], [DepartmentName], [Description])
VALUES (6, N'MAT', N'Materials Science', N'Interdisciplinary academic research in materials science.');
SET IDENTITY_INSERT dbo.[Department] OFF;
SET IDENTITY_INSERT dbo.[ResearchArea] ON;
INSERT dbo.[ResearchArea] ([AreaID], [AreaName], [Description])
VALUES (1, N'Artificial Intelligence', N'Student research in artificial intelligence.');
INSERT dbo.[ResearchArea] ([AreaID], [AreaName], [Description])
VALUES (2, N'Robotics', N'Student research in robotics.');
INSERT dbo.[ResearchArea] ([AreaID], [AreaName], [Description])
VALUES (3, N'Biomedical Engineering', N'Student research in biomedical engineering.');
INSERT dbo.[ResearchArea] ([AreaID], [AreaName], [Description])
VALUES (4, N'Sustainable Energy', N'Student research in sustainable energy.');
INSERT dbo.[ResearchArea] ([AreaID], [AreaName], [Description])
VALUES (5, N'Data Science', N'Student research in data science.');
INSERT dbo.[ResearchArea] ([AreaID], [AreaName], [Description])
VALUES (6, N'Water Research', N'Student research in water research.');
INSERT dbo.[ResearchArea] ([AreaID], [AreaName], [Description])
VALUES (7, N'Computer Vision', N'Student research in computer vision.');
INSERT dbo.[ResearchArea] ([AreaID], [AreaName], [Description])
VALUES (8, N'Materials Science', N'Student research in materials science.');
SET IDENTITY_INSERT dbo.[ResearchArea] OFF;
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (1, N'SYN20260001', N'Data Science and AI Engineering', 2, 2.5, N'Interested in applied research and reproducible evidence.', 1);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (2, N'SYN20260002', N'Data Science and AI Engineering', 3, 2.6, N'Interested in applied research and reproducible evidence.', 2);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (3, N'SYN20260003', N'Data Science and AI Engineering', 4, 2.7, N'Interested in applied research and reproducible evidence.', 3);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (4, N'SYN20260004', N'Data Science and AI Engineering', 1, 2.8, N'Interested in applied research and reproducible evidence.', 4);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (5, N'SYN20260005', N'Data Science and AI Engineering', 2, 2.9, N'Interested in applied research and reproducible evidence.', 5);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (6, N'SYN20260006', N'Data Science and AI Engineering', 3, 3.0, N'Interested in applied research and reproducible evidence.', 6);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (7, N'SYN20260007', N'Data Science and AI Engineering', 4, 3.1, N'Interested in applied research and reproducible evidence.', 1);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (8, N'SYN20260008', N'Data Science and AI Engineering', 1, 3.2, N'Interested in applied research and reproducible evidence.', 2);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (9, N'SYN20260009', N'Data Science and AI Engineering', 2, 3.3, N'Interested in applied research and reproducible evidence.', 3);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (10, N'SYN20260010', N'Data Science and AI Engineering', 3, 3.4, N'Interested in applied research and reproducible evidence.', 4);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (11, N'SYN20260011', N'Data Science and AI Engineering', 4, 3.5, N'Interested in applied research and reproducible evidence.', 5);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (12, N'SYN20260012', N'Data Science and AI Engineering', 1, 3.6, N'Interested in applied research and reproducible evidence.', 6);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (13, N'SYN20260013', N'Data Science and AI Engineering', 2, 3.7, N'Interested in applied research and reproducible evidence.', 1);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (14, N'SYN20260014', N'Data Science and AI Engineering', 3, 3.8, N'Interested in applied research and reproducible evidence.', 2);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (15, N'SYN20260015', N'Data Science and AI Engineering', 4, 3.9, N'Interested in applied research and reproducible evidence.', 3);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (16, N'SYN20260016', N'Data Science and AI Engineering', 1, 2.4, N'Interested in applied research and reproducible evidence.', 4);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (17, N'SYN20260017', N'Data Science and AI Engineering', 2, 2.5, N'Interested in applied research and reproducible evidence.', 5);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (18, N'SYN20260018', N'Data Science and AI Engineering', 3, 2.6, N'Interested in applied research and reproducible evidence.', 6);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (19, N'SYN20260019', N'Data Science and AI Engineering', 4, 2.7, N'Interested in applied research and reproducible evidence.', 1);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (20, N'SYN20260020', N'Data Science and AI Engineering', 1, 2.8, N'Interested in applied research and reproducible evidence.', 2);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (21, N'SYN20260021', N'Data Science and AI Engineering', 2, 2.9, N'Interested in applied research and reproducible evidence.', 3);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (22, N'SYN20260022', N'Data Science and AI Engineering', 3, 3.0, N'Interested in applied research and reproducible evidence.', 4);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (23, N'SYN20260023', N'Data Science and AI Engineering', 4, 3.1, N'Interested in applied research and reproducible evidence.', 5);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (24, N'SYN20260024', N'Data Science and AI Engineering', 1, 3.2, N'Interested in applied research and reproducible evidence.', 6);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (25, N'SYN20260025', N'Data Science and AI Engineering', 2, 3.3, N'Interested in applied research and reproducible evidence.', 1);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (26, N'SYN20260026', N'Data Science and AI Engineering', 3, 3.4, N'Interested in applied research and reproducible evidence.', 2);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (27, N'SYN20260027', N'Data Science and AI Engineering', 4, 3.5, N'Interested in applied research and reproducible evidence.', 3);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (28, N'SYN20260028', N'Data Science and AI Engineering', 1, 3.6, N'Interested in applied research and reproducible evidence.', 4);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (29, N'SYN20260029', N'Data Science and AI Engineering', 2, 3.7, N'Interested in applied research and reproducible evidence.', 5);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (30, N'SYN20260030', N'Data Science and AI Engineering', 3, 3.8, N'Interested in applied research and reproducible evidence.', 6);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (31, N'SYN20260031', N'Data Science and AI Engineering', 4, 3.9, N'Interested in applied research and reproducible evidence.', 1);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (32, N'SYN20260032', N'Data Science and AI Engineering', 1, 2.4, N'Interested in applied research and reproducible evidence.', 2);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (33, N'SYN20260033', N'Data Science and AI Engineering', 2, 2.5, N'Interested in applied research and reproducible evidence.', 3);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (34, N'SYN20260034', N'Data Science and AI Engineering', 3, 2.6, N'Interested in applied research and reproducible evidence.', 4);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (35, N'SYN20260035', N'Data Science and AI Engineering', 4, 2.7, N'Interested in applied research and reproducible evidence.', 5);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (36, N'SYN20260036', N'Data Science and AI Engineering', 1, 2.8, N'Interested in applied research and reproducible evidence.', 6);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (37, N'SYN20260037', N'Data Science and AI Engineering', 2, 2.9, N'Interested in applied research and reproducible evidence.', 1);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (38, N'SYN20260038', N'Data Science and AI Engineering', 3, 3.0, N'Interested in applied research and reproducible evidence.', 2);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (39, N'SYN20260039', N'Data Science and AI Engineering', 4, 3.1, N'Interested in applied research and reproducible evidence.', 3);
INSERT dbo.[StudentProfile] ([UserID], [StudentNumber], [DegreeProgram], [StudyLevel], [CGPA], [Biography], [DepartmentID])
VALUES (40, N'SYN20260040', N'Data Science and AI Engineering', 1, 3.2, N'Interested in applied research and reproducible evidence.', 4);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (41, N'SYNFAC041', N'Associate Professor', N'Research Building, Room 141', N'Supervising interdisciplinary student research.', 1);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (42, N'SYNFAC042', N'Professor', N'Research Building, Room 142', N'Supervising interdisciplinary student research.', 2);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (43, N'SYNFAC043', N'Associate Professor', N'Research Building, Room 143', N'Supervising interdisciplinary student research.', 3);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (44, N'SYNFAC044', N'Professor', N'Research Building, Room 144', N'Supervising interdisciplinary student research.', 4);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (45, N'SYNFAC045', N'Associate Professor', N'Research Building, Room 145', N'Supervising interdisciplinary student research.', 5);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (46, N'SYNFAC046', N'Professor', N'Research Building, Room 146', N'Supervising interdisciplinary student research.', 6);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (47, N'SYNFAC047', N'Associate Professor', N'Research Building, Room 147', N'Supervising interdisciplinary student research.', 1);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (48, N'SYNFAC048', N'Professor', N'Research Building, Room 148', N'Supervising interdisciplinary student research.', 2);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (49, N'SYNFAC049', N'Associate Professor', N'Research Building, Room 149', N'Supervising interdisciplinary student research.', 3);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (50, N'SYNFAC050', N'Professor', N'Research Building, Room 150', N'Supervising interdisciplinary student research.', 4);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (51, N'SYNFAC051', N'Associate Professor', N'Research Building, Room 151', N'Supervising interdisciplinary student research.', 5);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (52, N'SYNFAC052', N'Professor', N'Research Building, Room 152', N'Supervising interdisciplinary student research.', 6);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (53, N'SYNFAC053', N'Associate Professor', N'Research Building, Room 153', N'Supervising interdisciplinary student research.', 1);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (54, N'SYNFAC054', N'Professor', N'Research Building, Room 154', N'Supervising interdisciplinary student research.', 2);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (55, N'SYNFAC055', N'Associate Professor', N'Research Building, Room 155', N'Supervising interdisciplinary student research.', 3);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (56, N'SYNFAC056', N'Professor', N'Research Building, Room 156', N'Supervising interdisciplinary student research.', 4);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (57, N'SYNFAC057', N'Associate Professor', N'Research Building, Room 157', N'Supervising interdisciplinary student research.', 5);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (58, N'SYNFAC058', N'Professor', N'Research Building, Room 158', N'Supervising interdisciplinary student research.', 6);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (59, N'SYNFAC059', N'Associate Professor', N'Research Building, Room 159', N'Supervising interdisciplinary student research.', 1);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (60, N'SYNFAC060', N'Professor', N'Research Building, Room 160', N'Supervising interdisciplinary student research.', 2);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (61, N'SYNFAC061', N'Associate Professor', N'Research Building, Room 161', N'Supervising interdisciplinary student research.', 3);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (62, N'SYNFAC062', N'Professor', N'Research Building, Room 162', N'Supervising interdisciplinary student research.', 4);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (63, N'SYNFAC063', N'Associate Professor', N'Research Building, Room 163', N'Supervising interdisciplinary student research.', 5);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (64, N'SYNFAC064', N'Professor', N'Research Building, Room 164', N'Supervising interdisciplinary student research.', 6);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (65, N'SYNFAC065', N'Associate Professor', N'Research Building, Room 165', N'Supervising interdisciplinary student research.', 1);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (66, N'SYNFAC066', N'Professor', N'Research Building, Room 166', N'Supervising interdisciplinary student research.', 2);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (67, N'SYNFAC067', N'Associate Professor', N'Research Building, Room 167', N'Supervising interdisciplinary student research.', 3);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (68, N'SYNFAC068', N'Professor', N'Research Building, Room 168', N'Supervising interdisciplinary student research.', 4);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (69, N'SYNFAC069', N'Associate Professor', N'Research Building, Room 169', N'Supervising interdisciplinary student research.', 5);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (70, N'SYNFAC070', N'Professor', N'Research Building, Room 170', N'Supervising interdisciplinary student research.', 6);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (71, N'SYNFAC071', N'Associate Professor', N'Research Building, Room 171', N'Supervising interdisciplinary student research.', 1);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (72, N'SYNFAC072', N'Professor', N'Research Building, Room 172', N'Supervising interdisciplinary student research.', 2);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (73, N'SYNFAC073', N'Associate Professor', N'Research Building, Room 173', N'Supervising interdisciplinary student research.', 3);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (74, N'SYNFAC074', N'Professor', N'Research Building, Room 174', N'Supervising interdisciplinary student research.', 4);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (75, N'SYNFAC075', N'Associate Professor', N'Research Building, Room 175', N'Supervising interdisciplinary student research.', 5);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (76, N'SYNFAC076', N'Professor', N'Research Building, Room 176', N'Supervising interdisciplinary student research.', 6);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (77, N'SYNFAC077', N'Associate Professor', N'Research Building, Room 177', N'Supervising interdisciplinary student research.', 1);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (78, N'SYNFAC078', N'Professor', N'Research Building, Room 178', N'Supervising interdisciplinary student research.', 2);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (79, N'SYNFAC079', N'Associate Professor', N'Research Building, Room 179', N'Supervising interdisciplinary student research.', 3);
INSERT dbo.[ProfessorProfile] ([UserID], [StaffNumber], [AcademicRank], [OfficeLocation], [ResearchBiography], [DepartmentID])
VALUES (80, N'SYNFAC080', N'Professor', N'Research Building, Room 180', N'Supervising interdisciplinary student research.', 4);
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (1, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (1, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (1, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (2, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (2, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (2, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (3, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (3, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (3, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (4, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (4, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (4, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (5, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (5, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (5, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (6, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (6, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (6, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (7, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (7, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (7, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (8, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (8, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (8, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (9, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (9, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (9, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (10, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (10, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (10, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (11, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (11, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (11, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (12, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (12, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (12, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (13, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (13, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (13, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (14, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (14, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (14, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (15, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (15, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (15, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (16, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (16, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (16, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (17, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (17, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (17, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (18, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (18, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (18, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (19, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (19, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (19, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (20, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (20, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (20, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (21, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (21, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (21, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (22, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (22, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (22, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (23, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (23, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (23, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (24, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (24, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (24, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (25, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (25, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (25, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (26, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (26, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (26, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (27, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (27, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (27, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (28, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (28, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (28, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (29, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (29, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (29, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (30, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (30, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (30, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (31, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (31, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (31, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (32, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (32, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (32, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (33, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (33, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (33, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (34, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (34, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (34, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (35, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (35, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (35, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (36, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (36, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (36, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (37, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (37, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (37, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (38, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (38, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (38, N'Data analysis');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (39, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (39, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (39, N'C++');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (40, N'Python');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (40, N'Research writing');
INSERT dbo.[StudentSkill] ([UserID], [Skill])
VALUES (40, N'Data analysis');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (1, N'Artificial Intelligence');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (1, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (2, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (2, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (3, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (3, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (4, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (4, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (5, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (5, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (6, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (6, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (7, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (7, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (8, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (8, N'Artificial Intelligence');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (9, N'Artificial Intelligence');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (9, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (10, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (10, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (11, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (11, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (12, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (12, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (13, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (13, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (14, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (14, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (15, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (15, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (16, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (16, N'Artificial Intelligence');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (17, N'Artificial Intelligence');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (17, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (18, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (18, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (19, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (19, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (20, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (20, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (21, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (21, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (22, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (22, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (23, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (23, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (24, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (24, N'Artificial Intelligence');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (25, N'Artificial Intelligence');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (25, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (26, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (26, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (27, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (27, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (28, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (28, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (29, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (29, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (30, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (30, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (31, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (31, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (32, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (32, N'Artificial Intelligence');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (33, N'Artificial Intelligence');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (33, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (34, N'Robotics');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (34, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (35, N'Biomedical Engineering');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (35, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (36, N'Sustainable Energy');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (36, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (37, N'Data Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (37, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (38, N'Water Research');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (38, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (39, N'Computer Vision');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (39, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (40, N'Materials Science');
INSERT dbo.[StudentResearchInterest] ([UserID], [ResearchInterest])
VALUES (40, N'Artificial Intelligence');
SET IDENTITY_INSERT dbo.[ResearchProject] ON;
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (1, N'Autonomous navigation for campus rovers', N'Investigate autonomous navigation for campus rovers using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 1, 41);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (2, N'Early detection of crop disease', N'Investigate early detection of crop disease using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 2, 42);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (3, N'Arabic speech accessibility tools', N'Investigate arabic speech accessibility tools using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 3, 43);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (4, N'Solar forecasting for smart campuses', N'Investigate solar forecasting for smart campuses using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 4, 44);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (5, N'Nile water quality analytics', N'Investigate nile water quality analytics using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Closed', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 5, 45);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (6, N'Low-cost biomedical imaging', N'Investigate low-cost biomedical imaging using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 6, 46);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (7, N'Recyclable composites for clean energy', N'Investigate recyclable composites for clean energy using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 1, 47);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (8, N'Vision-assisted robotic manipulation', N'Investigate vision-assisted robotic manipulation using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 2, 48);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (9, N'Learning analytics for student success', N'Investigate learning analytics for student success using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 3, 49);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (10, N'Smart irrigation under water scarcity', N'Investigate smart irrigation under water scarcity using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Closed', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 4, 50);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (11, N'Explainable medical image classification', N'Investigate explainable medical image classification using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 5, 41);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (12, N'Multi-sensor mapping for mobile robots', N'Investigate multi-sensor mapping for mobile robots using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 6, 42);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (13, N'Arabic document understanding', N'Investigate arabic document understanding using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 1, 43);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (14, N'Energy-aware edge AI', N'Investigate energy-aware edge ai using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 2, 44);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (15, N'Wastewater treatment using nanomaterials', N'Investigate wastewater treatment using nanomaterials using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 3, 45);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (16, N'Assistive interfaces for inclusive learning', N'Investigate assistive interfaces for inclusive learning using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 4, 46);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (17, N'Graph learning for research discovery', N'Investigate graph learning for research discovery using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 5, 47);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (18, N'Smart traffic flow prediction', N'Investigate smart traffic flow prediction using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 6, 48);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (19, N'Battery health estimation', N'Investigate battery health estimation using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 1, 49);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (20, N'Air quality monitoring networks', N'Investigate air quality monitoring networks using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Closed', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 2, 50);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (21, N'Safe human-robot collaboration', N'Investigate safe human-robot collaboration using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 3, 41);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (22, N'Drought-resilient crop monitoring', N'Investigate drought-resilient crop monitoring using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 4, 42);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (23, N'Arabic sentiment in public services', N'Investigate arabic sentiment in public services using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 5, 43);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (24, N'Microgrid demand optimization', N'Investigate microgrid demand optimization using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 6, 44);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (25, N'Data-driven flood risk mapping', N'Investigate data-driven flood risk mapping using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Closed', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 1, 45);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (26, N'Wearable rehabilitation sensors', N'Investigate wearable rehabilitation sensors using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 2, 46);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (27, N'Sustainable packaging materials', N'Investigate sustainable packaging materials using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 3, 47);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (28, N'Precision agriculture from satellite images', N'Investigate precision agriculture from satellite images using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 4, 48);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (29, N'Multilingual academic search', N'Investigate multilingual academic search using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 5, 49);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (30, N'Low-power environmental sensing', N'Investigate low-power environmental sensing using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 6, 50);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (31, N'Student research recommendation models', N'Investigate student research recommendation models using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 1, 41);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (32, N'Robust perception under dust', N'Investigate robust perception under dust using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 2, 42);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (33, N'Remote laboratory learning', N'Investigate remote laboratory learning using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 3, 43);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (34, N'Efficient desalination membranes', N'Investigate efficient desalination membranes using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 4, 44);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (35, N'Responsible AI in education', N'Investigate responsible ai in education using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Closed', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 5, 45);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (36, N'Renewable energy storage design', N'Investigate renewable energy storage design using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'InProgress', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 6, 46);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (37, N'Digital twins for campus buildings', N'Investigate digital twins for campus buildings using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Open', N'Visible', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 1, 47);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (38, N'Biosensors for water contaminants', N'Investigate biosensors for water contaminants using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Completed', N'Visible', 6, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 2, 48);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (39, N'Open datasets for Egyptian research', N'Investigate open datasets for egyptian research using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Completed', N'Visible', 4, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 3, 49);
INSERT dbo.[ResearchProject] ([ProjectID], [Title], [Description], [ProjectStatus], [Visibility], [PositionCapacity], [ApplicationDeadline], [StartDate], [EndDate], [DepartmentID], [SupervisorUserID])
VALUES (40, N'Accessible indoor navigation', N'Investigate accessible indoor navigation using a reproducible dataset, a research prototype and a documented evaluation. Collaborate across disciplines to compare methods and identify practical limitations.', N'Cancelled', N'Hidden', 5, N'2027-01-30T20:00:00.000', N'2026-12-02', N'2027-05-30', 4, 50);
SET IDENTITY_INSERT dbo.[ResearchProject] OFF;
SET IDENTITY_INSERT dbo.[ProjectArea] ON;
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (1, 1, 1);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (2, 1, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (3, 2, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (4, 2, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (5, 3, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (6, 3, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (7, 4, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (8, 4, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (9, 5, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (10, 5, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (11, 6, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (12, 6, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (13, 7, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (14, 7, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (15, 8, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (16, 8, 1);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (17, 9, 1);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (18, 9, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (19, 10, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (20, 10, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (21, 11, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (22, 11, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (23, 12, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (24, 12, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (25, 13, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (26, 13, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (27, 14, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (28, 14, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (29, 15, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (30, 15, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (31, 16, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (32, 16, 1);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (33, 17, 1);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (34, 17, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (35, 18, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (36, 18, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (37, 19, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (38, 19, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (39, 20, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (40, 20, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (41, 21, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (42, 21, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (43, 22, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (44, 22, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (45, 23, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (46, 23, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (47, 24, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (48, 24, 1);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (49, 25, 1);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (50, 25, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (51, 26, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (52, 26, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (53, 27, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (54, 27, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (55, 28, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (56, 28, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (57, 29, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (58, 29, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (59, 30, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (60, 30, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (61, 31, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (62, 31, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (63, 32, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (64, 32, 1);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (65, 33, 1);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (66, 33, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (67, 34, 2);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (68, 34, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (69, 35, 3);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (70, 35, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (71, 36, 4);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (72, 36, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (73, 37, 5);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (74, 37, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (75, 38, 6);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (76, 38, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (77, 39, 7);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (78, 39, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (79, 40, 8);
INSERT dbo.[ProjectArea] ([ProjectAreaID], [ProjectID], [AreaID])
VALUES (80, 40, 1);
SET IDENTITY_INSERT dbo.[ProjectArea] OFF;
SET IDENTITY_INSERT dbo.[ProjectRequirement] ON;
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (1, N'Skill', N'Python programming and a willingness to learn.', 1, 1);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (2, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 1);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (3, N'Other', N'Prior research experience is welcome.', 0, 1);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (4, N'Skill', N'Python programming and a willingness to learn.', 1, 2);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (5, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 2);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (6, N'Other', N'Prior research experience is welcome.', 0, 2);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (7, N'Skill', N'Python programming and a willingness to learn.', 1, 3);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (8, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 3);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (9, N'Other', N'Prior research experience is welcome.', 0, 3);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (10, N'Skill', N'Python programming and a willingness to learn.', 1, 4);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (11, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 4);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (12, N'Other', N'Prior research experience is welcome.', 0, 4);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (13, N'Skill', N'Python programming and a willingness to learn.', 1, 5);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (14, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 5);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (15, N'Other', N'Prior research experience is welcome.', 0, 5);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (16, N'Skill', N'Python programming and a willingness to learn.', 1, 6);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (17, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 6);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (18, N'Other', N'Prior research experience is welcome.', 0, 6);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (19, N'Skill', N'Python programming and a willingness to learn.', 1, 7);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (20, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 7);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (21, N'Other', N'Prior research experience is welcome.', 0, 7);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (22, N'Skill', N'Python programming and a willingness to learn.', 1, 8);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (23, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 8);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (24, N'Other', N'Prior research experience is welcome.', 0, 8);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (25, N'Skill', N'Python programming and a willingness to learn.', 1, 9);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (26, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 9);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (27, N'Other', N'Prior research experience is welcome.', 0, 9);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (28, N'Skill', N'Python programming and a willingness to learn.', 1, 10);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (29, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 10);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (30, N'Other', N'Prior research experience is welcome.', 0, 10);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (31, N'Skill', N'Python programming and a willingness to learn.', 1, 11);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (32, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 11);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (33, N'Other', N'Prior research experience is welcome.', 0, 11);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (34, N'Skill', N'Python programming and a willingness to learn.', 1, 12);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (35, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 12);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (36, N'Other', N'Prior research experience is welcome.', 0, 12);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (37, N'Skill', N'Python programming and a willingness to learn.', 1, 13);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (38, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 13);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (39, N'Other', N'Prior research experience is welcome.', 0, 13);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (40, N'Skill', N'Python programming and a willingness to learn.', 1, 14);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (41, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 14);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (42, N'Other', N'Prior research experience is welcome.', 0, 14);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (43, N'Skill', N'Python programming and a willingness to learn.', 1, 15);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (44, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 15);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (45, N'Other', N'Prior research experience is welcome.', 0, 15);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (46, N'Skill', N'Python programming and a willingness to learn.', 1, 16);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (47, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 16);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (48, N'Other', N'Prior research experience is welcome.', 0, 16);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (49, N'Skill', N'Python programming and a willingness to learn.', 1, 17);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (50, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 17);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (51, N'Other', N'Prior research experience is welcome.', 0, 17);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (52, N'Skill', N'Python programming and a willingness to learn.', 1, 18);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (53, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 18);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (54, N'Other', N'Prior research experience is welcome.', 0, 18);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (55, N'Skill', N'Python programming and a willingness to learn.', 1, 19);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (56, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 19);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (57, N'Other', N'Prior research experience is welcome.', 0, 19);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (58, N'Skill', N'Python programming and a willingness to learn.', 1, 20);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (59, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 20);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (60, N'Other', N'Prior research experience is welcome.', 0, 20);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (61, N'Skill', N'Python programming and a willingness to learn.', 1, 21);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (62, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 21);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (63, N'Other', N'Prior research experience is welcome.', 0, 21);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (64, N'Skill', N'Python programming and a willingness to learn.', 1, 22);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (65, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 22);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (66, N'Other', N'Prior research experience is welcome.', 0, 22);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (67, N'Skill', N'Python programming and a willingness to learn.', 1, 23);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (68, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 23);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (69, N'Other', N'Prior research experience is welcome.', 0, 23);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (70, N'Skill', N'Python programming and a willingness to learn.', 1, 24);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (71, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 24);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (72, N'Other', N'Prior research experience is welcome.', 0, 24);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (73, N'Skill', N'Python programming and a willingness to learn.', 1, 25);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (74, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 25);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (75, N'Other', N'Prior research experience is welcome.', 0, 25);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (76, N'Skill', N'Python programming and a willingness to learn.', 1, 26);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (77, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 26);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (78, N'Other', N'Prior research experience is welcome.', 0, 26);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (79, N'Skill', N'Python programming and a willingness to learn.', 1, 27);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (80, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 27);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (81, N'Other', N'Prior research experience is welcome.', 0, 27);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (82, N'Skill', N'Python programming and a willingness to learn.', 1, 28);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (83, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 28);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (84, N'Other', N'Prior research experience is welcome.', 0, 28);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (85, N'Skill', N'Python programming and a willingness to learn.', 1, 29);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (86, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 29);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (87, N'Other', N'Prior research experience is welcome.', 0, 29);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (88, N'Skill', N'Python programming and a willingness to learn.', 1, 30);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (89, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 30);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (90, N'Other', N'Prior research experience is welcome.', 0, 30);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (91, N'Skill', N'Python programming and a willingness to learn.', 1, 31);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (92, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 31);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (93, N'Other', N'Prior research experience is welcome.', 0, 31);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (94, N'Skill', N'Python programming and a willingness to learn.', 1, 32);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (95, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 32);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (96, N'Other', N'Prior research experience is welcome.', 0, 32);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (97, N'Skill', N'Python programming and a willingness to learn.', 1, 33);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (98, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 33);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (99, N'Other', N'Prior research experience is welcome.', 0, 33);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (100, N'Skill', N'Python programming and a willingness to learn.', 1, 34);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (101, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 34);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (102, N'Other', N'Prior research experience is welcome.', 0, 34);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (103, N'Skill', N'Python programming and a willingness to learn.', 1, 35);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (104, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 35);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (105, N'Other', N'Prior research experience is welcome.', 0, 35);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (106, N'Skill', N'Python programming and a willingness to learn.', 1, 36);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (107, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 36);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (108, N'Other', N'Prior research experience is welcome.', 0, 36);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (109, N'Skill', N'Python programming and a willingness to learn.', 1, 37);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (110, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 37);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (111, N'Other', N'Prior research experience is welcome.', 0, 37);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (112, N'Skill', N'Python programming and a willingness to learn.', 1, 38);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (113, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 38);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (114, N'Other', N'Prior research experience is welcome.', 0, 38);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (115, N'Skill', N'Python programming and a willingness to learn.', 1, 39);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (116, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 39);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (117, N'Other', N'Prior research experience is welcome.', 0, 39);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (118, N'Skill', N'Python programming and a willingness to learn.', 1, 40);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (119, N'Academic', N'A foundation in statistics or equivalent experience.', 1, 40);
INSERT dbo.[ProjectRequirement] ([RequirementID], [RequirementType], [CriterionText], [IsMandatory], [ProjectID])
VALUES (120, N'Other', N'Prior research experience is welcome.', 0, 40);
SET IDENTITY_INSERT dbo.[ProjectRequirement] OFF;
SET IDENTITY_INSERT dbo.[ResearchApplication] ON;
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (1, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 1, 1, 41);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (2, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 22, 1, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (3, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 23, 1, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (4, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 2, 2, 42);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (5, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 23, 2, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (6, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 24, 2, 42);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (7, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 3, 3, 43);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (8, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 24, 3, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (9, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 25, 3, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (10, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 4, 4, 44);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (11, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 25, 4, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (12, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 26, 4, 44);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (13, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 5, 5, 45);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (14, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 26, 5, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (15, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 27, 5, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (16, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 6, 6, 46);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (17, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 27, 6, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (18, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 28, 6, 46);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (19, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 7, 7, 47);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (20, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 28, 7, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (21, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 29, 7, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (22, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 8, 8, 48);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (23, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 29, 8, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (24, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 30, 8, 48);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (25, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 9, 9, 49);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (26, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 30, 9, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (27, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 31, 9, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (28, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 10, 10, 50);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (29, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 31, 10, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (30, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 32, 10, 50);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (31, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 11, 11, 41);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (32, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 32, 11, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (33, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 33, 11, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (34, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 12, 12, 42);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (35, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 33, 12, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (36, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 34, 12, 42);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (37, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 13, 13, 43);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (38, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 34, 13, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (39, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 35, 13, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (40, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 14, 14, 44);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (41, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 35, 14, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (42, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 36, 14, 44);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (43, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 15, 15, 45);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (44, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 36, 15, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (45, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 37, 15, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (46, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 16, 16, 46);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (47, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 37, 16, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (48, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 38, 16, 46);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (49, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 17, 17, 47);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (50, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 38, 17, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (51, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 39, 17, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (52, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 18, 18, 48);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (53, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 39, 18, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (54, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 40, 18, 48);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (55, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 19, 19, 49);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (56, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 40, 19, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (57, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 21, 19, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (58, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 20, 20, 50);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (59, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 21, 20, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (60, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 22, 20, 50);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (61, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 1, 21, 41);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (62, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 22, 21, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (63, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 23, 21, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (64, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 2, 22, 42);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (65, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 23, 22, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (66, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 24, 22, 42);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (67, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 3, 23, 43);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (68, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 24, 23, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (69, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 25, 23, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (70, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 4, 24, 44);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (71, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 25, 24, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (72, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 26, 24, 44);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (73, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 5, 25, 45);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (74, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 26, 25, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (75, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 27, 25, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (76, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 6, 26, 46);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (77, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 27, 26, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (78, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 28, 26, 46);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (79, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 7, 27, 47);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (80, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 28, 27, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (81, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 29, 27, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (82, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 8, 28, 48);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (83, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 29, 28, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (84, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 30, 28, 48);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (85, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 9, 29, 49);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (86, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 30, 29, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (87, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 31, 29, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (88, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 10, 30, 50);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (89, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 31, 30, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (90, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 32, 30, 50);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (91, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 11, 31, 41);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (92, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 32, 31, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (93, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 33, 31, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (94, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 12, 32, 42);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (95, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 33, 32, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (96, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 34, 32, 42);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (97, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 13, 33, 43);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (98, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 34, 33, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (99, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 35, 33, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (100, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 14, 34, 44);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (101, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 35, 34, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (102, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 36, 34, 44);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (103, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 15, 35, 45);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (104, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 36, 35, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (105, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 37, 35, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (106, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 16, 36, 46);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (107, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 37, 36, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (108, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 38, 36, 46);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (109, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 17, 37, 47);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (110, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Pending', NULL, NULL, 38, 37, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (111, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 39, 37, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (112, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 18, 38, 48);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (113, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 39, 38, 48);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (114, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 40, 38, 48);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (115, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 19, 39, 49);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (116, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 40, 39, 49);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (117, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Withdrawn', NULL, NULL, 21, 39, NULL);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (118, N'2026-12-01T09:00:00.000', N'I would like to contribute my programming and research skills.', NULL, N'Accepted', N'2026-12-02T10:00:00.000', N'Eligibility verified and initial team placement completed.', 20, 40, 50);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (119, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 21, 40, 50);
INSERT dbo.[ResearchApplication] ([ApplicationID], [AppliedAt], [Motivation], [SupportingDocumentURI], [ApplicationStatus], [ReviewedAt], [DecisionNote], [StudentUserID], [ProjectID], [ReviewerUserID])
VALUES (120, N'2026-12-01T10:00:00.000', N'I am interested in this research area and ready to contribute.', NULL, N'Rejected', N'2026-12-02T11:00:00.000', N'A different academic match is needed.', 22, 40, 50);
SET IDENTITY_INSERT dbo.[ResearchApplication] OFF;
SET IDENTITY_INSERT dbo.[ResearchTeam] ON;
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (1, N'Research Group 1', N'2026-12-02T09:00:00.000', N'Active', 1);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (2, N'Research Group 2', N'2026-12-02T09:00:00.000', N'Active', 2);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (3, N'Research Group 3', N'2026-12-02T09:00:00.000', N'Active', 3);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (4, N'Research Group 4', N'2026-12-02T09:00:00.000', N'Active', 4);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (5, N'Research Group 5', N'2026-12-02T09:00:00.000', N'Active', 5);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (6, N'Research Group 6', N'2026-12-02T09:00:00.000', N'Active', 6);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (7, N'Research Group 7', N'2026-12-02T09:00:00.000', N'Active', 7);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (8, N'Research Group 8', N'2026-12-02T09:00:00.000', N'Active', 8);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (9, N'Research Group 9', N'2026-12-02T09:00:00.000', N'Active', 9);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (10, N'Research Group 10', N'2026-12-02T09:00:00.000', N'Active', 10);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (11, N'Research Group 11', N'2026-12-02T09:00:00.000', N'Active', 11);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (12, N'Research Group 12', N'2026-12-02T09:00:00.000', N'Active', 12);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (13, N'Research Group 13', N'2026-12-02T09:00:00.000', N'Active', 13);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (14, N'Research Group 14', N'2026-12-02T09:00:00.000', N'Active', 14);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (15, N'Research Group 15', N'2026-12-02T09:00:00.000', N'Active', 15);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (16, N'Research Group 16', N'2026-12-02T09:00:00.000', N'Active', 16);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (17, N'Research Group 17', N'2026-12-02T09:00:00.000', N'Active', 17);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (18, N'Research Group 18', N'2026-12-02T09:00:00.000', N'Active', 18);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (19, N'Research Group 19', N'2026-12-02T09:00:00.000', N'Active', 19);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (20, N'Research Group 20', N'2026-12-02T09:00:00.000', N'Active', 20);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (21, N'Research Group 21', N'2026-12-02T09:00:00.000', N'Active', 21);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (22, N'Research Group 22', N'2026-12-02T09:00:00.000', N'Active', 22);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (23, N'Research Group 23', N'2026-12-02T09:00:00.000', N'Active', 23);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (24, N'Research Group 24', N'2026-12-02T09:00:00.000', N'Active', 24);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (25, N'Research Group 25', N'2026-12-02T09:00:00.000', N'Active', 25);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (26, N'Research Group 26', N'2026-12-02T09:00:00.000', N'Active', 26);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (27, N'Research Group 27', N'2026-12-02T09:00:00.000', N'Active', 27);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (28, N'Research Group 28', N'2026-12-02T09:00:00.000', N'Active', 28);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (29, N'Research Group 29', N'2026-12-02T09:00:00.000', N'Active', 29);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (30, N'Research Group 30', N'2026-12-02T09:00:00.000', N'Active', 30);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (31, N'Research Group 31', N'2026-12-02T09:00:00.000', N'Active', 31);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (32, N'Research Group 32', N'2026-12-02T09:00:00.000', N'Active', 32);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (33, N'Research Group 33', N'2026-12-02T09:00:00.000', N'Active', 33);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (34, N'Research Group 34', N'2026-12-02T09:00:00.000', N'Active', 34);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (35, N'Research Group 35', N'2026-12-02T09:00:00.000', N'Active', 35);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (36, N'Research Group 36', N'2026-12-02T09:00:00.000', N'Active', 36);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (37, N'Research Group 37', N'2026-12-02T09:00:00.000', N'Active', 37);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (38, N'Research Group 38', N'2026-12-02T09:00:00.000', N'Archived', 38);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (39, N'Research Group 39', N'2026-12-02T09:00:00.000', N'Archived', 39);
INSERT dbo.[ResearchTeam] ([TeamID], [TeamName], [CreatedAt], [TeamStatus], [ProjectID])
VALUES (40, N'Research Group 40', N'2026-12-02T09:00:00.000', N'Archived', 40);
SET IDENTITY_INSERT dbo.[ResearchTeam] OFF;
SET IDENTITY_INSERT dbo.[TeamMembership] ON;
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (1, N'2026-12-02T10:00:00.000', NULL, N'Member', 1, 1);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (2, N'2026-12-02T10:00:00.000', NULL, N'Member', 2, 2);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (3, N'2026-12-02T10:00:00.000', NULL, N'Leader', 3, 3);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (4, N'2026-12-02T10:00:00.000', NULL, N'Member', 4, 4);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (5, N'2026-12-02T10:00:00.000', NULL, N'Member', 5, 5);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (6, N'2026-12-02T10:00:00.000', NULL, N'Leader', 6, 6);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (7, N'2026-12-02T10:00:00.000', NULL, N'Member', 7, 7);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (8, N'2026-12-02T10:00:00.000', NULL, N'Member', 8, 8);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (9, N'2026-12-02T10:00:00.000', NULL, N'Leader', 9, 9);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (10, N'2026-12-02T10:00:00.000', NULL, N'Member', 10, 10);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (11, N'2026-12-02T10:00:00.000', NULL, N'Member', 11, 11);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (12, N'2026-12-02T10:00:00.000', NULL, N'Leader', 12, 12);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (13, N'2026-12-02T10:00:00.000', NULL, N'Member', 13, 13);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (14, N'2026-12-02T10:00:00.000', NULL, N'Member', 14, 14);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (15, N'2026-12-02T10:00:00.000', NULL, N'Leader', 15, 15);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (16, N'2026-12-02T10:00:00.000', NULL, N'Member', 16, 16);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (17, N'2026-12-02T10:00:00.000', NULL, N'Member', 17, 17);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (18, N'2026-12-02T10:00:00.000', NULL, N'Leader', 18, 18);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (19, N'2026-12-02T10:00:00.000', NULL, N'Member', 19, 19);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (20, N'2026-12-02T10:00:00.000', NULL, N'Member', 20, 20);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (21, N'2026-12-02T10:00:00.000', NULL, N'Leader', 1, 21);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (22, N'2026-12-02T10:00:00.000', NULL, N'Member', 2, 22);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (23, N'2026-12-02T10:00:00.000', NULL, N'Member', 3, 23);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (24, N'2026-12-02T10:00:00.000', NULL, N'Leader', 4, 24);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (25, N'2026-12-02T10:00:00.000', NULL, N'Member', 5, 25);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (26, N'2026-12-02T10:00:00.000', NULL, N'Member', 6, 26);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (27, N'2026-12-02T10:00:00.000', NULL, N'Leader', 7, 27);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (28, N'2026-12-02T10:00:00.000', NULL, N'Member', 8, 28);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (29, N'2026-12-02T10:00:00.000', NULL, N'Member', 9, 29);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (30, N'2026-12-02T10:00:00.000', NULL, N'Leader', 10, 30);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (31, N'2026-12-02T10:00:00.000', NULL, N'Member', 11, 31);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (32, N'2026-12-02T10:00:00.000', NULL, N'Member', 12, 32);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (33, N'2026-12-02T10:00:00.000', NULL, N'Leader', 13, 33);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (34, N'2026-12-02T10:00:00.000', NULL, N'Member', 14, 34);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (35, N'2026-12-02T10:00:00.000', NULL, N'Member', 15, 35);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (36, N'2026-12-02T10:00:00.000', NULL, N'Leader', 16, 36);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (37, N'2026-12-02T10:00:00.000', NULL, N'Member', 17, 37);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (38, N'2026-12-02T10:00:00.000', N'2026-12-05T10:00:00.000', N'Member', 18, 38);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (39, N'2026-12-02T10:00:00.000', N'2026-12-05T10:00:00.000', N'Leader', 19, 39);
INSERT dbo.[TeamMembership] ([MembershipID], [JoinedAt], [LeftAt], [MembershipRole], [StudentUserID], [TeamID])
VALUES (40, N'2026-12-02T10:00:00.000', N'2026-12-05T10:00:00.000', N'Member', 20, 40);
SET IDENTITY_INSERT dbo.[TeamMembership] OFF;
SET IDENTITY_INSERT dbo.[Milestone] ON;
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (1, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 1);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (2, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 2);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (3, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 3);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (4, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 4);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (5, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 5);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (6, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 6);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (7, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 7);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (8, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 8);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (9, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 9);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (10, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 10);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (11, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 11);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (12, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 12);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (13, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 13);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (14, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 14);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (15, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 15);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (16, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 16);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (17, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 17);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (18, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 18);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (19, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 19);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (20, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 20);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (21, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 21);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (22, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 22);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (23, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 23);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (24, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 24);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (25, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 25);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (26, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 26);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (27, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 27);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (28, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 28);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (29, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 29);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (30, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 30);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (31, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 31);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (32, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 32);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (33, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 33);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (34, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 34);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (35, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 35);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (36, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 36);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (37, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 37);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (38, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', N'2026-12-05T09:00:00.000', 38);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (39, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', N'2026-12-05T09:00:00.000', 39);
INSERT dbo.[Milestone] ([MilestoneID], [Title], [Description], [DueAt], [CompletedAt], [ProjectID])
VALUES (40, N'Prototype and evidence review', N'Present a reproducible baseline prototype and supporting evidence.', N'2027-02-01T12:00:00.000', NULL, 40);
SET IDENTITY_INSERT dbo.[Milestone] OFF;
SET IDENTITY_INSERT dbo.[Task] ON;
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (1, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 1, 1, 1);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (2, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 1, 1, 1);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (3, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 2, 2, 2);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (4, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 2, 2, 2);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (5, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 3, 3, 3);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (6, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 3, 3, 3);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (7, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 4, 4, 4);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (8, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 4, 4, 4);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (9, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 5, 5, 5);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (10, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 5, 5, 5);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (11, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 6, 6, 6);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (12, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 6, 6, 6);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (13, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 7, 7, 7);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (14, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 7, 7, 7);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (15, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 8, 8, 8);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (16, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 8, 8, 8);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (17, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 9, 9, 9);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (18, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 9, 9, 9);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (19, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 10, 10, 10);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (20, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 10, 10, 10);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (21, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 11, 11, 11);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (22, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 11, 11, 11);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (23, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 12, 12, 12);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (24, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 12, 12, 12);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (25, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 13, 13, 13);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (26, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 13, 13, 13);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (27, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 14, 14, 14);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (28, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 14, 14, 14);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (29, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 15, 15, 15);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (30, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 15, 15, 15);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (31, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 16, 16, 16);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (32, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 16, 16, 16);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (33, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 17, 17, 17);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (34, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 17, 17, 17);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (35, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 18, 18, 18);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (36, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 18, 18, 18);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (37, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 19, 19, 19);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (38, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 19, 19, 19);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (39, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 20, 20, 20);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (40, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 20, 20, 20);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (41, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 21, 21, 21);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (42, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 21, 21, 21);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (43, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 22, 22, 22);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (44, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 22, 22, 22);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (45, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 23, 23, 23);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (46, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 23, 23, 23);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (47, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 24, 24, 24);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (48, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 24, 24, 24);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (49, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 25, 25, 25);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (50, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 25, 25, 25);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (51, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 26, 26, 26);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (52, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 26, 26, 26);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (53, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 27, 27, 27);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (54, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 27, 27, 27);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (55, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 28, 28, 28);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (56, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 28, 28, 28);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (57, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 29, 29, 29);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (58, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 29, 29, 29);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (59, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 30, 30, 30);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (60, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 30, 30, 30);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (61, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 31, 31, 31);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (62, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 31, 31, 31);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (63, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 32, 32, 32);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (64, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 32, 32, 32);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (65, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 33, 33, 33);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (66, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 33, 33, 33);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (67, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 34, 34, 34);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (68, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 34, 34, 34);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (69, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 35, 35, 35);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (70, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 35, 35, 35);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (71, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 36, 36, 36);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (72, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 36, 36, 36);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (73, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'InProgress', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 37, 37, 37);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (74, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Assigned', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 37, 37, 37);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (75, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'Completed', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', N'2026-12-05T09:00:00.000', 38, 38, 38);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (76, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Completed', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', N'2026-12-05T09:00:00.000', 38, 38, 38);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (77, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'Completed', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', N'2026-12-05T09:00:00.000', 39, 39, 39);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (78, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Completed', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', N'2026-12-05T09:00:00.000', 39, 39, 39);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (79, N'Literature review and baseline', N'Document methods, cite evidence and submit a reproducible artifact.', N'Cancelled', N'High', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 40, 40, 40);
INSERT dbo.[Task] ([TaskID], [Title], [Description], [TaskStatus], [Priority], [AssignedAt], [DueAt], [CompletedAt], [TeamID], [MembershipID], [MilestoneID])
VALUES (80, N'Prepare the evaluation dataset', N'Document methods, cite evidence and submit a reproducible artifact.', N'Cancelled', N'Normal', N'2026-12-03T09:00:00.000', N'2027-01-10T12:00:00.000', NULL, 40, 40, 40);
SET IDENTITY_INSERT dbo.[Task] OFF;
SET IDENTITY_INSERT dbo.[TaskSubmission] ON;
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (1, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/1/baseline', N'Baseline report and evaluation methodology.', 1);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (2, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/1/revision-2', N'Revised methodology and comparison.', 1);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (3, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/2/baseline', N'Baseline report and evaluation methodology.', 3);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (4, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/2/revision-2', N'Revised methodology and comparison.', 3);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (5, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/3/baseline', N'Baseline report and evaluation methodology.', 5);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (6, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/3/revision-2', N'Revised methodology and comparison.', 5);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (7, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/4/baseline', N'Baseline report and evaluation methodology.', 7);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (8, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/4/revision-2', N'Revised methodology and comparison.', 7);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (9, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/5/baseline', N'Baseline report and evaluation methodology.', 9);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (10, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/5/revision-2', N'Revised methodology and comparison.', 9);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (11, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/6/baseline', N'Baseline report and evaluation methodology.', 11);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (12, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/6/revision-2', N'Revised methodology and comparison.', 11);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (13, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/7/baseline', N'Baseline report and evaluation methodology.', 13);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (14, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/7/revision-2', N'Revised methodology and comparison.', 13);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (15, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/8/baseline', N'Baseline report and evaluation methodology.', 15);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (16, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/8/revision-2', N'Revised methodology and comparison.', 15);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (17, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/9/baseline', N'Baseline report and evaluation methodology.', 17);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (18, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/9/revision-2', N'Revised methodology and comparison.', 17);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (19, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/10/baseline', N'Baseline report and evaluation methodology.', 19);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (20, 2, N'2026-12-04T18:00:00.000', N'https://example.org/research/10/revision-2', N'Revised methodology and comparison.', 19);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (21, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/11/baseline', N'Baseline report and evaluation methodology.', 21);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (22, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/12/baseline', N'Baseline report and evaluation methodology.', 23);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (23, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/13/baseline', N'Baseline report and evaluation methodology.', 25);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (24, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/14/baseline', N'Baseline report and evaluation methodology.', 27);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (25, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/15/baseline', N'Baseline report and evaluation methodology.', 29);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (26, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/16/baseline', N'Baseline report and evaluation methodology.', 31);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (27, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/17/baseline', N'Baseline report and evaluation methodology.', 33);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (28, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/18/baseline', N'Baseline report and evaluation methodology.', 35);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (29, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/19/baseline', N'Baseline report and evaluation methodology.', 37);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (30, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/20/baseline', N'Baseline report and evaluation methodology.', 39);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (31, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/21/baseline', N'Baseline report and evaluation methodology.', 41);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (32, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/22/baseline', N'Baseline report and evaluation methodology.', 43);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (33, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/23/baseline', N'Baseline report and evaluation methodology.', 45);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (34, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/24/baseline', N'Baseline report and evaluation methodology.', 47);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (35, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/25/baseline', N'Baseline report and evaluation methodology.', 49);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (36, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/26/baseline', N'Baseline report and evaluation methodology.', 51);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (37, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/27/baseline', N'Baseline report and evaluation methodology.', 53);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (38, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/28/baseline', N'Baseline report and evaluation methodology.', 55);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (39, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/29/baseline', N'Baseline report and evaluation methodology.', 57);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (40, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/30/baseline', N'Baseline report and evaluation methodology.', 59);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (41, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/31/baseline', N'Baseline report and evaluation methodology.', 61);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (42, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/32/baseline', N'Baseline report and evaluation methodology.', 63);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (43, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/33/baseline', N'Baseline report and evaluation methodology.', 65);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (44, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/34/baseline', N'Baseline report and evaluation methodology.', 67);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (45, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/35/baseline', N'Baseline report and evaluation methodology.', 69);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (46, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/36/baseline', N'Baseline report and evaluation methodology.', 71);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (47, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/37/baseline', N'Baseline report and evaluation methodology.', 73);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (48, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/38/baseline', N'Baseline report and evaluation methodology.', 75);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (49, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/39/baseline', N'Baseline report and evaluation methodology.', 77);
INSERT dbo.[TaskSubmission] ([SubmissionID], [RevisionNumber], [SubmittedAt], [ContentURI], [SubmissionNote], [TaskID])
VALUES (50, 1, N'2026-12-04T10:00:00.000', N'https://example.org/research/40/baseline', N'Baseline report and evaluation methodology.', 79);
SET IDENTITY_INSERT dbo.[TaskSubmission] OFF;
SET IDENTITY_INSERT dbo.[ProjectEvaluation] ON;
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (1, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 81, 41, 1);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (2, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 82, 42, 3);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (3, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 83, 43, 5);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (4, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 84, 44, 7);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (5, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 85, 45, 9);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (6, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 86, 46, 11);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (7, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 87, 47, 13);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (8, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 88, 48, 15);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (9, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 89, 49, 17);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (10, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 90, 50, 19);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (11, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 91, 41, 21);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (12, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 92, 42, 22);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (13, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 93, 43, 23);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (14, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 94, 44, 24);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (15, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 95, 45, 25);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (16, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 96, 46, 26);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (17, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 97, 47, 27);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (18, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 98, 48, 28);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (19, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 99, 49, 29);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (20, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 80, 50, 30);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (21, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 81, 41, 31);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (22, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 82, 42, 32);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (23, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 83, 43, 33);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (24, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 84, 44, 34);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (25, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 85, 45, 35);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (26, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 86, 46, 36);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (27, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 87, 47, 37);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (28, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 88, 48, 38);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (29, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 89, 49, 39);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (30, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 90, 50, 40);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (31, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 91, 41, 41);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (32, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 92, 42, 42);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (33, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 93, 43, 43);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (34, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 94, 44, 44);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (35, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 95, 45, 45);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (36, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 96, 46, 46);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (37, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 97, 47, 47);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (38, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 98, 48, 48);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (39, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'RevisionRequested', 99, 49, 49);
INSERT dbo.[ProjectEvaluation] ([EvaluationID], [EvaluatedAt], [Feedback], [Outcome], [Score], [ProfessorUserID], [SubmissionID])
VALUES (40, N'2026-12-04T15:00:00.000', N'Clear baseline. Extend the comparison and discuss limitations.', N'Approved', 80, 50, 50);
SET IDENTITY_INSERT dbo.[ProjectEvaluation] OFF;
COMMIT;
GO

-- 05_Database_Validation.sql
USE ZewailNexus;
GO
SET NOCOUNT ON;
DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) THROW 50200,'A foreign key is disabled or untrusted.',1;
IF EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 50201,'A CHECK constraint is disabled or untrusted.',1;
IF EXISTS(SELECT 1 FROM dbo.UserAccount u WHERE (u.Role='Student' AND NOT EXISTS(SELECT 1 FROM dbo.StudentProfile s WHERE s.UserID=u.UserID)) OR (u.Role='Professor' AND NOT EXISTS(SELECT 1 FROM dbo.ProfessorProfile p WHERE p.UserID=u.UserID)) OR (u.Role<>'Student' AND EXISTS(SELECT 1 FROM dbo.StudentProfile s WHERE s.UserID=u.UserID)) OR (u.Role<>'Professor' AND EXISTS(SELECT 1 FROM dbo.ProfessorProfile p WHERE p.UserID=u.UserID))) THROW 50210,'Academic profile role and coverage',1;
IF EXISTS(SELECT 1 FROM dbo.ResearchProject p WHERE p.ProjectStatus='Open' AND (p.Visibility<>'Visible' OR p.ApplicationDeadline IS NULL OR p.StartDate IS NULL OR NOT EXISTS(SELECT 1 FROM dbo.ProjectArea a WHERE a.ProjectID=p.ProjectID))) THROW 50211,'Open project publication',1;
IF EXISTS(SELECT 1 FROM dbo.ResearchProject p WHERE p.PositionCapacity<(SELECT COUNT(*) FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=p.ProjectID AND m.LeftAt IS NULL)) THROW 50212,'Active occupancy exceeds capacity',1;
IF EXISTS(SELECT 1 FROM dbo.ResearchApplication a WHERE a.ApplicationStatus='Accepted' AND NOT EXISTS(SELECT 1 FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID WHERE t.ProjectID=a.ProjectID AND m.StudentUserID=a.StudentUserID AND m.JoinedAt=a.ReviewedAt)) THROW 50213,'Accepted application missing initial placement',1;
IF EXISTS(SELECT 1 FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID LEFT JOIN dbo.ResearchApplication a ON a.ProjectID=t.ProjectID AND a.StudentUserID=m.StudentUserID WHERE a.ApplicationStatus IS NULL OR a.ApplicationStatus<>'Accepted' OR m.JoinedAt<a.ReviewedAt) THROW 50214,'Membership without accepted candidacy',1;
IF EXISTS(SELECT 1 FROM dbo.TeamMembership a JOIN dbo.ResearchTeam ta ON ta.TeamID=a.TeamID JOIN dbo.TeamMembership b ON b.StudentUserID=a.StudentUserID AND b.MembershipID>a.MembershipID JOIN dbo.ResearchTeam tb ON tb.TeamID=b.TeamID WHERE ta.ProjectID=tb.ProjectID AND a.JoinedAt<COALESCE(b.LeftAt,CONVERT(DATETIME2(3),'9999-12-31')) AND b.JoinedAt<COALESCE(a.LeftAt,CONVERT(DATETIME2(3),'9999-12-31'))) THROW 50215,'Overlapping student-project intervals',1;
IF EXISTS(SELECT 1 FROM dbo.TeamMembership m JOIN dbo.ResearchTeam t ON t.TeamID=m.TeamID JOIN dbo.ResearchProject p ON p.ProjectID=t.ProjectID WHERE m.LeftAt IS NULL AND (t.TeamStatus='Archived' OR p.ProjectStatus IN ('Completed','Cancelled'))) THROW 50216,'Current membership in archived team or ended project',1;
IF EXISTS(SELECT 1 FROM dbo.Task task JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID JOIN dbo.Milestone m ON m.MilestoneID=task.MilestoneID WHERE m.ProjectID<>t.ProjectID) THROW 50217,'Task milestone project mismatch',1;
IF EXISTS(SELECT 1 FROM dbo.Task t JOIN dbo.TeamMembership m ON m.MembershipID=t.MembershipID WHERE t.AssignedAt<m.JoinedAt OR (m.LeftAt IS NOT NULL AND t.AssignedAt>=m.LeftAt)) THROW 50218,'Task assigned outside membership interval',1;
IF EXISTS(SELECT 1 FROM dbo.TaskSubmission s JOIN dbo.Task t ON t.TaskID=s.TaskID JOIN dbo.TeamMembership m ON m.MembershipID=t.MembershipID WHERE s.SubmittedAt<t.AssignedAt OR (m.LeftAt IS NOT NULL AND s.SubmittedAt>=m.LeftAt)) THROW 50219,'Submission outside original assignment interval',1;
IF EXISTS(SELECT TaskID FROM dbo.TaskSubmission GROUP BY TaskID HAVING MIN(RevisionNumber)<>1 OR MAX(RevisionNumber)<>COUNT(*)) THROW 50220,'Nonsequential submission revisions',1;
IF EXISTS(SELECT 1 FROM dbo.ProjectEvaluation e JOIN dbo.TaskSubmission s ON s.SubmissionID=e.SubmissionID JOIN dbo.Task task ON task.TaskID=s.TaskID JOIN dbo.ResearchTeam t ON t.TeamID=task.TeamID JOIN dbo.ResearchProject p ON p.ProjectID=t.ProjectID WHERE e.ProfessorUserID<>p.SupervisorUserID OR e.EvaluatedAt<s.SubmittedAt) THROW 50221,'Invalid evaluation author or chronology',1;
SELECT (SELECT COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('dbo')) AS TableCount,(SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.schema_id=SCHEMA_ID('dbo')) AS ColumnCount,(SELECT COUNT(*) FROM sys.foreign_keys) AS ForeignKeyCount,(SELECT COUNT(*) FROM sys.check_constraints) AS CheckCount;
SELECT N'UserAccount' AS TableName,COUNT(*) AS ActualRows,80 AS InitialSeedRows FROM dbo.[UserAccount];
SELECT N'Department' AS TableName,COUNT(*) AS ActualRows,6 AS InitialSeedRows FROM dbo.[Department];
SELECT N'ResearchArea' AS TableName,COUNT(*) AS ActualRows,8 AS InitialSeedRows FROM dbo.[ResearchArea];
SELECT N'StudentProfile' AS TableName,COUNT(*) AS ActualRows,40 AS InitialSeedRows FROM dbo.[StudentProfile];
SELECT N'ProfessorProfile' AS TableName,COUNT(*) AS ActualRows,40 AS InitialSeedRows FROM dbo.[ProfessorProfile];
SELECT N'StudentSkill' AS TableName,COUNT(*) AS ActualRows,120 AS InitialSeedRows FROM dbo.[StudentSkill];
SELECT N'StudentResearchInterest' AS TableName,COUNT(*) AS ActualRows,80 AS InitialSeedRows FROM dbo.[StudentResearchInterest];
SELECT N'ResearchProject' AS TableName,COUNT(*) AS ActualRows,40 AS InitialSeedRows FROM dbo.[ResearchProject];
SELECT N'ProjectArea' AS TableName,COUNT(*) AS ActualRows,80 AS InitialSeedRows FROM dbo.[ProjectArea];
SELECT N'ProjectRequirement' AS TableName,COUNT(*) AS ActualRows,120 AS InitialSeedRows FROM dbo.[ProjectRequirement];
SELECT N'ResearchApplication' AS TableName,COUNT(*) AS ActualRows,120 AS InitialSeedRows FROM dbo.[ResearchApplication];
SELECT N'ResearchTeam' AS TableName,COUNT(*) AS ActualRows,40 AS InitialSeedRows FROM dbo.[ResearchTeam];
SELECT N'TeamMembership' AS TableName,COUNT(*) AS ActualRows,40 AS InitialSeedRows FROM dbo.[TeamMembership];
SELECT N'Milestone' AS TableName,COUNT(*) AS ActualRows,40 AS InitialSeedRows FROM dbo.[Milestone];
SELECT N'Task' AS TableName,COUNT(*) AS ActualRows,80 AS InitialSeedRows FROM dbo.[Task];
SELECT N'TaskSubmission' AS TableName,COUNT(*) AS ActualRows,50 AS InitialSeedRows FROM dbo.[TaskSubmission];
SELECT N'ProjectEvaluation' AS TableName,COUNT(*) AS ActualRows,40 AS InitialSeedRows FROM dbo.[ProjectEvaluation];
SELECT N'Validation completed without detected violations.' AS Result;
GO
