# Local setup

Everything here assumes a machine with the .NET 10 SDK, Node.js 22 or newer, and SQL Server 2022 or newer. Windows, macOS and Linux all work; the PowerShell helpers in `scripts/` are Windows only.

## 1. SQL Server

Any edition works, including Developer and Express. Create the database with the scripts in `database/`, in this order:

```
01_Create_Database.sql
02_Create_Tables.sql
03_Insert_Sample_Data.sql
```

`Zewail_Nexus_Complete.sql` does the same in a single batch. The remaining scripts are for reference and operations:

- `04_Application_Queries.sql` lists the statements the API executes.
- `05_Database_Validation.sql` checks row counts, keys and constraint coverage.
- `06_Database_Backup.sql` takes a backup.
- `07_Application_Permissions.sql` creates a least-privilege role for a dedicated runtime login. Create the login yourself first; the script refuses to run without it and never contains a password.

One collation note: `UserAccount.UniversityEmail` is declared with `Latin1_General_100_CI_AS`. If your server runs `SQL_Latin1_General_CP1_CI_AS`, email comparisons between the two collations raise SQL error 446. Either create the database with the matching collation, or alter that column to the server collation and recreate the unique constraint and check constraint on it.

## 2. Connection string

Keep it in user secrets, never in the repository:

```bash
cd api/ZewailNexus.API
dotnet user-secrets init
dotnet user-secrets set "ConnectionStrings:ZewailNexus" "Server=localhost,1433;Database=ZewailNexus;User ID=ZewailNexusApp;Password=<YOUR_PASSWORD>;Encrypt=True;TrustServerCertificate=True;MultipleActiveResultSets=True"
```

Windows authentication instead:

```
Server=localhost;Database=ZewailNexus;Integrated Security=True;Encrypt=True;TrustServerCertificate=True
```

`appsettings.json` ships a localhost Integrated Security default, which is why the app runs out of the box on a Windows developer machine and needs the setting above anywhere else.

## 3. Build the client

```bash
cd client
npm ci
npm run build
```

The Vite build writes into `api/ZewailNexus.API/wwwroot`, which is what the API serves. For UI work use `npm run dev` instead: Vite serves on http://localhost:5173 and proxies `/api` to the API on port 5080.

## 4. Run the API

```bash
cd api
dotnet restore ZewailNexus.sln
dotnet run --project ZewailNexus.API --launch-profile http
```

http://localhost:5080 serves the SPA and the API together. Useful endpoints:

| Endpoint | Meaning |
|---|---|
| `/api/health` | liveness, no authentication |
| `/api/health/database` | database name, engine version, table count (authenticated) |
| `/openapi/v1.json` | OpenAPI document |
| `/api/me` | the signed-in account and profile |

## 5. First administrator

```bash
Bootstrap__DisplayName="Your name" Bootstrap__Email="you@example.edu" Bootstrap__Password="<12+ characters>" \
  dotnet run --project ZewailNexus.API --launch-profile http -- --bootstrap-admin
```

The bootstrap path only creates the first administrator; afterwards administrators are created from the portal. Students and professors register themselves. A professor account is created inactive and an administrator activates it from the account directory.

On Windows:

```powershell
./scripts/Bootstrap-Administrator.ps1
./scripts/Start-Nexus.ps1              # add -RebuildClient to rebuild the SPA first
```

## 6. Tests

```bash
cd api && dotnet test ZewailNexus.sln
cd client && npm run test:demo        # static demo, 119 endpoint checks in Node
```

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `/api/auth/login` answers 503 "Database unavailable" | the API cannot log in to SQL Server: check the connection string, that the login exists, and that TCP/IP is enabled on the instance |
| SQL error 446 | collation mismatch, see the note in step 1 |
| Pages load but every request 401 | the session cookie was issued for another host or the session expired; sign in again |
| The portal shows the API's JSON instead of the SPA | the client was never built; run `npm run build` in `client/` |
