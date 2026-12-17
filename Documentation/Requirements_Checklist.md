# Requirements Coverage Checklist

## Source review and precedence

All pages of four supplied documents were reviewed: official requirements (12 physical pages), project proposal (7), Phase 2 final ER report (31), and schema report (22). Entity drawings and relationship plates were visually inspected. The proposal’s alternative Campus SkillX and LabSync ideas are out of scope. The final ER is the approved conceptual baseline; the schema is the physical baseline.

The supplied official file uses an earlier semester timetable. The approved project covers specify Fall 2026. Eng. Basmala Elrouby confirmed a working GUI, application logic, integrated layers, a populated database and the application's SQL queries. The team number and individual workload are unspecified.

The proposal starts with 15 entities. The schema maps its two multivalued student attributes to StudentSkill and StudentResearchInterest, yielding 17 physical tables. This is approved normalization, not added functionality. Administrator is a UserAccount role without an AdministratorProfile. ProjectEvaluation assesses a single submitted version, not a separate project-level grade. Submission authorship is derived through the assigned membership; no duplicate submitter FK was introduced.

## Approved functionality coverage

Source: Project Proposal, section 3, physical pages 3-4. All listed operations execute actual SQL Server statements. DTO ownership identifiers are derived from authenticated claims where applicable.

| ID | Role | Approved functionality | API operation(s) | Query IDs | Representative test evidence |
|---|---|---|---|---|---|
| S01 | Student | Register, login, logout, password | POST /api/auth/register; /login; /logout; /password | Q001-Q006 | API015, API020, API087-API092 |
| S02 | Student | Academic profile, skills, interests | GET/PUT /api/me | Q007-Q017 | API022-API023 |
| S03 | Student | Search by area, department, criteria | GET /api/projects | Q031 | API033-API034 |
| S04 | Student | Details, vacancies and deadline | GET /api/projects/{id} | Q031-Q033, Q042 | API027, API033 |
| S05 | Student | Submit application | POST /api/projects/{id}/applications | Q034, Q049 | API039-API040 |
| S06 | Student | Track decision, withdraw pending | GET /api/applications; POST /api/applications/{id}/withdraw | Q048, Q050-Q053 | API036-API037, API078 |
| S07 | Student | Memberships, team roster, milestones | GET /api/projects/{id}/workspace | Q055, Q058, Q068 | API043 |
| S08 | Student | Assigned tasks and progress | GET /api/tasks; GET /api/tasks/{id} | Q073-Q074 | API049-API050 |
| S09 | Student | Submit versions, read evaluation | POST/GET /api/tasks/{id}/submissions | Q078-Q082 | API051-API058 |
| P01 | Professor | Registration and secure account lifecycle | POST /api/auth/register; /login; /logout; /password | Q001-Q006 | API016-API019, API087-API092 |
| P02 | Professor | Publish and edit opportunities | POST /api/projects; PUT /api/projects/{id}; POST /api/projects/{id}/status | Q034-Q038, Q042-Q046 | API025-API028, API032 |
| P03 | Professor | Areas, skills and eligibility requirements | Project areaIds; POST/PUT/DELETE project requirements | Q032-Q041 | API028-API031 |
| P04 | Professor | Review/filter incoming applications | GET /api/applications?projectId=...&status=Pending | Q048 | API039-API044, API085 |
| P05 | Professor | Accept/reject pending applicants | POST /api/applications/{id}/decision | Q034, Q042, Q050-Q053, Q060 | API041-API044, API077-API078 |
| P06 | Professor | Teams, accepted placement and rejoining | POST project teams; POST team memberships; DELETE memberships; POST team archive | Q054-Q067 | API038, API059-API063, API073 |
| P07 | Professor | Milestones and assigned tasks | POST project milestones/tasks; PUT milestone/task; status/complete operations | Q068-Q077 | API045-API048, API053, API064-API065 |
| P08 | Professor | Review versions and provide evaluation | GET task submissions; POST submission evaluation | Q078, Q081-Q082 | API055-API058 |
| P09 | Professor | Monitor completion and participation | GET /api/reports/projects; /evaluations; /summary | Q083-Q084 | API066-API067, API079-API080 |
| A01 | Administrator | Login, logout, password | POST /api/auth/login; /logout; /password | Q001-Q006 | API004, API087-API092 |
| A02 | Administrator | Manage Active/Inactive/Restricted accounts | GET /api/admin/users; PUT /api/admin/users/{id} | Q018-Q021, Q088 | API018, API075-API076, API084-API085 |
| A03 | Administrator | Authorized compatible role changes | PUT /api/admin/users/{id} | Q004-Q005, Q019-Q021 | API074, API082-API083 |
| A04 | Administrator | Maintain departments and research areas | GET/POST/PUT/DELETE /api/catalog/departments and /areas | Q023-Q030 | API007-API014 |
| A05 | Administrator | Review/moderate project visibility | GET /api/projects; PUT /api/admin/projects/{id}/visibility | Q031, Q047 | API070-API072 |
| A06 | Administrator | Monitor applications/project activity | GET /api/applications; GET project workspace | Q048, Q055, Q058, Q068 | API068, API085 |
| A07 | Administrator | Institution statistics | GET /api/reports/summary | Q085 | API068 |
| A08 | Administrator | Projects, users, completion reports | GET /api/reports/projects; /evaluations; /summary | Q083-Q085 | API066-API068 |
| A09 | Administrator | Create additional administrators | POST /api/admin/administrators | Q003, Q022, Q088 | API081 |

## Integrity rules from the final ER

| Rule | Implementation | Executed verification |
|---|---|---|
| C01 Identity/specialization | Inherited-key profiles, 3 role triggers, account/profile transaction | DB006; registration and compatible-role HTTP tests |
| C02 Affiliation/ownership | NOT NULL FKs; immutable project supervisor through API | FK and cross-professor forbidden tests |
| C03 Unique associations | 17 PKs and 13 unique constraints; interval IDs retained | DB001/002/008/010 |
| C04 Publication/eligibility | Future deadline, areas, positive capacity, Open/Visible, Active student; supervisor confirms textual criteria | Publication/application/hidden-listing tests |
| C05 Atomic acceptance | Supervisor decision and initial placement share one transaction and millisecond timestamp | Acceptance, capacity conflict, post-API validation |
| C06 Membership history | Intervals close without deletion; no active project overlap; rejoin new ID | Departure/rejoin/original-assignee tests |
| C07 Seat concurrency | Serializable project lock, all-team occupancy check, capacity floor | Parallel last-seat test: one 204, one 409 |
| C08 Task consistency | Same-team composite FK; same-project milestone; frozen submitted assignment | DB007; task assignment/reassignment tests |
| C09 Versioned submissions | Assigned active interval only; immutable sequential versions | Concurrent revisions 1,2,3 and departed-assignee denial |
| C10 Evaluation authority | Supervisor only; unique SubmissionID; chronology | Evaluation duplicate/cross-owner tests |
| C11 Domains/chronology | 23 CHECKs plus decimal DTO range and transaction checks | DB004/005/009; invalid decimal tests |
| C12 History/lifecycle | Deactivate/hide/archive; no unsafe hard-delete endpoints; password hashes | Session revocation, archive, terminal lifecycle tests |
| C13 Derived reports | Available seats, latest version, aggregates and ratios computed in SQL | All reporting endpoints and SQL post-validation |

## Technical coverage

| Requirement | Deliverable | Status |
|---|---|---|
| SQL Server, T-SQL, ADO.NET | Database scripts; SqlStore; connection factory | Implemented and executed on actual SQL Server 2022 |
| C# ASP.NET Core supported LTS | Backend, .NET 10 LTS, locked NuGet dependencies | Restore/build passed |
| Parameterized SELECT/INSERT/UPDATE/DELETE | 88 mapped SQL strings and repositories | Real HTTP CRUD passed |
| JOIN/filter/order/group/HAVING/aggregates/subqueries | Q031, Q048, Q073, Q078, Q083-Q086 | Executed by the API |
| RIGHT JOIN where justified | Not needed; LEFT JOIN preserves optional evaluation and report rows | Omitted intentionally; no artificial example |
| Transactions and input validation | Serializable DbSession; DTOs and BusinessRules | 20 C# + 95 HTTP + 11 SQL constraint tests passed |
| Authentication/authorization | Cookie identity, SQL revalidation, 3 approved roles | Executed; single-instance session limitation disclosed |
| Backup/restore | Zewail_Nexus.bak; backup script and setup guide | Checksum verified and restored to a new database |
| API-level testing | OpenAPI, all-operation Postman collection, Python tests | 51 operations reached by live HTTP |
| Academic report | PDF and editable DOCX, GUI screenshots and 6 earlier API captures | Rendered and reviewed during packaging |
| Final project archive | Zewail_Nexus_Phase_4_Final.zip | Final archive CRC and required-file checks performed on the packaged release |
| Instructor current scope | Three role portals in Frontend and published assets | Chromium lifecycle with a restored SQL Server database |

## Documented technical decisions

Database collation is explicitly Latin1_General_100_CI_AS to match the approved email comparison and avoid the observed DBCC mixed-collation issue. All 101 approved columns are retained. Five nonunique supporting indexes were added without changing entities or relationships. Role/profile coverage and temporal/cross-row rules are enforced by the controlled application transaction plus validation SQL, as specified in the schema; direct unrestricted database DML can bypass some application rules.

Professor registration creates an Inactive account requiring administrator activation. Seed passwords are random, salted and discarded. The first administrator is provisioned locally with private credentials; further administrators require authenticated API access. Textual eligibility remains a supervisor decision. Linked documents are stored as URIs; a file-storage service is outside the approved schema. Project supervision is fixed for its entire API lifecycle, a conservative strengthening of the source rule that freezes it after decisions or submitted work.

Windows SSMS installation and the local presentation machine must still be configured and rehearsed by the team. This does not negate the SQL Server execution performed here. No load-test, penetration-test or production identity certification is claimed.
