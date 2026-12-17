# Zewail Nexus · Phase 5

Start with [Phase_5.md](Phase_5.md) for the interface changes, limitations and verification record. [Gallery](Gallery.html) shows all 21 current screenshots. The Phase 4 report and older test evidence remain available for reference.

**Live demo (GitHub Pages):** https://yousefmostafa16.github.io/zewail-nexus/ - the same React app running on the project's seed data, because Pages cannot host the API or SQL Server. Demo accounts and rebuild steps: [DEMO.md](DEMO.md).

## Student Research Management System · CSAI 202 · Fall 2026

The three role-specific research portals share the same ASP.NET Core application. React and TypeScript send cookie-authenticated requests to the API. ADO.NET binds typed SQL parameters and executes the 88 statements against Microsoft SQL Server. The schema includes 17 tables and 101 columns. The initial backup contains 1,024 synthetic rows. All 27 approved functions are mapped in Documentation/Requirements_Traceability.md.

### Run locally

1. Extract the ZIP. In SSMS restore Database/Zewail_Nexus.bak or run Database/Zewail_Nexus_Complete.sql on a fresh SQL Server 2022+ instance.
2. From Backend/ZewailNexus.API configure ConnectionStrings:ZewailNexus with .NET User Secrets. Setup_Guide.md contains Windows and SQL authentication examples.
3. From the project root run `./Scripts/Bootstrap-Administrator.ps1` once, then `./Scripts/Start-Nexus.ps1`. Open http://localhost:5080. The built GUI is supplied in Backend/ZewailNexus.API/wwwroot. For source rebuilds use the -RebuildClient switch with Node.js 24 and npm.
4. Create Student and Professor demonstration accounts through registration. Activate the professor through Accounts. Use separate browser profiles for each role.

### Contents

| Directory | Contents |
|---|---|
| Frontend | React, TypeScript, Vite, Tailwind, React Router, Lucide, Recharts, original logo and dependency lockfile |
| Backend | .NET 10 solution, ADO.NET repositories, 51 API operations, test project, same-origin browser assets |
| Database | Creation, synthetic data, complete installer, actual application SQL, validation, permissions and genuine backup |
| Documentation | Updated report and editable source, academic inputs, API inventory, query mapping, traceability, setup/demo PDF |
| Screenshots | Genuine browser evidence from the SQL-backed portals |
| Testing | API, database and browser tests, current Phase_5 evidence and earlier Phase 4 evidence |
| Scripts | PowerShell bootstrap and startup commands |

### Academic team

A three-student CSAI 202 team. Team names and student IDs are not published here; the cover pages of the academic PDFs are redacted for the same reason.

The logo identifies the academic context. This is a student course project. Local SQL credentials, demonstration account passwords and session cookies are external to this archive. See Submission_Checklist.md for Moodle packaging and local rehearsal.
