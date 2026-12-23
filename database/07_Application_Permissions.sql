USE ZewailNexus;
GO
-- Optional runtime principal after creating a SQL login in SSMS with your own password.
IF SUSER_ID(N'ZewailNexusApp') IS NULL
    THROW 50500,'Create the ZewailNexusApp login in SSMS first, using a private password of your choice.',1;
IF DATABASE_PRINCIPAL_ID(N'ZewailNexusRuntime') IS NULL CREATE ROLE ZewailNexusRuntime;
IF DATABASE_PRINCIPAL_ID(N'ZewailNexusApp') IS NULL CREATE USER ZewailNexusApp FOR LOGIN ZewailNexusApp;
GRANT SELECT,INSERT,UPDATE,DELETE ON SCHEMA::dbo TO ZewailNexusRuntime;
ALTER ROLE ZewailNexusRuntime ADD MEMBER ZewailNexusApp;
GO
