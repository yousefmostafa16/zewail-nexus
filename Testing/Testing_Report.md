# Testing report

## Integrated release • 10 December 2026

The final portal was exercised through Chromium against ASP.NET Core and a restored SQL Server 2022 database. The application served the compiled React assets on the same origin. Browser sessions and private credentials were separate for each role. The JSON records include observed requests and status codes. Expected sign-in, validation and authorization rejections are included.

| Test ID | Tested feature | Expected | Actual result | Status | Identified issue / applied fix |
|---|---|---|---|---|---|
| REL01 | Locked backend and client builds | Compile | .NET build with zero warnings/errors; strict TypeScript and Vite production build succeeded | PASS | Corrected handling of 204 results in the typed client |
| REL02 | Exact database preservation | Baseline counts and SQL match | 17 tables, 101 columns, 1,024 seed rows; 88 SQL constants match the catalog; 51 OpenAPI operations and 27 approved functions | PASS | Database files compared with the recovered archive |
| REL03 | Restore and integrity | Genuine baseline restores cleanly | Checksum verification, isolated restore, DBCC CHECKDB and per-table row counts succeeded | PASS | Original backup retained byte for byte |
| REL04 | Existing regression suites | Pass baseline assertions | 95 HTTP, 20 C# and 11 SQL constraint cases passed | PASS | Original evidence retained under Evidence |
| REL05 | Same-origin and dev-proxy sessions | SQL-backed dashboard through both origins | Same-origin browser lifecycle and separate Vite login/SQL summary passed | PASS | Set changeOrigin to false in the Vite proxy to preserve the browser host during origin checks |
| REL06 | Research lifecycle | Accepted membership, two revisions and accurate review | Direct SQL join returned two rows, revision 2 Approved with score 94.00; revision 1 had no evaluation | PASS | The moderation test explicitly reopened recruitment after a Hide/Visible cycle as required by Q047 |
| REL07 | Report and archive | Readable report and valid files | See final document and archive checks | Static/file QA | Confirm Moodle slots and any team filename convention locally |
| LOCAL01 | Presentation computer | Windows/SSMS and local startup | Windows host, interactive PowerShell and SSMS were not available in this Linux run | Local execution | Follow Setup_Guide.md and rehearse with private accounts |

### Browser checks

| ID | Scenario and expected observable outcome | Actual | Status |
|---|---|---|---|
| GUI01 | Required login fields block an empty request | Observed in live Chromium with SQL Server | PASS |
| GUI02 | Student and professor register; inactive professor sign-in is denied | Observed in live Chromium with SQL Server | PASS |
| GUI03 | Administrator activates professor and refreshes account directory | Observed in live Chromium with SQL Server | PASS |
| GUI04 | Professor creates and publishes a classified project with an eligibility criterion and team | Observed in live Chromium with SQL Server | PASS |
| GUI05 | Student finds opportunity and submits application | Observed in live Chromium with SQL Server | PASS |
| GUI06 | Acceptance atomically creates student membership visible to the student | Observed in live Chromium with SQL Server | PASS |
| GUI07 | Professor creates milestone and assigns its task to the accepted student | Observed in live Chromium with SQL Server | PASS |
| GUI08 | Student submits two immutable task versions | Observed in live Chromium with SQL Server | PASS |
| GUI09 | Professor evaluates revision 2; student reloads persisted feedback | Observed in live Chromium with SQL Server | PASS |
| GUI10 | Administrator reads resulting project participation and evaluation aggregates | Observed in live Chromium with SQL Server | PASS |
| GUI11 | Academic profile, skill list and research interests are persisted through the editor | Observed in live Chromium with SQL Server | PASS |
| GUI12 | Admin creates, edits and deletes an unused catalog entry | Observed in live Chromium with SQL Server | PASS |
| GUI13 | Administrator moderates visibility and professor updates the project brief | Observed in live Chromium with SQL Server | PASS |
| GUI14 | Admin creates a second administrator and assigns a compatible academic role | Observed in live Chromium with SQL Server | PASS |
| GUI15 | Professor reads own project progress and evaluation report | Observed in live Chromium with SQL Server | PASS |
| GUI16 | Pending application withdrawal, password rotation, fresh login and explicit logout | Observed in live Chromium with SQL Server | PASS |
| GUI17 | Student role route and API reject admin access; unmarked browser write rejected | Observed in live Chromium with SQL Server | PASS |
| GUI18 | Mobile navigation and application table at 390 pixels | Observed in live Chromium with SQL Server | PASS |
| GUI19 | Tablet profile layout at 820 pixels | Observed in live Chromium with SQL Server | PASS |
| GUI20 | Expired session returns to sign-in | Observed in live Chromium with SQL Server | PASS |
| GUI21 | No unhandled JavaScript or unexpected console errors | Observed in live Chromium with SQL Server | PASS |

The browser test uses a 1440 × 950 desktop, an 820 × 1050 tablet viewport and a 390 × 844 phone viewport. No unhandled JavaScript error or unexpected console error was recorded. Backend regression coverage includes additional negative, conflicting and concurrent operations beyond the representative browser paths. Other browsers, physical devices and production TLS deployment remain local checks.

### Reproduce the browser suite

Use a disposable restored database. Build the frontend, start the API and set NEXUS_BASE_URL, NEXUS_ADMIN_EMAIL and NEXUS_ADMIN_PASSWORD privately in the test shell. From the project root run `python -m pip install playwright`, `python -m playwright install chromium` and `python Testing/browser_lifecycle.py`. The script writes synthetic research records, screenshots and a JSON test log. Run from a separate extracted copy if retaining the submitted evidence. The original API regression fixture uses fixed Spring 2027 project dates; future reproductions require future fixture dates.

## Baseline implementation evidence • 7 December 2026

Execution date: 7 December 2026. Results below were obtained from the supplied source against an actual native Microsoft SQL Server 2022 Developer engine, not another DBMS or mock repository. The test host was temporary Linux; user-facing setup targets a normal local SQL Server/SSMS installation.

## Executed environment and summary

| Item | Observed result | Evidence |
|---|---|---|
| SQL Server | 2022, engine 16.0.4315.2, database ZewailNexus | Database health screenshot and HTTP transcript |
| .NET | SDK 10.0.404; runtime 10.0.15; target net10.0 LTS | Build.txt and project files |
| NuGet restore and build | Succeeded; 0 warnings; 0 errors | Build.txt; packages.lock.json |
| C# unit checks | 20 PASS, 0 FAIL | Unit_Tests.json/.txt |
| Database constraint/rollback fixtures | 11 PASS, 0 FAIL | Database_Constraint_Tests.txt |
| HTTP integration suite | 95 PASS, 0 FAIL | API_Tests.json and API_Transcript.json |
| API route coverage | 51 of 51 operation routes observed | Endpoint_Coverage.json |
| Unavailable SQL Server response | ERR001 PASS: sanitized HTTP 503 | Unavailable_Database.json |
| Initial install and seed | 17 tables, 101 columns, 25 FKs, 23 CHECKs; 1,024 rows | Database_Install.txt |
| Cross-table validation | 12 semantic assertions plus DBCC/trust checks passed before and after API tests | Database_Install.txt; Database_After_API_Tests.txt |
| Actual full database backup | COPY_ONLY and CHECKSUM; VERIFYONLY succeeded | Database_Backup.txt; Database/Zewail_Nexus.bak |
| Restore test | New destination ZewailNexus_RestoreTest; 80 accounts, 40 projects, 120 applications; CHECKDB passed | Database_Restore_Test.txt; Backup_File_List.txt |

The .bak was captured before administrator bootstrap and test-generated records. Its pristine seed is intentionally different from the later API test database shown in screenshots. Seed login passwords were discarded. The test harness used private generated credentials outside the deliverable; evidence excludes passwords, cookies and connection strings.

The test console is a small executable assertion runner, not a dotnet test adapter. Run it using dotnet run --project ZewailNexus.Tests -c Release. The Python suite sends real HTTP requests and persists response transcripts. It leaves identifiable synthetic QA history in the development database; it does not drop or reset a database.

## Database test cases

| Test ID | Tested feature | Expected result | Actual result | Status | Identified issues | Applied fixes |
|---|---|---|---|---|---|---|
| DB001 | PK uniqueness | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB002 | Email uniqueness | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB003 | Foreign key integrity | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB004 | CGPA CHECK domain | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB005 | Account status domain | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB006 | Profile role guard | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB007 | Same-team composite reference | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB008 | Application pair uniqueness | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB009 | Positive revision number | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB010 | One evaluation per version | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |
| DB011 | Failed transaction leaves no team | Constraint rejection or rollback | Expected rejection and rollback observed | PASS | None remaining | See SQL fixture |

## C# test cases

| Test ID | Tested feature | Expected result | Actual result | Status | Identified issues | Applied fixes |
|---|---|---|---|---|---|---|
| UNIT001 | Draft may open | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT002 | Closed recruitment may reopen | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT003 | In-progress project may complete | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT004 | Terminal project cannot reopen | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT005 | Open project cannot jump directly to Completed | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT006 | Capacity must cover occupancy | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT007 | Valid capacity is accepted | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT008 | Password length is validated | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT009 | Skill values are trimmed and deduplicated | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT010 | Empty profile set is permitted | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT011 | Overlong skill values are rejected | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT012 | Non-HTTP artifact schemes are rejected | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT013 | HTTPS artifact URLs are accepted | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT014 | Default timestamps are rejected | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT015 | Terminal projects reject mutable research work | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT016 | Integer parameters retain integer type | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT017 | Null parameters become SQL NULL | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT018 | SQL-injection text stays a bound parameter value | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT019 | CGPA DTO rejects out-of-domain values | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |
| UNIT020 | Password hashes are salted and verifiable | Assertion succeeds | Assertion succeeded | PASS | None remaining | See fixes below where relevant |

## HTTP integration test cases

Each PASS entry was added only after its assertion completed. The Actual Result is the assertion outcome; raw response values/status codes are retained separately in API_Transcript.json. Some cases make multiple HTTP requests. Route coverage reports distinct operations, not distinct business assertions.

| Test ID | Tested feature | Expected result | Actual result | Status | Identified issues | Applied fixes |
|---|---|---|---|---|---|---|
| API001 | Liveness is available without claiming database success | HTTP 200 with running API status | HTTP 200 with running API status | PASS | None remaining | See fixes below where relevant |
| API002 | Unauthenticated research access is rejected | HTTP 401 | HTTP 401 | PASS | None remaining | See fixes below where relevant |
| API003 | OpenAPI document is generated from actual controllers | HTTP 200 with the API contract | HTTP 200 with the API contract | PASS | None remaining | See fixes below where relevant |
| API004 | Initial administrator signs in using a real stored hash | HTTP 200 and an HttpOnly session cookie | HTTP 200 and an HttpOnly session cookie | PASS | None remaining | See fixes below where relevant |
| API005 | ADO.NET reads the actual database identity and engine | HTTP 200 from SQL Server | HTTP 200 from SQL Server | PASS | None remaining | See fixes below where relevant |
| API006 | Account responses do not expose password hashes | No passwordHash in the response | No passwordHash in the response | PASS | None remaining | See fixes below where relevant |
| API007 | Real catalog rows can be read | At least six departments and eight research areas | At least six departments and eight research areas | PASS | None remaining | See fixes below where relevant |
| API008 | Create a research area through ADO.NET | HTTP 201 and a new ID | HTTP 201 and a new ID | PASS | None remaining | See fixes below where relevant |
| API009 | Update a catalog record through ADO.NET | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API010 | Delete a permitted unused catalog record | HTTP 204; unused catalog item deleted | HTTP 204; unused catalog item deleted | PASS | None remaining | See fixes below where relevant |
| API011 | Deletion of a referenced research area is protected | HTTP 409 and preserved project references | HTTP 409 and preserved project references | PASS | None remaining | See fixes below where relevant |
| API012 | Create an unused department | HTTP 201 | HTTP 201 | PASS | None remaining | See fixes below where relevant |
| API013 | Update an unused department | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API014 | Delete an unused department | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API015 | Student registration provisions account and subtype | HTTP 201 with one account and its academic profile | HTTP 201 with one account and its academic profile | PASS | None remaining | See fixes below where relevant |
| API016 | Professor registration awaits administrator verification | HTTP 201 and an inactive professor account | HTTP 201 and an inactive professor account | PASS | None remaining | See fixes below where relevant |
| API017 | Inactive faculty login is blocked | HTTP 403 | HTTP 403 | PASS | None remaining | See fixes below where relevant |
| API018 | Administrator activates the faculty identity | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API019 | Verified faculty login succeeds | HTTP 200 | HTTP 200 | PASS | None remaining | See fixes below where relevant |
| API020 | Registered student login succeeds | HTTP 200 | HTTP 200 | PASS | None remaining | See fixes below where relevant |
| API021 | Student cannot invoke administrator operations | HTTP 403 | HTTP 403 | PASS | None remaining | See fixes below where relevant |
| API022 | Student profile, skill sets and interests are persisted | HTTP 204; values stored in approved profile tables | HTTP 204; values stored in approved profile tables | PASS | None remaining | See fixes below where relevant |
| API023 | Out-of-range CGPA is rejected before SQL mutation | HTTP 400 | HTTP 400 | PASS | None remaining | See fixes below where relevant |
| API024 | Faculty profile is persisted | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API025 | Faculty creates a genuine SQL-backed draft | HTTP 201 and new ProjectID | HTTP 201 and new ProjectID | PASS | None remaining | See fixes below where relevant |
| API026 | A different professor cannot be impersonated through the body | HTTP 403 | HTTP 403 | PASS | None remaining | See fixes below where relevant |
| API027 | Draft project details are readable by its supervisor | HTTP 200 with Draft state | HTTP 200 with Draft state | PASS | None remaining | See fixes below where relevant |
| API028 | Faculty edits project details and classifications | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API029 | Faculty creates an eligibility criterion | HTTP 201 | HTTP 201 | PASS | None remaining | See fixes below where relevant |
| API030 | Faculty updates the criterion | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API031 | Faculty deletes a permitted criterion | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API032 | Publication checks pass and make recruitment visible | HTTP 204 and visible Open state | HTTP 204 and visible Open state | PASS | None remaining | See fixes below where relevant |
| API033 | Student search executes JOIN and eligibility filters | The new visible project is returned from SQL | The new visible project is returned from SQL | PASS | None remaining | See fixes below where relevant |
| API034 | SQL-injection search text remains data | HTTP 200 with no rows and no executed SQL payload | HTTP 200 with no rows and no executed SQL payload | PASS | None remaining | See fixes below where relevant |
| API035 | Workspace access requires membership for students | HTTP 403 | HTTP 403 | PASS | None remaining | See fixes below where relevant |
| API036 | Student can withdraw a pending application | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API037 | Withdrawn candidacy cannot be submitted again | HTTP 409 from the unique student-project candidacy | HTTP 409 from the unique student-project candidacy | PASS | None remaining | See fixes below where relevant |
| API038 | Faculty creates a project research team | HTTP 201 | HTTP 201 | PASS | None remaining | See fixes below where relevant |
| API039 | Student creates a SQL-backed application | HTTP 201 with pending candidacy | HTTP 201 with pending candidacy | PASS | None remaining | See fixes below where relevant |
| API040 | Duplicate application is rejected | HTTP 409 | HTTP 409 | PASS | None remaining | See fixes below where relevant |
| API041 | Academic decisions require eligibility confirmation | HTTP 400 and no partial admission | HTTP 400 and no partial admission | PASS | None remaining | See fixes below where relevant |
| API042 | Acceptance atomically creates the first membership | HTTP 204; decision and initial placement committed together | HTTP 204; decision and initial placement committed together | PASS | None remaining | See fixes below where relevant |
| API043 | Accepted student reads team and milestone relationships | HTTP 200 with authorized workspace | HTTP 200 with authorized workspace | PASS | None remaining | See fixes below where relevant |
| API044 | Acceptance and joining timestamps match | Exactly the same persisted DATETIME2(3) timestamp | Exactly the same persisted DATETIME2(3) timestamp | PASS | None remaining | See fixes below where relevant |
| API045 | Faculty creates a project milestone | HTTP 201 | HTTP 201 | PASS | None remaining | See fixes below where relevant |
| API046 | Faculty updates the milestone | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API047 | Task assignment writes validated relationship keys | HTTP 201 for a valid current membership | HTTP 201 for a valid current membership | PASS | None remaining | See fixes below where relevant |
| API048 | Task can be edited before its first submission | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API049 | Task list endpoint executes role-scoped retrieval | HTTP 200 with the personal assignment in the filtered list | HTTP 200 with the personal assignment in the filtered list | PASS | None remaining | See fixes below where relevant |
| API050 | Student reads own task and deadline | HTTP 200 from joined SQL tables | HTTP 200 from joined SQL tables | PASS | None remaining | See fixes below where relevant |
| API051 | Student submits a genuine versioned deliverable | HTTP 201 with immutable revision 1 | HTTP 201 with immutable revision 1 | PASS | None remaining | See fixes below where relevant |
| API052 | Concurrent revisions receive distinct sequential numbers | Two HTTP 201 responses and immutable revision numbers 1, 2 and 3 | Two HTTP 201 responses and immutable revision numbers 1, 2 and 3 | PASS | None remaining | See fixes below where relevant |
| API053 | Submitted task identity cannot be overwritten or reassigned | HTTP 409 | HTTP 409 | PASS | None remaining | See fixes below where relevant |
| API054 | Non-HTTP submission URLs are rejected | HTTP 400 | HTTP 400 | PASS | None remaining | See fixes below where relevant |
| API055 | Supervisor evaluates exactly one submitted version | HTTP 201 with authorized evaluation | HTTP 201 with authorized evaluation | PASS | None remaining | See fixes below where relevant |
| API056 | Duplicate evaluation is rejected by the database | HTTP 409 | HTTP 409 | PASS | None remaining | See fixes below where relevant |
| API057 | Out-of-range evaluation score is rejected | HTTP 400 | HTTP 400 | PASS | None remaining | See fixes below where relevant |
| API058 | Student can read submitted feedback | Persisted supervisor feedback and score are returned | Persisted supervisor feedback and score are returned | PASS | None remaining | See fixes below where relevant |
| API059 | Membership end preserves history | HTTP 204; interval ended without deleting its key | HTTP 204; interval ended without deleting its key | PASS | None remaining | See fixes below where relevant |
| API060 | Departed student cannot submit through the old interval | HTTP 409 | HTTP 409 | PASS | None remaining | See fixes below where relevant |
| API061 | Returning student receives a new participation interval | HTTP 201 with a new MembershipID | HTTP 201 with a new MembershipID | PASS | None remaining | See fixes below where relevant |
| API062 | Rejoining does not transfer old task authorship | HTTP 409 on the old assignment | HTTP 409 on the old assignment | PASS | None remaining | See fixes below where relevant |
| API063 | A second simultaneous membership is rejected | HTTP 409 | HTTP 409 | PASS | None remaining | See fixes below where relevant |
| API064 | Milestone completion is persisted | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API065 | Task completion records a completion timestamp | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API066 | Supervisor progress report executes aggregate SQL | Authorized COUNT/SUM progress rows | Authorized COUNT/SUM progress rows | PASS | None remaining | See fixes below where relevant |
| API067 | Evaluation report executes AVG/MIN/MAX/GROUP BY/HAVING | Authorized evaluation aggregates | Authorized evaluation aggregates | PASS | None remaining | See fixes below where relevant |
| API068 | University summary executes DISTINCT and aggregate queries | Institution-level SQL counts | Institution-level SQL counts | PASS | None remaining | See fixes below where relevant |
| API069 | Student summary returns only personal research metrics | Personal SQL aggregate results | Personal SQL aggregate results | PASS | None remaining | See fixes below where relevant |
| API070 | Administrator moderation closes open recruitment | HTTP 204; hidden recruitment becomes Closed | HTTP 204; hidden recruitment becomes Closed | PASS | None remaining | See fixes below where relevant |
| API071 | Existing student retains access to hidden historical work | HTTP 200 through historical membership authority | HTTP 200 through historical membership authority | PASS | None remaining | See fixes below where relevant |
| API072 | Administrator can restore listing visibility | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API073 | Archiving a team closes active intervals atomically | HTTP 204; histories retained and current intervals closed | HTTP 204; histories retained and current intervals closed | PASS | None remaining | See fixes below where relevant |
| API074 | Unsafe academic role conversion is blocked | HTTP 409 preserving academic identity | HTTP 409 preserving academic identity | PASS | None remaining | See fixes below where relevant |
| API075 | Restricting an account invalidates its current session | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API076 | Database account status is rechecked on every authenticated request | HTTP 401 for the now-restricted session | HTTP 401 for the now-restricted session | PASS | None remaining | See fixes below where relevant |
| API077 | Concurrent final-seat admission prevents overbooking | One acceptance (204), one conflict (409), exactly one current participant | One acceptance (204), one conflict (409), exactly one current participant | PASS | None remaining | See fixes below where relevant |
| API078 | Rejected applicant receives a historical decision | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API079 | Project termination closes active memberships and tasks | HTTP 204 with preserved academic history | HTTP 204 with preserved academic history | PASS | None remaining | See fixes below where relevant |
| API080 | A terminal project cannot reopen | HTTP 409 | HTTP 409 | PASS | None remaining | See fixes below where relevant |
| API081 | Additional administrators are created through the authenticated API | HTTP 201 | HTTP 201 | PASS | None remaining | See fixes below where relevant |
| API082 | Compatible role change provisions the matching academic profile | HTTP 204 and an inherited-key StudentProfile | HTTP 204 and an inherited-key StudentProfile | PASS | None remaining | See fixes below where relevant |
| API083 | Converted identity signs in with its updated authorized role | HTTP 200 with Student role from the database | HTTP 200 with Student role from the database | PASS | None remaining | See fixes below where relevant |
| API084 | Administrator cannot deactivate its own session | HTTP 409 | HTTP 409 | PASS | None remaining | See fixes below where relevant |
| API085 | User search returns real SQL rows | Matching synthetic user rows | Matching synthetic user rows | PASS | None remaining | See fixes below where relevant |
| API086 | API error responses do not leak SQL exception details | Generic conflict details with trace identifiers | Generic conflict details with trace identifiers | PASS | None remaining | See fixes below where relevant |
| API087 | A real password change verifies the old hash | HTTP 200, updated stored hash and cleared session | HTTP 200, updated stored hash and cleared session | PASS | None remaining | See fixes below where relevant |
| API088 | A password change invalidates the prior session | HTTP 401 | HTTP 401 | PASS | None remaining | See fixes below where relevant |
| API089 | Old password no longer authenticates | HTTP 401 | HTTP 401 | PASS | None remaining | See fixes below where relevant |
| API090 | New password authenticates against SQL Server | HTTP 200 | HTTP 200 | PASS | None remaining | See fixes below where relevant |
| API091 | Logout clears and revokes the current session | HTTP 204 | HTTP 204 | PASS | None remaining | See fixes below where relevant |
| API092 | Logged-out requests are rejected | HTTP 401 | HTTP 401 | PASS | None remaining | See fixes below where relevant |
| API093 | SQL-injection attempt did not remove any approved table | All 17 approved tables remain | All 17 approved tables remain | PASS | None remaining | See fixes below where relevant |
| API094 | Invalid foreign-key write is rolled back | HTTP 409 without a partially created project | HTTP 409 without a partially created project | PASS | None remaining | See fixes below where relevant |
| API095 | Invalid request JSON/domain values are rejected | HTTP 400 | HTTP 400 | PASS | None remaining | See fixes below where relevant |

## Error handling test

ERR001 deliberately configured a non-listening SQL Server port and sent an actual login request to a second API process. HTTP 503 returned generic problem details without SQL server names, credentials or SqlClient internals. This is an executed negative test; it is not a simulated success connection.

## Issues found and resolved

| Issue | Observed failure | Applied fix | Reverification |
|---|---|---|---|
| Mixed database/email collation | Initial DBCC CHECKCONSTRAINTS on a trial database raised SQL error 446 | Explicit matching Latin1_General_100_CI_AS database collation; no change to approved columns | Fresh database install, DBCC, CHECKDB and restore all passed |
| Decimal request range | An integer RangeAttribute overload could round a decimal before validation | Use Range(typeof(decimal), "0", "4") and decimal 0-100 on DTOs | C# decimal cases and actual invalid-CGPA/evaluation HTTP cases passed |
| Nullable principal access | One nullable compiler warning during early build | Use the principal only after the framework validation guard | Final build: 0 warnings, 0 errors |
| Parallel build runner IPC | Parallel solution build failed in the constrained execution host | Serial MSBuild -m:1 -p:UseSharedCompilation=false; source unchanged | Final solution build succeeded |
| OpenAPI default response status | Generated contract initially defaulted actions to HTTP 200 | Add explicit ProducesResponseType for 200/201/204 matching controller behavior | Actual final OpenAPI refreshed; all 51 route definitions inspected |

## Static review (distinct from executed tests)

Schema column names, types, PK/FK tuples, optionality and role restrictions were compared with the approved schema/ER. All 88 SQL constants are consumed by backend code; no ORM or mock data provider exists. User values are passed through SqlParameter rather than SQL concatenation. Static inspection complements execution and does not prove every possible concurrency interleaving or attack vector.

The original six API response captures are preserved under Documentation/Screenshots. New browser captures of the integrated application are under Screenshots at the project root. Package verification scans for bin/obj, secrets and unrelated dependencies.

## Remaining local verification

| Local action | Why it remains | Status |
|---|---|---|
| Install/connect using the team’s Windows instance and SSMS | This execution used a temporary Linux SQL Server instance | Needs local reproduction |
| Restore supplied backup OR execute installer, once | Local service path and instance name differ | Needs local configuration |
| Set private connection and bootstrap an administrator | Credentials are intentionally not shipped | Needs local configuration |
| Run tests and workflow on presentation computer | Checks local network, permissions, certificates and IDE | Needs local rehearsal |
| Confirm team number and current submission name | Missing from source documents | Needs team confirmation |
| Performance/stress/penetration/production deployment audit | Beyond academic Phase 4 evidence | Not performed; no claim made |

No unresolved failing executed test remains in the delivered revision. These successful development checks do not certify a production deployment.
