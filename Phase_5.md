# Zewail Nexus · Phase 5 interface release

17 December 2026 | CSAI 202 | Student Research Management System

## Start the demo

Extract the entire package. Use .NET 10 and SQL Server 2022 or a compatible newer version. Keep an existing working database and user secrets. On a fresh machine, restore Database/Zewail_Nexus.bak or run Database/Zewail_Nexus_Complete.sql once. Configure ConnectionStrings:ZewailNexus in the API project's user secrets as shown in Setup_Guide.md. From the extracted root in Windows PowerShell, run the first command only if you need the initial administrator.

```powershell
.\Scripts\Bootstrap-Administrator.ps1
.\Scripts\Start-Nexus.ps1
```

Open http://localhost:5080. The compiled client is already included. To rebuild from source with Node 24, use the -RebuildClient switch or run npm ci and npm run build in Frontend. Vite writes to Backend/ZewailNexus.API/wwwroot. No new runtime packages or external visual services are required.

## What's changed

- The original institutional logo is preserved. Three self-contained SVG files embed its PNG, map white to transparent using the red channel, and apply a solid foreground. The seal serves as the favicon and compact navigation mark. These are raster-backed SVGs.
- Sign-in and registration share the navy research wave, a role selector on registration, password visibility controls and inline validation. A responsive sidebar, mobile drawer, account dropdown, profile layout and page footer support all three roles.
- The dashboard retains the original summary and project calls. It animates integer totals and Recharts bars, with a static final state when reduced motion is enabled. Metric icons identify each category.
- Common styles cover project cards, filters, status tags, tables, forms, profiles, dialogs, errors, empty results, loading and success messages. At 640 px and below, each table row displays its own field labels.
- Shared motion includes a memoized SVG, count-up component, reduced-motion hook, navigation indicators, card stagger, scroll entry on supporting browsers, dialog and toast transitions. Native select menus retain platform behavior.
- See Changes.md for the file inventory. Gallery.html opens offline. Screenshots contains full-size PNG files. Existing PDF reports, previous test records and academic sources are historical.

## Evidence from this build

| Check | Result |
| --- | --- |
| SQL Server 2022 Developer, isolated local instance | Complete SQL installer passed validation for 17 tables, 101 columns, 1,024 initial rows |
| Frontend | npm ci, TypeScript and Vite production build passed |
| Backend | .NET 10 Release solution build passed with two NU1903 warnings for the same dependency |
| Executable unit suite | 20 of 20 passed |
| HTTP integration | 95 of 95 passed against SQL Server, including CRUD, role checks, validation, conflicts and rollback |
| Chromium lifecycle | 21 of 21 groups passed across Student, Professor and Administrator. No unexpected console errors |
| Interface checks | 10 views at 320, 390, 768, 820, 1024 and 1366 CSS pixels with no document overflow |
| Additional checks | Final dashboard totals matched the administrator summary response. Bar count, active wave, reduced motion, password toggle, navigation modes, modal Escape, error recovery and loading passed |

See Testing/Phase_5 for current logs. The browser tests used the integrated production frontend on the local Development API. Screenshots contain synthetic test accounts and real data read after test writes. Counts differ across captures as tests created additional records. The shipped database and backup remain unchanged.

To repeat on an isolated test database, set NEXUS_ADMIN_EMAIL and NEXUS_ADMIN_PASSWORD for the local administrator. Install Python Playwright with Chromium. Run Testing/run_api_tests.py, Testing/browser_lifecycle.py and Testing/interface_checks.py against localhost port 5080. The first two write synthetic records. The scripts also refresh screenshots and evidence in their original output folders. Archive any evidence you need before rerunning.

## Limits and follow-up

- Chromium on Linux was tested at simulated viewport sizes. The Windows PowerShell launchers, physical mobile devices, other browsers, HTTPS deployment and the binary backup restore were not tested in this run. Rehearse on the presentation PC. No demo credentials are included.
- NuGet reported NU1903 for the existing Microsoft.Bcl.Cryptography 10.0.15 dependency in both projects. Review the advisory in Testing/Phase_5/Backend_build.txt and plan a separate dependency update before public deployment. The existing lockfiles are unchanged.
- The original light interface and dark brand surfaces are supported. The project has no separate theme switcher. No Phase 5 submission rubric was supplied, and the preserved Phase 4 report contains earlier screenshots.
