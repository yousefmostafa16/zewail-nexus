# Deployment

The live application runs on Railway as a single container built from the `Dockerfile` at the repository root.

1. Create a project and a service from this repository.
2. Set the service variables: `ConnectionStrings__ZewailNexus` (required), `AllowedHosts`, and `ASPNETCORE_ENVIRONMENT=Production`. Railway sets `PORT` itself.
3. `deploy/railway.json` selects the Dockerfile builder and the restart policy; the platform generates the public domain.

The container listens on `$PORT`, serves the SPA from `wwwroot` and answers `/api/*` from the same origin, so no proxy or CORS configuration is needed.
