USE ZewailNexus;
GO
SET XACT_ABORT ON;
SET NOCOUNT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    SET IDENTITY_INSERT dbo.Department ON; INSERT dbo.Department(DepartmentID,DepartmentCode,DepartmentName) VALUES(1,N'UNCOMMITTED_PK',N'Uncommitted PK test');
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (2627,2601) THROW;
END CATCH;
SELECT N'DB001' AS TestID,N'PK uniqueness' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.UserAccount SET UniversityEmail=(SELECT UniversityEmail FROM dbo.UserAccount WHERE UserID=1) WHERE UserID=2;
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (2601,2627) THROW;
END CATCH;
SELECT N'DB002' AS TestID,N'Email uniqueness' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.StudentProfile SET DepartmentID=2147483000 WHERE UserID=1;
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (547) THROW;
END CATCH;
SELECT N'DB003' AS TestID,N'Foreign key integrity' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.StudentProfile SET CGPA=5 WHERE UserID=1;
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (547) THROW;
END CATCH;
SELECT N'DB004' AS TestID,N'CGPA CHECK domain' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.UserAccount SET AccountStatus=N'Unknown' WHERE UserID=1;
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (547) THROW;
END CATCH;
SELECT N'DB005' AS TestID,N'Account status domain' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.UserAccount SET Role=N'Professor' WHERE UserID=1;
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (50002) THROW;
END CATCH;
SELECT N'DB006' AS TestID,N'Profile role guard' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Task SET MembershipID=2 WHERE TaskID=1;
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (547) THROW;
END CATCH;
SELECT N'DB007' AS TestID,N'Same-team composite reference' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.ResearchApplication(AppliedAt,Motivation,ApplicationStatus,StudentUserID,ProjectID) VALUES(SYSUTCDATETIME(),N'Uncommitted duplicate',N'Pending',1,1);
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (2627,2601) THROW;
END CATCH;
SELECT N'DB008' AS TestID,N'Application pair uniqueness' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.TaskSubmission SET RevisionNumber=0 WHERE SubmissionID=1;
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (547) THROW;
END CATCH;
SELECT N'DB009' AS TestID,N'Positive revision number' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.ProjectEvaluation(EvaluatedAt,Feedback,Outcome,ProfessorUserID,SubmissionID) SELECT SYSUTCDATETIME(),N'Uncommitted duplicate',N'Approved',ProfessorUserID,SubmissionID FROM dbo.ProjectEvaluation WHERE EvaluationID=1;
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (2627,2601) THROW;
END CATCH;
SELECT N'DB010' AS TestID,N'One evaluation per version' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.ResearchTeam(TeamName,CreatedAt,TeamStatus,ProjectID) VALUES(N'Uncommitted invalid reference',SYSUTCDATETIME(),N'Active',2147483000);
    ROLLBACK;
    THROW 50999,'Invalid operation unexpectedly succeeded.',1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    SET IDENTITY_INSERT dbo.Department OFF;
    IF ERROR_NUMBER() NOT IN (547) THROW;
END CATCH;
SELECT N'DB011' AS TestID,N'Failed transaction leaves no team' AS TestedFeature,N'PASS - expected constraint rejection and rollback' AS Result;
GO
