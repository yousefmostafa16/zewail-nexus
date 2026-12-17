# Live demo on GitHub Pages

**https://yousefmostafa16.github.io/zewail-nexus/**

The original project is a three-tier application: React + TypeScript frontend, ASP.NET Core API, SQL Server database. GitHub Pages serves static files only, so it cannot run the API or the database. The demo published there is the **same React application, unmodified**, running against the project's own seed data in the browser instead of the API.

## Demo accounts

| Role | Email | Password |
|---|---|---|
| Student | `student1@example.edu` | `NexusDemo2026` |
| Professor | `professor41@example.edu` | `NexusDemo2026` |
| Administrator | `admin@example.edu` | `NexusDemo2026` |

The sign-in screen lists the same accounts as one-click buttons. Every seeded account in `Database/Sample_Data.json` accepts that password in the demo; accounts you register keep the password you choose. Nothing is persisted: a reload restores the seed.

## What is real and what is simulated

Real, unchanged application code: every screen, route, role-based navigation, form, table, chart, filter, pager and the whole layout. The data is the project's 1,024-row seed dataset.

Simulated: the HTTP layer. `Frontend/demo/shim/api.ts` answers the same `/api/...` requests the app already makes, reproducing the API's response shapes, role scoping, validation messages and lifecycle rules (project status transitions, capacity and placement checks, one-active-membership rule, submission revisions, single evaluation per version, last-administrator protection, catalog reference checks). Writes stay in memory for the session.

Differences from the deployed system:

- Session cookies, rate limiting, password hashing and the SQL transaction guarantees are not reproduced. Sign-in checks a fixed demo password instead of the stored `PasswordHash`.
- Data resets on reload, and each browser tab has its own copy.
- `GET /api/health` reports the static demo instead of SQL Server connectivity.

## Rebuilding the site

```bash
cd Frontend
npm install
npm run build:demo     # writes Frontend/dist-demo
npm run test:demo      # 119 endpoint checks against the seed data, in Node
```

`npm run build` (the original build, into `Backend/ZewailNexus.API/wwwroot`) is unchanged and still produces the real application bundle.

Publishing: the contents of `Frontend/dist-demo` are pushed to the `gh-pages` branch, and GitHub Pages serves that branch. Deep links work through the standard `404.html` redirect, because Pages has no server-side rewrites.

## Layout

| Path | Purpose |
|---|---|
| `Frontend/demo/index.html` | Page shell, restores deep links forwarded by `404.html` |
| `Frontend/demo/main.tsx` | Installs the data layer, then loads the original `src/main.tsx` |
| `Frontend/demo/shim/data.ts` | Loads `Database/Sample_Data.json` and seeds the demo administrator |
| `Frontend/demo/shim/api.ts` | The `/api/...` implementation |
| `Frontend/demo/shim/install.ts` | `fetch` interceptor, demo banner and sign-in helper |
| `Frontend/demo/vite.config.ts` | Separate build (base path, asset paths, router basename) |
| `Frontend/demo/selftest.mjs` | Node test suite for the data layer |
| `Frontend/demo/postbuild.mjs` | Writes `404.html` and `.nojekyll` |

No file under `Frontend/src`, `Backend` or `Database` was modified for the demo.
