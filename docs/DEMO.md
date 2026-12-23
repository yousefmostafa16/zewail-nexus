# Static demo on GitHub Pages

**https://yousefmostafa16.github.io/zewail-nexus/**

The project is a three-tier application: React and TypeScript in the browser, an ASP.NET Core API, and SQL Server. GitHub Pages serves static files only, so it cannot run the API or the database. The demo published there is the same React application, unmodified, running against the project's own seed data in the browser instead of the API.

## Demo accounts

| Role | Email | Password |
|---|---|---|
| Student | `student1@example.edu` | `NexusDemo2026` |
| Professor | `professor41@example.edu` | `NexusDemo2026` |
| Administrator | `admin@example.edu` | `NexusDemo2026` |

The sign-in screen lists the same accounts as one-click buttons. Every seeded account in `database/Sample_Data.json` accepts that password in the demo; accounts you register keep the password you choose. Nothing is persisted: a reload restores the seed.

## What is real and what is simulated

Real, unchanged application code: every screen, route, role-based navigation, form, table, chart, filter, pager and the whole layout. The data is the project's 1,024-row seed dataset.

Simulated: the HTTP layer. `client/demo/shim/api.ts` answers the same `/api/...` requests the app already makes, reproducing the API's response shapes, role scoping, validation messages and lifecycle rules (project status transitions, capacity and placement checks, one-active-membership rule, submission revisions, single evaluation per version, last-administrator protection, catalog reference checks). Writes stay in memory for the session.

Differences from the deployed system:

- Session cookies, rate limiting, password hashing and the SQL transaction guarantees are not reproduced. Sign-in checks a fixed demo password instead of the stored `PasswordHash`.
- Data resets on reload, and each browser tab has its own copy.
- `GET /api/health` reports the static demo instead of SQL Server connectivity.

## Rebuilding the site

```bash
cd client
npm ci
npm run build:demo     # writes client/dist-demo
npm run test:demo      # 119 endpoint checks against the seed data, in Node
```

`npm run build` (the real build, into `api/ZewailNexus.API/wwwroot`) is unchanged and still produces the application bundle the API serves.

Publishing: the contents of `client/dist-demo` go to the `gh-pages` branch, and GitHub Pages serves that branch. Deep links work through the `404.html` redirect written by `client/demo/postbuild.mjs`, because Pages has no server-side rewrites.
