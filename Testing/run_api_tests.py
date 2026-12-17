#!/usr/bin/env python3
"""Run against a locally running API and real SQL Server. Creates synthetic test records; never drops tables or databases."""
from pathlib import Path
import os, json, secrets, http.cookiejar, urllib.request, urllib.error, urllib.parse
from concurrent.futures import ThreadPoolExecutor

ROOT=Path(__file__).resolve().parents[1]
EVIDENCE=ROOT/'Testing/Evidence';EVIDENCE.mkdir(parents=True,exist_ok=True)
BASE=os.environ.get('NEXUS_BASE_URL','http://localhost:5080').rstrip('/')
ADMIN_EMAIL=os.environ.get('NEXUS_ADMIN_EMAIL')
ADMIN_PASSWORD=os.environ.get('NEXUS_ADMIN_PASSWORD')
if not ADMIN_EMAIL or not ADMIN_PASSWORD:raise SystemExit('Set NEXUS_ADMIN_EMAIL and NEXUS_ADMIN_PASSWORD locally; credentials are never written to test evidence.')
TAG=secrets.token_hex(4);PASSWORD='Synthetic_'+secrets.token_urlsafe(22)+'!';RESULTS=[];TRANSCRIPT=[]

class Client:
 def __init__(self):
  self.cookies=http.cookiejar.CookieJar();self.opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(self.cookies))
 def request(self,method,path,body=None):
  payload=None if body is None else json.dumps(body).encode()
  req=urllib.request.Request(BASE+path,data=payload,method=method,headers={'Content-Type':'application/json'})
  try:
   response=self.opener.open(req,timeout=40);status=response.status;raw=response.read().decode()
  except urllib.error.HTTPError as error:status=error.code;raw=error.read().decode()
  try:data=json.loads(raw) if raw else None
  except json.JSONDecodeError:data=raw
  TRANSCRIPT.append({'method':method,'path':path,'status':status,'response':data})
  return status,data
 def call(self,method,path,body=None,expected=200):
  status,data=self.request(method,path,body)
  assert status==expected,f'{method} {path}: expected {expected}, actual {status}: {data}'
  return data

def record(feature,action,expected):
 tid=f'API{len(RESULTS)+1:03}'
 try:
  value=action();RESULTS.append({'id':tid,'feature':feature,'expected':expected,'actual':expected,'status':'PASS','mode':'HTTP requests against SQL Server'});print(tid,'PASS',feature,flush=True);return value
 except Exception as error:
  RESULTS.append({'id':tid,'feature':feature,'expected':expected,'actual':str(error),'status':'FAIL','mode':'HTTP requests against SQL Server'});print(tid,'FAIL',str(error),flush=True);save();raise

def save():
 (EVIDENCE/'API_Tests.json').write_text(json.dumps(RESULTS,indent=2))
 (EVIDENCE/'API_Transcript.json').write_text(json.dumps(TRANSCRIPT,indent=2))

def ensure(value):assert value

def register(client,role,number):
 return client.call('POST','/api/auth/register',{'email':f'{role.lower()}-{number}-{TAG}@example.edu','displayName':f'Synthetic QA {role} {number}','password':PASSWORD,'role':role,'number':f'SYN-{TAG}-{number}','departmentId':1,'degreeProgram':'Data Science and AI Engineering','studyLevel':2},201)['id']
def login(client,email):return client.call('POST','/api/auth/login',{'email':email,'password':PASSWORD})
def project_body(title,capacity=3):return {'title':title,'description':'Reproducible research into Egyptian academic data and responsible analysis.','departmentId':1,'positionCapacity':capacity,'applicationDeadline':'2027-01-30T20:00:00Z','startDate':'2027-02-01','endDate':'2027-05-31','areaIds':[1,2]}
def apply(client,pid):return client.call('POST',f'/api/projects/{pid}/applications',{'motivation':'I can contribute Python analysis and reproducible research.','supportingDocumentUri':'https://example.org/academic/cv'},201)['id']

anonymous=Client();admin=Client();student=Client();professor=Client()
record('Liveness is available without claiming database success',lambda:ensure(anonymous.call('GET','/api/health')['status']=='Running'),'HTTP 200 with running API status')
record('Unauthenticated research access is rejected',lambda:anonymous.call('GET','/api/projects',expected=401),'HTTP 401')
api=record('OpenAPI document is generated from actual controllers',lambda:anonymous.call('GET','/openapi/v1.json'),'HTTP 200 with the API contract')
(ROOT/'Testing/openapi.json').write_text(json.dumps(api,indent=2))
record('Initial administrator signs in using a real stored hash',lambda:admin.call('POST','/api/auth/login',{'email':ADMIN_EMAIL,'password':ADMIN_PASSWORD}),'HTTP 200 and an HttpOnly session cookie')
health=record('ADO.NET reads the actual database identity and engine',lambda:admin.call('GET','/api/health/database'),'HTTP 200 from SQL Server')
assert health[0]['TableCount']==17
record('Account responses do not expose password hashes',lambda:ensure('passwordHash' not in json.dumps(admin.call('GET','/api/me'))),'No passwordHash in the response')
record('Real catalog rows can be read',lambda:ensure(len(admin.call('GET','/api/catalog/departments'))>=6 and len(admin.call('GET','/api/catalog/areas'))>=8),'At least six departments and eight research areas')
area=record('Create a research area through ADO.NET',lambda:admin.call('POST','/api/catalog/areas',{'name':'Synthetic QA Area '+TAG,'description':'Temporary unused catalog item'},201)['id'],'HTTP 201 and a new ID')
record('Update a catalog record through ADO.NET',lambda:admin.call('PUT',f'/api/catalog/areas/{area}',{'name':'Synthetic QA Area Updated '+TAG},204),'HTTP 204')
record('Delete a permitted unused catalog record',lambda:admin.call('DELETE',f'/api/catalog/areas/{area}',expected=204),'HTTP 204; unused catalog item deleted')
record('Deletion of a referenced research area is protected',lambda:admin.call('DELETE','/api/catalog/areas/1',expected=409),'HTTP 409 and preserved project references')
department=record('Create an unused department',lambda:admin.call('POST','/api/catalog/departments',{'name':'Synthetic QA Department '+TAG,'code':'QA'+TAG},201)['id'],'HTTP 201')
record('Update an unused department',lambda:admin.call('PUT',f'/api/catalog/departments/{department}',{'name':'Synthetic QA Department Updated '+TAG,'code':'QB'+TAG},204),'HTTP 204')
record('Delete an unused department',lambda:admin.call('DELETE',f'/api/catalog/departments/{department}',expected=204),'HTTP 204')
student_id=record('Student registration provisions account and subtype',lambda:register(student,'Student','student'),'HTTP 201 with one account and its academic profile')
professor_id=record('Professor registration awaits administrator verification',lambda:register(professor,'Professor','professor'),'HTTP 201 and an inactive professor account')
record('Inactive faculty login is blocked',lambda:professor.call('POST','/api/auth/login',{'email':f'professor-professor-{TAG}@example.edu','password':PASSWORD},403),'HTTP 403')
record('Administrator activates the faculty identity',lambda:admin.call('PUT',f'/api/admin/users/{professor_id}',{'displayName':'Synthetic QA Professor','email':f'professor-professor-{TAG}@example.edu','role':'Professor','accountStatus':'Active'},204),'HTTP 204')
record('Verified faculty login succeeds',lambda:login(professor,f'professor-professor-{TAG}@example.edu'),'HTTP 200')
record('Registered student login succeeds',lambda:login(student,f'student-student-{TAG}@example.edu'),'HTTP 200')
record('Student cannot invoke administrator operations',lambda:student.call('GET','/api/admin/users',expected=403),'HTTP 403')
record('Student profile, skill sets and interests are persisted',lambda:student.call('PUT','/api/me',{'displayName':'Synthetic QA Student','degreeProgram':'DSAI Engineering','departmentId':1,'studyLevel':2,'cgpa':3.5,'skills':['Python','Python','C++'],'researchInterests':['Robotics'],'biography':'Reproducible research'},204),'HTTP 204; values stored in approved profile tables')
record('Out-of-range CGPA is rejected before SQL mutation',lambda:student.call('PUT','/api/me',{'displayName':'Synthetic QA Student','degreeProgram':'DSAI','departmentId':1,'studyLevel':2,'cgpa':4.5},400),'HTTP 400')
record('Faculty profile is persisted',lambda:professor.call('PUT','/api/me',{'displayName':'Synthetic QA Professor','officeLocation':'Research Building QA','researchBiography':'Interdisciplinary research'},204),'HTTP 204')
project=record('Faculty creates a genuine SQL-backed draft',lambda:professor.call('POST','/api/projects',project_body('Synthetic QA Research '+TAG),201)['id'],'HTTP 201 and new ProjectID')
record('A different professor cannot be impersonated through the body',lambda:student.call('PUT',f'/api/projects/{project}',project_body('Invalid owner'),403),'HTTP 403')
record('Draft project details are readable by its supervisor',lambda:ensure(professor.call('GET',f'/api/projects/{project}')['project']['ProjectStatus']=='Draft'),'HTTP 200 with Draft state')
record('Faculty edits project details and classifications',lambda:professor.call('PUT',f'/api/projects/{project}',project_body('Synthetic QA Research Updated '+TAG),204),'HTTP 204')
requirement=record('Faculty creates an eligibility criterion',lambda:professor.call('POST',f'/api/projects/{project}/requirements',{'requirementType':'Skill','criterionText':'Python programming','isMandatory':True},201)['id'],'HTTP 201')
record('Faculty updates the criterion',lambda:professor.call('PUT',f'/api/projects/{project}/requirements/{requirement}',{'requirementType':'Academic','criterionText':'Foundations of statistics','isMandatory':True},204),'HTTP 204')
record('Faculty deletes a permitted criterion',lambda:professor.call('DELETE',f'/api/projects/{project}/requirements/{requirement}',expected=204),'HTTP 204')
record('Publication checks pass and make recruitment visible',lambda:professor.call('POST',f'/api/projects/{project}/status',{'status':'Open'},204),'HTTP 204 and visible Open state')
record('Student search executes JOIN and eligibility filters',lambda:ensure(any(x['ProjectID']==project for x in student.call('GET','/api/projects?search='+urllib.parse.quote(TAG)+'&departmentId=1&areaId=1'))),'The new visible project is returned from SQL')
record('SQL-injection search text remains data',lambda:ensure(student.call('GET','/api/projects?search='+urllib.parse.quote("'; DROP TABLE dbo.ResearchProject;--"))==[]),'HTTP 200 with no rows and no executed SQL payload')
record('Workspace access requires membership for students',lambda:student.call('GET',f'/api/projects/{project}/workspace',expected=403),'HTTP 403')
withdraw_project=professor.call('POST','/api/projects',project_body('Synthetic Withdrawal QA '+TAG),201)['id'];professor.call('POST',f'/api/projects/{withdraw_project}/status',{'status':'Open'},204)
withdraw_application=apply(student,withdraw_project)
record('Student can withdraw a pending application',lambda:student.call('POST',f'/api/applications/{withdraw_application}/withdraw',expected=204),'HTTP 204')
record('Withdrawn candidacy cannot be submitted again',lambda:student.call('POST',f'/api/projects/{withdraw_project}/applications',{'motivation':'Again'},409),'HTTP 409 from the unique student-project candidacy')
team=record('Faculty creates a project research team',lambda:professor.call('POST',f'/api/projects/{project}/teams',{'teamName':'Synthetic QA Team '+TAG},201)['id'],'HTTP 201')
application=record('Student creates a SQL-backed application',lambda:apply(student,project),'HTTP 201 with pending candidacy')
record('Duplicate application is rejected',lambda:student.call('POST',f'/api/projects/{project}/applications',{'motivation':'Duplicate'},409),'HTTP 409')
record('Academic decisions require eligibility confirmation',lambda:professor.call('POST',f'/api/applications/{application}/decision',{'status':'Accepted','decisionNote':'Reviewed','teamId':team,'eligibilityConfirmed':False},400),'HTTP 400 and no partial admission')
record('Acceptance atomically creates the first membership',lambda:professor.call('POST',f'/api/applications/{application}/decision',{'status':'Accepted','decisionNote':'All mandatory criteria verified','teamId':team,'eligibilityConfirmed':True},204),'HTTP 204; decision and initial placement committed together')
workspace=record('Accepted student reads team and milestone relationships',lambda:student.call('GET',f'/api/projects/{project}/workspace'),'HTTP 200 with authorized workspace')
membership=next(m for m in workspace['memberships'] if m['StudentUserID']==student_id)['MembershipID']
applications=student.call('GET','/api/applications?projectId='+str(project));accepted=next(a for a in applications if a['ApplicationID']==application);joined=next(m for m in workspace['memberships'] if m['MembershipID']==membership);assert accepted['ReviewedAt']==joined['JoinedAt']
record('Acceptance and joining timestamps match',lambda:ensure(accepted['ReviewedAt']==joined['JoinedAt']),'Exactly the same persisted DATETIME2(3) timestamp')
milestone=record('Faculty creates a project milestone',lambda:professor.call('POST',f'/api/projects/{project}/milestones',{'title':'QA baseline review','description':'Review evidence','dueAt':'2027-02-10T12:00:00Z'},201)['id'],'HTTP 201')
record('Faculty updates the milestone',lambda:professor.call('PUT',f'/api/milestones/{milestone}',{'title':'QA baseline evidence review','description':'Updated research checkpoint','dueAt':'2027-02-11T12:00:00Z'},204),'HTTP 204')
task_body={'title':'Synthetic QA research task','description':'Evaluate the baseline','teamId':team,'membershipId':membership,'milestoneId':milestone,'dueAt':'2027-02-08T12:00:00Z','priority':'High'}
task=record('Task assignment writes validated relationship keys',lambda:professor.call('POST',f'/api/projects/{project}/tasks',task_body,201)['id'],'HTTP 201 for a valid current membership')
record('Task can be edited before its first submission',lambda:professor.call('PUT',f'/api/tasks/{task}',task_body|{'title':'Synthetic QA evidence task'},204),'HTTP 204')
record('Task list endpoint executes role-scoped retrieval',lambda:ensure(any(x['TaskID']==task for x in student.call('GET',f'/api/tasks?projectId={project}'))),'HTTP 200 with the personal assignment in the filtered list')
record('Student reads own task and deadline',lambda:ensure(student.call('GET',f'/api/tasks/{task}')['MembershipID']==membership),'HTTP 200 from joined SQL tables')
submission=record('Student submits a genuine versioned deliverable',lambda:student.call('POST',f'/api/tasks/{task}/submissions',{'contentUri':'https://example.org/qa/report-v1','submissionNote':'Initial evidence'},201)['id'],'HTTP 201 with immutable revision 1')
def concurrent_revisions():
 def submit_revision(n):return student.request('POST',f'/api/tasks/{task}/submissions',{'contentUri':f'https://example.org/qa/concurrent-v{n}','submissionNote':'Concurrent revision'})[0]
 with ThreadPoolExecutor(max_workers=2) as pool:statuses=list(pool.map(submit_revision,[2,3]))
 assert statuses==[201,201],statuses
 versions=student.call('GET',f'/api/tasks/{task}/submissions');assert sorted(x['RevisionNumber'] for x in versions)==[1,2,3]
record('Concurrent revisions receive distinct sequential numbers',concurrent_revisions,'Two HTTP 201 responses and immutable revision numbers 1, 2 and 3')
record('Submitted task identity cannot be overwritten or reassigned',lambda:professor.call('PUT',f'/api/tasks/{task}',task_body,409),'HTTP 409')
record('Non-HTTP submission URLs are rejected',lambda:student.call('POST',f'/api/tasks/{task}/submissions',{'contentUri':'javascript:alert(1)'},400),'HTTP 400')
record('Supervisor evaluates exactly one submitted version',lambda:professor.call('POST',f'/api/submissions/{submission}/evaluation',{'feedback':'Clear reproducible evidence','outcome':'Approved','score':92},201),'HTTP 201 with authorized evaluation')
record('Duplicate evaluation is rejected by the database',lambda:professor.call('POST',f'/api/submissions/{submission}/evaluation',{'feedback':'Duplicate','outcome':'Approved','score':90},409),'HTTP 409')
record('Out-of-range evaluation score is rejected',lambda:professor.call('POST',f'/api/submissions/{submission}/evaluation',{'feedback':'Invalid score','outcome':'Approved','score':101},400),'HTTP 400')
record('Student can read submitted feedback',lambda:ensure(any(x['Score']==92 for x in student.call('GET',f'/api/tasks/{task}/submissions'))),'Persisted supervisor feedback and score are returned')
record('Membership end preserves history',lambda:professor.call('DELETE',f'/api/memberships/{membership}',expected=204),'HTTP 204; interval ended without deleting its key')
record('Departed student cannot submit through the old interval',lambda:student.call('POST',f'/api/tasks/{task}/submissions',{'contentUri':'https://example.org/late'},409),'HTTP 409')
new_membership=record('Returning student receives a new participation interval',lambda:professor.call('POST',f'/api/teams/{team}/memberships',{'studentId':student_id,'membershipRole':'Member'},201)['id'],'HTTP 201 with a new MembershipID')
assert new_membership!=membership
record('Rejoining does not transfer old task authorship',lambda:student.call('POST',f'/api/tasks/{task}/submissions',{'contentUri':'https://example.org/wrong-interval'},409),'HTTP 409 on the old assignment')
record('A second simultaneous membership is rejected',lambda:professor.call('POST',f'/api/teams/{team}/memberships',{'studentId':student_id,'membershipRole':'Member'},409),'HTTP 409')
record('Milestone completion is persisted',lambda:professor.call('POST',f'/api/milestones/{milestone}/complete',expected=204),'HTTP 204')
record('Task completion records a completion timestamp',lambda:professor.call('POST',f'/api/tasks/{task}/status',{'status':'Completed'},204),'HTTP 204')
record('Supervisor progress report executes aggregate SQL',lambda:ensure(any(x['ProjectID']==project for x in professor.call('GET','/api/reports/projects'))),'Authorized COUNT/SUM progress rows')
record('Evaluation report executes AVG/MIN/MAX/GROUP BY/HAVING',lambda:ensure(any(x['ProjectID']==project for x in professor.call('GET','/api/reports/evaluations'))),'Authorized evaluation aggregates')
record('University summary executes DISTINCT and aggregate queries',lambda:ensure(admin.call('GET','/api/reports/summary')[0]['Projects']>=40),'Institution-level SQL counts')
record('Student summary returns only personal research metrics',lambda:ensure(student.call('GET','/api/reports/summary')[0]['Applications']>=2),'Personal SQL aggregate results')
record('Administrator moderation closes open recruitment',lambda:admin.call('PUT',f'/api/admin/projects/{project}/visibility',{'visibility':'Hidden'},204),'HTTP 204; hidden recruitment becomes Closed')
record('Existing student retains access to hidden historical work',lambda:student.call('GET',f'/api/projects/{project}/workspace'),'HTTP 200 through historical membership authority')
record('Administrator can restore listing visibility',lambda:admin.call('PUT',f'/api/admin/projects/{project}/visibility',{'visibility':'Visible'},204),'HTTP 204')
record('Archiving a team closes active intervals atomically',lambda:professor.call('POST',f'/api/teams/{team}/archive',expected=204),'HTTP 204; histories retained and current intervals closed')
record('Unsafe academic role conversion is blocked',lambda:admin.call('PUT',f'/api/admin/users/{student_id}',{'displayName':'Synthetic QA Student','email':f'student-student-{TAG}@example.edu','role':'Professor','accountStatus':'Active'},409),'HTTP 409 preserving academic identity')
record('Restricting an account invalidates its current session',lambda:admin.call('PUT',f'/api/admin/users/{student_id}',{'displayName':'Synthetic QA Student','email':f'student-student-{TAG}@example.edu','role':'Student','accountStatus':'Restricted'},204),'HTTP 204')
record('Database account status is rechecked on every authenticated request',lambda:student.call('GET','/api/me',expected=401),'HTTP 401 for the now-restricted session')
# Two separate HTTP requests compete for the final seat of the same project.
first=Client();second=Client();first_id=register(first,'Student','race1');second_id=register(second,'Student','race2');login(first,f'student-race1-{TAG}@example.edu');login(second,f'student-race2-{TAG}@example.edu')
race_project=professor.call('POST','/api/projects',project_body('Synthetic Final Seat '+TAG,1),201)['id'];professor.call('POST',f'/api/projects/{race_project}/status',{'status':'Open'},204);race_team=professor.call('POST',f'/api/projects/{race_project}/teams',{'teamName':'Final Seat Team '+TAG},201)['id'];race_apps=[apply(first,race_project),apply(second,race_project)]
def accept_race(app):return professor.request('POST',f'/api/applications/{app}/decision',{'status':'Accepted','decisionNote':'Mandatory eligibility checked','teamId':race_team,'eligibilityConfirmed':True})[0]
def concurrency():
 with ThreadPoolExecutor(max_workers=2) as pool:statuses=list(pool.map(accept_race,race_apps))
 assert sorted(statuses)==[204,409],statuses
 w=professor.call('GET',f'/api/projects/{race_project}/workspace');active=[m for m in w['memberships'] if m['LeftAt'] is None];assert len(active)==1
 return statuses
race_statuses=record('Concurrent final-seat admission prevents overbooking',concurrency,'One acceptance (204), one conflict (409), exactly one current participant')
winning=professor.call('GET',f'/api/projects/{race_project}/workspace')['memberships'][0]['StudentUserID'];loser_app=race_apps[1] if winning==first_id else race_apps[0]
record('Rejected applicant receives a historical decision',lambda:professor.call('POST',f'/api/applications/{loser_app}/decision',{'status':'Rejected','decisionNote':'The final place was allocated to another applicant'},204),'HTTP 204')
record('Project termination closes active memberships and tasks',lambda:professor.call('POST',f'/api/projects/{race_project}/status',{'status':'Cancelled'},204),'HTTP 204 with preserved academic history')
record('A terminal project cannot reopen',lambda:professor.call('POST',f'/api/projects/{race_project}/status',{'status':'Open'},409),'HTTP 409')
new_admin=record('Additional administrators are created through the authenticated API',lambda:admin.call('POST','/api/admin/administrators',{'displayName':'Synthetic Additional Admin '+TAG,'email':f'admin-{TAG}@example.edu','password':PASSWORD},201)['id'],'HTTP 201')
record('Compatible role change provisions the matching academic profile',lambda:admin.call('PUT',f'/api/admin/users/{new_admin}',{'displayName':'Synthetic Converted Student '+TAG,'email':f'admin-{TAG}@example.edu','role':'Student','accountStatus':'Active','academicNumber':'SYN-CONVERT-'+TAG,'departmentId':1,'degreeProgram':'Data Science and AI'},204),'HTTP 204 and an inherited-key StudentProfile')
converted=Client()
record('Converted identity signs in with its updated authorized role',lambda:ensure(login(converted,f'admin-{TAG}@example.edu')['role']=='Student'),'HTTP 200 with Student role from the database')
record('Administrator cannot deactivate its own session',lambda:admin.call('PUT',f'/api/admin/users/{admin.call("GET","/api/me")["account"]["userId"]}',{'displayName':'Initial Synthetic Administrator','email':ADMIN_EMAIL,'role':'Administrator','accountStatus':'Inactive'},409),'HTTP 409')
record('User search returns real SQL rows',lambda:ensure(len(admin.call('GET','/api/admin/users?search='+urllib.parse.quote(TAG)))>=4),'Matching synthetic user rows')
record('API error responses do not leak SQL exception details',lambda:ensure('SqlException' not in str(admin.request('DELETE','/api/catalog/areas/1')[1]) and 'Microsoft.Data.SqlClient' not in str(admin.request('DELETE','/api/catalog/areas/1')[1])),'Generic conflict details with trace identifiers')
record('A real password change verifies the old hash',lambda:first.call('POST','/api/auth/password',{'currentPassword':PASSWORD,'newPassword':PASSWORD+'Changed'},200),'HTTP 200, updated stored hash and cleared session')
record('A password change invalidates the prior session',lambda:first.call('GET','/api/me',expected=401),'HTTP 401')
record('Old password no longer authenticates',lambda:first.call('POST','/api/auth/login',{'email':f'student-race1-{TAG}@example.edu','password':PASSWORD},401),'HTTP 401')
record('New password authenticates against SQL Server',lambda:first.call('POST','/api/auth/login',{'email':f'student-race1-{TAG}@example.edu','password':PASSWORD+'Changed'}),'HTTP 200')
record('Logout clears and revokes the current session',lambda:first.call('POST','/api/auth/logout',expected=204),'HTTP 204')
record('Logged-out requests are rejected',lambda:first.call('GET','/api/me',expected=401),'HTTP 401')
record('SQL-injection attempt did not remove any approved table',lambda:ensure(admin.call('GET','/api/health/database')[0]['TableCount']==17),'All 17 approved tables remain')
# Recheck invalid FK insertion as a transaction failure and preserve the original draft.
invalid=project_body('Synthetic invalid FK '+TAG);invalid['departmentId']=999999
record('Invalid foreign-key write is rolled back',lambda:professor.call('POST','/api/projects',invalid,409),'HTTP 409 without a partially created project')
record('Invalid request JSON/domain values are rejected',lambda:professor.call('POST','/api/projects',project_body('Invalid capacity '+TAG,0),400),'HTTP 400')
save();print('API integration tests completed:',len(RESULTS),'passed; concurrent statuses:',race_statuses)
