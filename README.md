# Zewail Nexus

Student research management system for Zewail City: one React portal and one ASP.NET Core API serving three roles (student, professor, administrator) over Microsoft SQL Server.

**Live application:** https://zewail-nexus-production.up.railway.app
**Static demo (no backend):** https://yousefmostafa16.github.io/zewail-nexus/

![Student overview](screenshots/10_Student_overview.png)

## What it does

Research at a university is scattered across email threads, spreadsheets and forms nobody can find again. Zewail Nexus puts the whole cycle in one place:

- **Students** browse a research directory, apply to projects, track applications, work through task registers and keep a profile with skills and research interests.
- **Professors** publish projects, review applications, place accepted students into teams, set tasks and leave feedback.
- **Administrators** manage the academic catalog (departments, research areas), the account directory and reporting.

The business rules live in the API, not the screens: project status transitions, capacity and placement limits, one active membership per student, application revisions, a single evaluation per submission, last-administrator protection and catalog reference checks.

## Architecture

```
browser
  |
  |  same origin, cookie session (HttpOnly, 1 hour)
  v
React 19 + TypeScript SPA (Vite)          client/
  |
  |  /api/*  JSON
  v
ASP.NET Core 10 API (controllers -> repositories)   api/ZewailNexus.API
  |
  |  ADO.NET, typed SqlParameters, 88 statements
  v
Microsoft SQL Server 2022 (17 tables)     database/
```

The SPA is built into the API's `wwwroot` and served by the same process, so there is no CORS layer and no second deployment. In development Vite proxies `/api` to `http://localhost:5080`.

## Stack

| Layer | Technology |
|---|---|
| Client | React 19, TypeScript 5.9, Vite 7, Tailwind CSS 4, React Router 7, Recharts, Lucide |
| API | .NET 10, ASP.NET Core, cookie authentication, ADO.NET (`Microsoft.Data.SqlClient` 8.0) |
| Database | Microsoft SQL Server 2022, 17 tables, T-SQL scripts |
| Tests | xUnit-style .NET test project in `api/ZewailNexus.Tests`, plus a Node self-test for the static demo |
| Deployment | Railway (Dockerfile, .NET 10 runtime) and GitHub Pages for the static demo |

## Repository layout

```
client/            React SPA
  src/             screens, routing, session, API client
  demo/            data shim and build config for the static GitHub Pages demo
  public/          logo and wordmark assets
api/               ASP.NET Core solution
  ZewailNexus.API/ controllers, repositories, SQL layer, DTOs, services
  ZewailNexus.Tests/ test project
database/          schema, seed data, application queries, validation, permissions
docs/              API reference, local setup, demo notes
screenshots/       browser captures of every screen
scripts/           PowerShell helpers for Windows (bootstrap administrator, start)
deploy/            Railway project settings
```

## Run locally

Requirements: .NET 10 SDK, Node.js 22 or newer, SQL Server 2022 or newer (Developer or Express edition is enough).

**1. Database.** Run the scripts in `database/` in order against a fresh instance:

| Script | Purpose |
|---|---|
| `01_Create_Database.sql` | creates the `ZewailNexus` database |
| `02_Create_Tables.sql` | 17 tables, keys, constraints, indexes |
| `03_Insert_Sample_Data.sql` | 1,024 rows of synthetic data |
| `04_Application_Queries.sql` | the statements the API runs |
| `05_Database_Validation.sql` | integrity checks |
| `06_Database_Backup.sql` | optional backup |
| `07_Application_Permissions.sql` | optional least-privilege runtime login |

`Zewail_Nexus_Complete.sql` installs everything in one pass. `Sample_Data.json` holds the same seed data for the static demo.

**2. Connection string.** Keep it out of the repository. From `api/ZewailNexus.API`:

```bash
dotnet user-secrets set "ConnectionStrings:ZewailNexus" "Server=localhost,1433;Database=ZewailNexus;User ID=ZewailNexusApp;Password=<YOUR_PASSWORD>;Encrypt=True;TrustServerCertificate=True"
```

Windows authentication works too: `Server=localhost;Database=ZewailNexus;Integrated Security=True;Encrypt=True;TrustServerCertificate=True`.

**3. Build the client and run the API.**

```bash
cd client && npm ci && npm run build      # writes api/ZewailNexus.API/wwwroot
cd ../api && dotnet run --project ZewailNexus.API --launch-profile http
```

Open http://localhost:5080. The OpenAPI document is at `/openapi/v1.json`; `/api/health` reports liveness and `/api/health/database` reports the database behind an authenticated session.

**4. First administrator.** The API bootstraps one from environment variables so no password is ever stored in code:

```bash
Bootstrap__DisplayName="Your name" Bootstrap__Email="you@example.edu" Bootstrap__Password="<12+ characters>" \
  dotnet run --project ZewailNexus.API --launch-profile http -- --bootstrap-admin
```

Students and professors register through the portal; a professor account stays inactive until an administrator activates it. On Windows, `scripts/Bootstrap-Administrator.ps1` and `scripts/Start-Nexus.ps1` wrap the same steps.

## Configuration

Every setting is read from the environment (or `appsettings.json` for local defaults). No credentials are stored in this repository.

| Setting | Purpose |
|---|---|
| `ConnectionStrings__ZewailNexus` | SQL Server connection string, the only secret the app needs |
| `ASPNETCORE_ENVIRONMENT` | `Development` or `Production` |
| `ASPNETCORE_FORWARDEDHEADERS_ENABLED` | `true` behind a reverse proxy or platform router |
| `AllowedHosts` | host names the API answers for |
| `PORT` | port to listen on when the platform assigns one |

`.env.example` lists the names without values.

## Deployment

The live application runs on Railway as a single container built from the `Dockerfile` at the repository root: Node builds the SPA, the .NET SDK publishes the API, and the ASP.NET runtime image serves both. `deploy/railway.json` holds the build and restart policy. Set `ConnectionStrings__ZewailNexus` in the service variables and Railway supplies `PORT`.

## Static demo

GitHub Pages serves files only, so it cannot run the API or SQL Server. `client/demo` keeps the real React application unmodified and replaces the HTTP layer with a shim that answers the same `/api/...` requests from the seed data in the browser. Every screen, route, role and validation message is the real one; writes stay in memory for the session.

```bash
cd client
npm ci
npm run build:demo     # writes client/dist-demo
npm run test:demo      # 119 endpoint checks against the seed data
```

Publish the contents of `client/dist-demo` to the `gh-pages` branch. Demo sign-in accounts and the exact behaviour of the shim are documented in [docs/DEMO.md](docs/DEMO.md).

## Data

All data in this repository is synthetic: names, `example.edu` addresses, project titles and every other row were generated for the course project. There are no real student records, no credentials and no connection strings in the tree.

## License

MIT, see [LICENSE](LICENSE).
