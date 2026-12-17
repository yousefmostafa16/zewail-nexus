# Setup Guide · Phase 5

The integrated build includes the updated React client. See Phase_5.md for the current validation record. Historical reports and the sections on course requirements reflect the original Phase 4 brief.

For the integrated browser demonstration, see Documentation/Demo_Guide.md and its standalone PDF. From the extracted root, Scripts/Start-Nexus.ps1 restores/builds the backend and serves the bundled client. Its -RebuildClient option runs npm ci, TypeScript validation and the Vite production build before starting ASP.NET Core. Confirm your local instance configuration before the first run.

## 1. Install the required software

Install:

1. **Microsoft SQL Server 2022 Developer or Express**, or a newer compatible version. SQL Server is the actual database engine. Developer is appropriate for academic development. The supplied binary backup was created by SQL Server 2022, so use 2022 or newer to restore it.
2. **SQL Server Management Studio (SSMS)**. SSMS is a separate management client; installing SSMS alone does not install the database engine.
3. **.NET 10 SDK**, a supported LTS version. Install the SDK, not only the runtime. The final integration build used SDK 10.0.405; Backend/global.json permits a compatible .NET 10 feature-band SDK.
4. **Visual Studio 2026** with ASP.NET/web development support, or **Visual Studio Code** with C# tooling. You can also use the .NET terminal commands without an IDE.
5. **Node.js 24 LTS with npm** for editing or rebuilding the React frontend. The compiled client is included.
6. **Postman**, optionally. The included PowerShell and Python testing mechanisms can send requests without a custom GUI.

Official downloads:

- https://www.microsoft.com/en-us/sql-server/sql-server-downloads
- https://learn.microsoft.com/en-us/ssms/install/install
- https://dotnet.microsoft.com/en-us/download/dotnet/10.0
- https://visualstudio.microsoft.com/downloads/
- https://code.visualstudio.com/download
- https://www.postman.com/downloads/

Extract the ZIP before opening project files. Do not run the project from the ZIP preview. A convenient example directory is `C:\Projects\Zewail_Nexus_Phase_5`.

## 2. Connect to SQL Server in SSMS

Start the installed SQL Server service. Open SSMS, choose Database Engine and use the actual instance name installed on your computer:

| Installed instance | Example server name |
|---|---|
| Local default SQL Server | `localhost` or `.` |
| Local SQL Server Express | `.\SQLEXPRESS` |
| Another named instance | `COMPUTERNAME\INSTANCE` |
| SQL Server on a fixed TCP port | `localhost,1433` or the actual configured port |

Choose Windows Authentication when using a local Windows account with appropriate permissions. If a local development instance uses a self-signed certificate, SSMS may require the Trust server certificate option. Use a trusted certificate and its verified host name for a deployed environment.

## 3. Install the database: choose one route

### Route A: run the SQL installer

In SSMS use File > Open > File and open `Database/Zewail_Nexus_Complete.sql`. Execute it with F5 against your local engine. It creates ZewailNexus, all approved tables and constraints, inserts the synthetic data and runs validation. It never drops an existing database.

Stop if an error appears. Table and seed scripts intentionally reject rerunning installation against an already installed database. They do not delete existing work. If a database with this name already exists, inspect and use it or choose a separate fresh installation on another development instance; do not drop unrelated data.

The database is created with **Latin1_General_100_CI_AS** collation. This matches the approved case-insensitive email rule and avoids a SQL Server DBCC mixed-collation inspection failure observed during testing. Existing databases are not silently re-collated or rewritten by the installer. Use the exact fresh-install script and retain its collation choice.

To run individual installation files instead, use this order:

1. 01_Create_Database.sql
2. 02_Create_Tables.sql
3. 03_Insert_Sample_Data.sql
4. 05_Database_Validation.sql

Do not execute both the complete installer and the individual installation route on the same populated database. 04_Application_Queries.sql is a parameterized query catalog, not an all-at-once installation script. 06_Database_Backup.sql is a deliberate backup action after validation. The optional permissions script is explained in Section 11.

### Route B: restore the genuine supplied backup

The included Database/Zewail_Nexus.bak is a real SQL Server backup of the pristine 1,024-row seed before administrator bootstrap. It was checksum-verified and restore-tested. It contains no test login password or preconfigured administrator account.

1. Copy the .bak to a folder readable by the SQL Server service account on the SQL Server computer.
2. In SSMS right-click Databases > Restore Database.
3. Choose Device, browse, Add and select the .bak.
4. Use ZewailNexus if that name is unused. For a trial restore, prefer a new name such as ZewailNexus_RestoreTest.
5. On Files, relocate the database files to valid local data/log directories if the source paths are not available. The backup was made on Linux; the original physical paths will differ from your Windows paths.
6. Review the destination carefully. Do not choose overwrite for an existing unrelated database.
7. Restore and inspect the result. If you use a different database name, put that name in the connection string and adjust the validation script's USE line.

SSMS generates MOVE clauses using the logical names from the actual backup. For a manual script, first run RESTORE FILELISTONLY; do not guess logical file names. A backup from a newer major SQL engine cannot be restored onto an older major engine.

## 4. Verify tables and sample data

Refresh Databases > ZewailNexus > Tables. Expect 17 dbo tables. Open New Query:

```sql
USE ZewailNexus;
SELECT COUNT(*) AS Projects FROM dbo.ResearchProject;
SELECT COUNT(*) AS Students FROM dbo.StudentProfile;
SELECT COUNT(*) AS Professors FROM dbo.ProfessorProfile;
SELECT COUNT(*) AS Applications FROM dbo.ResearchApplication;
SELECT COUNT(*) AS Accounts FROM dbo.UserAccount;
SELECT TOP (5) Title, ProjectStatus FROM dbo.ResearchProject ORDER BY ProjectID;
```

The untouched seed has 40 projects, 40 students, 40 professors, 120 applications and 80 accounts. The first administrator adds one account; registrations and tests add further rows. Do not expect untouched-seed counts after running the API test suite.

Run 05_Database_Validation.sql. It checks row constraints, trusted constraints, capacity, admission history, same-project milestones, membership intervals, authorship and evaluation chronology. It displays all table counts.

## 5. Open and build the .NET solution

Open Backend/ZewailNexus.sln in Visual Studio, or open the project root folder in VS Code. In a terminal:

```powershell
cd C:\Projects\Zewail_Nexus_Phase_5\Backend
dotnet --version
dotnet restore ZewailNexus.sln
dotnet build ZewailNexus.sln -c Release
```

A .NET 10 SDK is required. NuGet packages are pinned and the API's packages.lock.json records the tested resolution. In constrained Linux runners where parallel build workers cannot communicate, the verified alternative is:

```powershell
dotnet build ZewailNexus.sln -c Release -m:1 -p:UseSharedCompilation=false
```

## 6. Configure the actual database connection

Change the working directory to the API project:

```powershell
cd C:\Projects\Zewail_Nexus_Phase_5\Backend\ZewailNexus.API
```

Choose the connection string matching **your installed instance and authentication mode**. The source appsettings.json has a credential-free Windows Authentication example. User Secrets or the environment override that default.

### Local default SQL Server with Windows Authentication

```powershell
dotnet user-secrets set "ConnectionStrings:ZewailNexus" "Server=localhost;Database=ZewailNexus;Integrated Security=True;Encrypt=True;TrustServerCertificate=True;Connect Timeout=5"
```

### Local SQL Server Express with Windows Authentication

```powershell
dotnet user-secrets set "ConnectionStrings:ZewailNexus" "Server=.\SQLEXPRESS;Database=ZewailNexus;Integrated Security=True;Encrypt=True;TrustServerCertificate=True;Connect Timeout=5"
```

### SQL Server Authentication

Enable Mixed Mode only if you intend to use SQL logins, create the login with a private password, and grant the appropriate database permissions:

```powershell
dotnet user-secrets set "ConnectionStrings:ZewailNexus" "Server=localhost,1433;Database=ZewailNexus;User ID=ZewailNexusApp;Password=<YOUR_PRIVATE_SQL_PASSWORD>;Encrypt=True;TrustServerCertificate=True;Connect Timeout=5"
```

Replace server, port, database, user and password with your actual values. The API does not use a sample hardcoded sa password. The test engine's temporary credentials were generated privately and are not delivered. Linux cannot use a local Windows Integrated Security example without appropriate domain configuration; use your configured SQL authentication or a properly configured organizational authentication method.

### Environment override

From the same terminal that will run the API:

```powershell
$env:ConnectionStrings__ZewailNexus = "Server=localhost;Database=ZewailNexus;Integrated Security=True;Encrypt=True;TrustServerCertificate=True"
```

The double underscore maps to the configuration colon. Do not commit real passwords to appsettings.json. User Secrets are for local development and are stored outside the source project. Do not include local secret files in the ZIP.

## 7. Create the first administrator

The source seed and supplied backup deliberately have no usable hardcoded administrator credentials. Use the **local** bootstrap command once with your own account details:

```powershell
dotnet user-secrets set "Bootstrap:Email" "your-admin@example.edu"
dotnet user-secrets set "Bootstrap:DisplayName" "Your Administrator Name"
dotnet user-secrets set "Bootstrap:Password" "<YOUR_PRIVATE_PASSWORD_OF_AT_LEAST_12_CHARACTERS>"
dotnet run -- --bootstrap-admin
dotnet user-secrets remove "Bootstrap:Password"
```

Only the first administrator can be bootstrapped. If an administrator already exists, the command refuses to create another. Additional administrators are created by an authenticated administrator through POST /api/admin/administrators. Registration accepts Student and Professor only. Newly registered faculty are Inactive until an administrator activates them.

Seed account passwords were salted, encoded and discarded. To demonstrate academic accounts, register your own synthetic Student and Professor accounts through the API. Do not attempt to use the report cover's team identities as login credentials.

## 8. Run the API and test it

From Backend/ZewailNexus.API:

```powershell
dotnet run --launch-profile http
```

Verified local development URL: **http://localhost:5080**.

- Liveness: http://localhost:5080/api/health
- OpenAPI JSON: http://localhost:5080/openapi/v1.json
- Database health: http://localhost:5080/api/health/database (sign-in required)

OpenAPI is exposed in Development only. The React portal is available at the base URL. OpenAPI and Postman provide separate contract-level testing. Import Testing/Postman_Collection.json, or import the live OpenAPI JSON into Postman. Keep automatic cookie handling enabled: the login response sets an HttpOnly session cookie used by subsequent requests. All role-specific actions need a sign-in for the corresponding role.

The https launch profile uses https://localhost:7080, with an additional HTTP listener at port 5080. If needed on Windows, trust the local development certificate:

```powershell
dotnet dev-certs https --trust
dotnet run --launch-profile https
```

If you change launchSettings.json or pass `--urls`, read the terminal's `Now listening on` line to determine the actual local address. Production runs require HTTPS. The published React assets and API share one origin.

### PowerShell example with a session cookie

Replace the credentials with the administrator you bootstrapped:

```powershell
$base = "http://localhost:5080"
$login = @{ email = "your-admin@example.edu"; password = "<YOUR_PRIVATE_ADMIN_PASSWORD>" } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/api/auth/login" -ContentType "application/json" -Body $login -SessionVariable nexusSession
Invoke-RestMethod -Uri "$base/api/health/database" -WebSession $nexusSession
Invoke-RestMethod -Uri "$base/api/catalog/departments" -WebSession $nexusSession
Invoke-RestMethod -Uri "$base/api/reports/summary" -WebSession $nexusSession
```

The session cookie is not a SQL credential. Its identity is checked against the account stored in SQL Server on every authenticated request.

## 9. Verify actual database changes after API calls

The testing guide includes a full Student/Professor/Administrator workflow. After creating a record through Postman, use SSMS only to verify the academic demonstration:

```sql
USE ZewailNexus;
SELECT TOP (5) UserID, DisplayName, Role, AccountStatus
FROM dbo.UserAccount ORDER BY UserID DESC;
SELECT TOP (5) ProjectID, Title, SupervisorUserID, ProjectStatus
FROM dbo.ResearchProject ORDER BY ProjectID DESC;
SELECT TOP (5) * FROM dbo.ResearchApplication ORDER BY ApplicationID DESC;
SELECT TOP (5) * FROM dbo.TeamMembership ORDER BY MembershipID DESC;
```

Application operations must go through the API. SSMS checks are instructor-facing verification, installation and backup actions. Do not expose direct database table editing as a user workflow. Do not include PasswordHash values in screenshots or exported user responses.

## 10. Run the supplied tests

From Backend:

```powershell
dotnet run --project ZewailNexus.Tests -c Release
```

The console test runner executes the C# unit checks and returns a nonzero exit code on failure. The API integration script requires a running API connected to SQL Server and a bootstrapped administrator. From the project root, with Python 3 installed:

```powershell
$env:NEXUS_BASE_URL = "http://localhost:5080"
$env:NEXUS_ADMIN_EMAIL = "your-admin@example.edu"
$env:NEXUS_ADMIN_PASSWORD = "<YOUR_PRIVATE_ADMIN_PASSWORD>"
python .\Testing\run_api_tests.py
```

The suite creates synthetic users/projects with a fresh random suffix and verifies real HTTP and database behavior. It does not delete academic history or drop databases. Use a development copy; test records remain for review. Credentials and cookies are not written to its evidence files. The sample dates assume recruitment before 30 January 2027; for a later demonstration, update the test-created project deadlines to future UTC dates.

Run Testing/Database_Constraint_Tests.sql in SSMS to exercise invalid keys, references, domains, role guards and rollback. Each attempted change is rolled back. Read Testing/Testing_Report.md for actual executed results and documented limits.

## 11. Use a separate runtime SQL principal if desired

Installation, administrator bootstrap and backup are administrative setup tasks. For ordinary runtime operations, create a SQL login named ZewailNexusApp in SSMS with your private password, run the optional 07_Application_Permissions.sql as the database owner, and point the runtime connection string at that principal. It grants data access, not database creation or backup rights. Application roles are checked by the API and are separate from SQL Server principals.

## 12. Create a new real backup

The included backup is already genuine and restore-tested. After your own changes, create a **new** backup rather than renaming a text file to .bak.

In SSMS, right-click ZewailNexus > Tasks > Back Up, choose Full and Copy-only, then a fresh destination writable by the SQL Server service account. Enable checksum verification when available. The delivered 06_Database_Backup.sql uses the instance default backup directory and returns its actual server-side path. It refuses a filename already present in SQL Server backup history; choose a fresh filename for a later backup.

Example, after creating a real server-side directory with suitable service-account permissions:

```sql
BACKUP DATABASE ZewailNexus
TO DISK=N'C:\SQLBackups\Zewail_Nexus_Local_Copy.bak'
WITH COPY_ONLY,CHECKSUM,STATS=10;
RESTORE VERIFYONLY
FROM DISK=N'C:\SQLBackups\Zewail_Nexus_Local_Copy.bak'
WITH CHECKSUM;
```

VERIFYONLY checks backup readability; a restore under a new test database name is the stronger end-to-end check. Restore using the instructions in Section 3. Never overwrite an unrelated database. Include only the intended final backup in your classroom archive.

## 13. Prepare the final classroom package

Confirm the assigned team number and current Fall 2026 naming convention. The older official file shows a Fall 2025 filename pattern and obsolete dates. The package uses the requested fallback filename because the team number was absent. Record the actual vertical contributions of the three team members before the project discussion; no workload percentages were invented. Eng. Basmala Elrouby confirmed the GUI and integrated layers for Phase 4.

## شرح مبسط بالمصري

1. فك ضغط المشروع. نزّل SQL Server 2022 أو أحدث، وSSMS، و.NET 10 SDK. برنامج SSMS لوحده مش بيكون الداتا بيز.
2. افتح SSMS واعمل Connect على الـinstance اللي عندك، مثل `localhost` أو `.\SQLEXPRESS`.
3. اختار طريقة واحدة لتجهيز الداتا: يا إمّا تشغّل `Zewail_Nexus_Complete.sql` بضغط F5، يا إمّا تعمل Restore لملف الـbak الحقيقي الموجود. متعملش الاتنين على نفس الداتا، ومتعملش Drop لأي database فيها شغلك.
4. الـbackup معمول على Linux، فلو SSMS طلب تغيير مسارات ملفات الداتا والـlog اختار مسارات صحيحة على جهازك. جرّب اسم جديد للـdatabase لو فيه واحدة موجودة بالفعل.
5. افتح فولدر Backend في التيرمنال واكتب:

```powershell
dotnet --version
dotnet restore ZewailNexus.sln
dotnet build ZewailNexus.sln -c Release
cd ZewailNexus.API
```

6. ظبّط Connection String حسب اسم الـSQL instance عندك. لو شغال Windows Authentication على Express:

```powershell
dotnet user-secrets set "ConnectionStrings:ZewailNexus" "Server=.\SQLEXPRESS;Database=ZewailNexus;Integrated Security=True;Encrypt=True;TrustServerCertificate=True"
```

7. اعمل أول Admin بالـbootstrap command الموجود فوق باستخدام email وpassword تختارهم أنت. مفيش باسورد موحّد مكتوب في الكود، وحسابات الـseed مش معمول لها باسورد للتجربة. بعد أول Admin، إضافة أي Admin تاني بتكون من الـAPI.
8. شغّل:

```powershell
dotnet run --launch-profile http
```

9. افتح Postman واستورد الـcollection. العنوان المتجرب هو `http://localhost:5080`، وملف OpenAPI على `/openapi/v1.json`. اعمل Login الأول وسيب الـcookies شغالة. سجّل Student وProfessor، وبعدها فعّل حساب Professor من خلال Admin.
10. جرّب إنشاء project وتقديم application وقبول الطالب في team وتكليفه بـtask وتسليم revision وتقييمها. كل ده بيتكتب في SQL Server فعلًا؛ تقدر تتأكد من SSMS.
11. المرحلة الحالية فيها GUI وAPI وSQL Server. افتح localhost:5080 بعد تشغيل المشروع. التقرير والـtests والـbackup الحقيقي موجودين في الحزمة.
12. قبل الرفع على Classroom أكد رقم التيم واسم التسليم، وظبّط الاتصال على جهاز العرض وجربه مرة بنفسك.
