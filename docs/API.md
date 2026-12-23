# API Endpoint Inventory

Development base URL: http://localhost:5080. OpenAPI JSON: /openapi/v1.json. Errors: 400 invalid input; 401 unsigned/invalid session; 403 forbidden; 404 missing/scoped record; 409 business/constraint conflict; 429 authentication rate limit; 503 unavailable database. Ownership checks apply in addition to the role shown.

| Method | Path | Authorized Role | Success | Request DTO |
|---|---|---|---|---|
| GET | /api/me | Authenticated, scoped by ownership | 200 | None |
| PUT | /api/me | Authenticated, scoped by ownership | 204 | ProfileRequest |
| GET | /api/admin/users | Administrator | 200 | None |
| PUT | /api/admin/users/{id} | Administrator | 204 | AdminUserRequest |
| POST | /api/admin/administrators | Administrator | 201 | AdministratorRequest |
| GET | /api/applications | Authenticated, scoped by ownership | 200 | None |
| POST | /api/projects/{id}/applications | Student | 201 | ApplyRequest |
| POST | /api/applications/{id}/withdraw | Student | 204 | None |
| POST | /api/applications/{id}/decision | Professor | 204 | DecisionRequest |
| POST | /api/auth/register | Anonymous | 201 | RegisterRequest |
| POST | /api/auth/login | Anonymous | 200 | LoginRequest |
| POST | /api/auth/logout | Authenticated, scoped by ownership | 204 | None |
| POST | /api/auth/password | Authenticated, scoped by ownership | 200 | ChangePasswordRequest |
| GET | /api/catalog/departments | Public academic catalog for registration | 200 | None |
| POST | /api/catalog/departments | Administrator | 201 | CatalogRequest |
| GET | /api/catalog/areas | Authenticated, scoped by ownership | 200 | None |
| POST | /api/catalog/areas | Administrator | 201 | CatalogRequest |
| PUT | /api/catalog/departments/{id} | Administrator | 204 | CatalogRequest |
| DELETE | /api/catalog/departments/{id} | Administrator | 204 | None |
| PUT | /api/catalog/areas/{id} | Administrator | 204 | CatalogRequest |
| DELETE | /api/catalog/areas/{id} | Administrator | 204 | None |
| POST | /api/projects/{id}/teams | Professor | 201 | TeamRequest |
| POST | /api/teams/{id}/archive | Professor | 204 | None |
| POST | /api/teams/{id}/memberships | Professor | 201 | MembershipRequest |
| DELETE | /api/memberships/{id} | Professor | 204 | None |
| POST | /api/projects/{id}/milestones | Professor | 201 | MilestoneRequest |
| PUT | /api/milestones/{id} | Professor | 204 | MilestoneRequest |
| POST | /api/milestones/{id}/complete | Professor | 204 | None |
| GET | /api/health | Anonymous | 200 | None |
| GET | /api/health/database | Authenticated, scoped by ownership | 200 | None |
| GET | /api/projects | Authenticated, scoped by ownership | 200 | None |
| POST | /api/projects | Professor | 201 | ProjectRequest |
| GET | /api/projects/{id} | Authenticated, scoped by ownership | 200 | None |
| PUT | /api/projects/{id} | Professor | 204 | ProjectRequest |
| POST | /api/projects/{id}/status | Professor | 204 | ProjectStatusRequest |
| POST | /api/projects/{id}/requirements | Professor | 201 | RequirementRequest |
| PUT | /api/projects/{id}/requirements/{requirementId} | Professor | 204 | RequirementRequest |
| DELETE | /api/projects/{id}/requirements/{requirementId} | Professor | 204 | None |
| GET | /api/projects/{id}/workspace | Authenticated, scoped by ownership | 200 | None |
| GET | /api/reports/summary | Authenticated, scoped by ownership | 200 | None |
| GET | /api/reports/projects | Professor / Administrator | 200 | None |
| GET | /api/reports/evaluations | Professor / Administrator | 200 | None |
| PUT | /api/admin/projects/{id}/visibility | Administrator | 204 | VisibilityRequest |
| GET | /api/tasks | Authenticated, scoped by ownership | 200 | None |
| GET | /api/tasks/{id} | Authenticated, scoped by ownership | 200 | None |
| PUT | /api/tasks/{id} | Professor | 204 | TaskRequest |
| POST | /api/projects/{id}/tasks | Professor | 201 | TaskRequest |
| POST | /api/tasks/{id}/status | Professor | 204 | TaskStatusRequest |
| GET | /api/tasks/{id}/submissions | Authenticated, scoped by ownership | 200 | None |
| POST | /api/tasks/{id}/submissions | Student | 201 | SubmissionRequest |
| POST | /api/submissions/{id}/evaluation | Professor | 201 | EvaluationRequest |

## Browser integration

The frontend sends relative /api requests with same-origin session cookies. Browser mutations require the X-Nexus-Request: portal header and matching Origin when supplied. The application checks Sec-Fetch-Site and uses SameSite=Strict, HttpOnly authentication cookies. The public department lookup supports registration; catalog writes require Administrator. Unknown API routes return 404.
