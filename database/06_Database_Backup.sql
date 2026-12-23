USE master;
GO
DECLARE @Directory NVARCHAR(4000)=CONVERT(NVARCHAR(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @Directory IS NULL THROW 50300,'Choose an existing backup directory writable by the SQL Server service.',1;
DECLARE @Separator NCHAR(1)=CASE WHEN CHARINDEX(N'/',@Directory)>0 THEN N'/' ELSE NCHAR(92) END;
DECLARE @Path NVARCHAR(4000)=@Directory+CASE WHEN RIGHT(@Directory,1) IN (N'/',NCHAR(92)) THEN N'' ELSE @Separator END+N'Zewail_Nexus.bak';
IF EXISTS(SELECT 1 FROM msdb.dbo.backupmediafamily WHERE physical_device_name=@Path)
    THROW 50301,'That backup path was previously used. Choose a fresh filename before running a new backup.',1;
BACKUP DATABASE ZewailNexus TO DISK=@Path WITH COPY_ONLY,CHECKSUM,STATS=10;
RESTORE VERIFYONLY FROM DISK=@Path WITH CHECKSUM;
SELECT @Path AS BackupPath;
GO
