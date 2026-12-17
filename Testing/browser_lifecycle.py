"""Run against a disposable restored database and the built same-origin portal.
Requires Python Playwright + Chromium and an existing bootstrap administrator.
Browser profiles are ephemeral. Never run against shared academic data."""
import os, json, secrets
from pathlib import Path
from datetime import datetime, timedelta, timezone
from playwright.sync_api import sync_playwright, expect

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'Testing/Final_Evidence'
SCREENS = ROOT / 'Screenshots'
OUT.mkdir(exist_ok=True)
SCREENS.mkdir(exist_ok=True)
base = os.environ.get('NEXUS_BASE_URL', 'http://localhost:5080').rstrip('/')
admin_email = os.environ['NEXUS_ADMIN_EMAIL']
admin_password = os.environ['NEXUS_ADMIN_PASSWORD']
tag = secrets.token_hex(3)
password = secrets.token_urlsafe(22) + 'A1!'
title = 'Mapping groundwater resilience in the Nile Delta ' + tag
emails = {role:role.lower() + '-' + tag + '@example.edu' for role in ('Student','Professor')}
results, errors, requests = [], [], []
def passed(name):
    results.append({'test':name,'status':'PASS'})
    print(name, flush=True)
def shot(page, name):
    # Recharts and the metric counter use requestAnimationFrame, independent of CSS.
    if name.endswith('_overview'):
        page.wait_for_function("""() => {
            const values = Array.from(document.querySelectorAll('.metrics strong'));
            return values.length && values.every(el => el.textContent === el.getAttribute('aria-label'))
              && document.querySelector('.recharts-bar-rectangle path');
        }""")
        page.wait_for_timeout(650)
    page.screenshot(full_page=True, path=str(SCREENS / (name+'.png')),animations='disabled')
def button(p,name):
    return p.get_by_role('button',name=name,exact=True)
def fill(p,**kwargs):
    for k,v in kwargs.items():
        p.locator('[name="'+k+'"]').fill(str(v))
def select(p,k,value):
    p.locator('select[name="'+k+'"]').select_option(str(value))
def dialog(p,action='Save changes'):
    box=p.get_by_role('dialog')
    button(box,action).click()
    expect(box).to_have_count(0,timeout=8500)
def login(p,email,pwd):
    p.goto(base+'/login')
    fill(p,email=email,password=pwd)
    button(p,'Sign in').click()
    expect(p.get_by_role('heading',name='Research overview')).to_be_visible()
def register(p,role,name):
    p.goto(base+'/register')
    if role=='Professor':button(p,'Professor').click()
    fill(p,displayName=name,email=emails[role],password=password,number=role[0]+'-'+tag)
    p.locator('[name=departmentId]').select_option(label='Data Science and AI')
    if role=='Student':fill(p,degreeProgram='Data Science and AI Engineering',studyLevel=2)
    button(p,'Create account').click()
    expect(p.get_by_role('heading',name='Welcome back')).to_be_visible()
def nav(p,name):p.get_by_role('navigation').get_by_role('link',name=name,exact=True).click()
def audit(p):
    p.on('pageerror',lambda e:errors.append(str(e)))
    p.on('console',lambda m: errors.append(m.text) if m.type=='error' and not m.text.startswith('Failed to load resource: the server responded with a status of') else None)
    p.on('response',lambda r:requests.append({'method':r.request.method,'path':r.url.split('/api/')[-1].split('?')[0],'status':r.status}) if '/api/' in r.url else None)
def suite(browser):
    contexts=[browser.new_context(viewport={'width':1440,'height':950},timezone_id='UTC') for _ in range(3)]
    a,p,s=[c.new_page() for c in contexts]
    for page in (a,p,s):page.set_default_timeout(6500);audit(page)
    a.goto(base+'/login');expect(button(a,'Sign in')).to_be_visible();shot(a,'01_Sign_in')
    button(a,'Sign in').click()
    assert a.locator('input[name=email]').evaluate('(e)=>!e.validity.valid')
    passed('Required login fields block an empty request')
    register(p,'Professor','Mariam Samir'); register(s,'Student','Nour Hassan')
    p.goto(base+'/login');fill(p,email=emails['Professor'],password=password);button(p,'Sign in').click();expect(p.get_by_role('alert')).to_contain_text('inactive')
    passed('Student and professor register; inactive professor sign-in is denied')
    login(a,admin_email,admin_password);nav(a,'Accounts')
    a.get_by_placeholder('Name or email').fill(emails['Professor'])
    expect(a.locator('tbody')).to_contain_text(emails['Professor']);shot(a,'12_Account_directory');button(a,'Manage').click();select(a,'accountStatus','Active');dialog(a)
    expect(a.locator('tbody')).to_contain_text('Active')
    passed('Administrator activates professor and refreshes account directory')
    login(p,emails['Professor'],password);nav(p,'My projects')
    button(p,'Create project').click()
    today=datetime.now(timezone.utc).date()
    fill(p,title=title,description='Study seasonal changes in groundwater quality using open hydrological observations and reproducible statistical analysis.',positionCapacity=3,applicationDeadline=str(today+timedelta(days=28))+'T17:00',startDate=today+timedelta(days=35),endDate=today+timedelta(days=120))
    select(p,'departmentId','1');p.get_by_role('checkbox',name='Data Science',exact=True).check();dialog(p)
    expect(p.get_by_role('heading',name=title)).to_be_visible()
    project_id=p.url.rsplit('/',1)[-1]
    button(p,'Add criterion').click();fill(p,criterionText='Experience with statistical analysis');p.locator('[name=isMandatory]').check();dialog(p)
    button(p,'Change status').click();select(p,'status','Open');dialog(p)
    expect(p.locator('.ribbon')).to_contain_text('Open');shot(p,'02_Professor_project')
    p.get_by_role('link',name='Project workspace').click();button(p,'Create team').click();fill(p,teamName='Water Systems Group');dialog(p)
    passed('Professor creates and publishes a classified project with an eligibility criterion and team')
    login(s,emails['Student'],password);nav(s,'Opportunities')
    s.get_by_placeholder('Project title or description').fill(tag)
    expect(s.locator('.project-card').filter(has_text=title)).to_be_visible();shot(s,'13_Discovery');s.locator('.project-card').filter(has_text=title).click()
    button(s,'Apply to project').click();fill(s,motivation='I would like to analyse hydrological time series and contribute reproducible visualisations.');dialog(s,'Submit application')
    nav(s,'Applications');expect(s.locator('tbody')).to_contain_text('Pending')
    passed('Student finds opportunity and submits application')
    nav(p,'Applications');button(p,'Review').click();expect(button(p,'Accept and place')).to_be_enabled();shot(p,'14_Application_review');button(p,'Accept and place').click()
    p.locator('[name=teamId]').select_option(label='Water Systems Group')
    p.locator('[name=eligibilityConfirmed]').check();fill(p,decisionNote='Academic criteria verified. Welcome to the water research team.');dialog(p,'Accept and place')
    s.reload();expect(s.locator('tbody')).to_contain_text('Accepted');s.get_by_role('link',name='Workspace',exact=True).click()
    expect(s.locator('tbody').filter(has_text='Water Systems Group').last).to_contain_text('Nour Hassan')
    passed('Acceptance atomically creates student membership visible to the student')
    p.get_by_role('link',name='Workspace',exact=True).click();button(p,'Add milestone').click()
    fill(p,title='Baseline dataset',description='Validate source coverage and document missing values.',dueAt=str(today+timedelta(days=45))+'T12:00');dialog(p)
    button(p,'Assign task').click();fill(p,title='Validate monitoring stations',description='Submit the source inventory and a short reproducibility note.',dueAt=str(today+timedelta(days=42))+'T12:00')
    p.locator('[name=membershipId]').select_option(index=1);p.locator('[name=milestoneId]').select_option(label='Baseline dataset');dialog(p)
    expect(p.get_by_role('link',name='Open task')).to_be_visible();shot(p,'03_Project_workspace')
    passed('Professor creates milestone and assigns its task to the accepted student')
    nav(s,'Research tasks');expect(s.get_by_role('link',name='Open task')).to_be_visible();shot(s,'15_Task_register');s.get_by_role('link',name='Open task').click()
    for n in (1,2):
        button(s,'Submit version').click();fill(s,contentUri='https://example.org/research/inventory-v'+str(n),submissionNote='Monitoring station inventory, revision '+str(n));dialog(s,'Submit version')
        expect(s.get_by_role('heading',name='Version '+str(n))).to_be_visible()
    passed('Student submits two immutable task versions')
    p.get_by_role('link',name='Open task').click()
    button(p.locator('.version').filter(has_text='Version 2'),'Evaluate version').click()
    select(p,'outcome','Approved');fill(p,feedback='The inventory is reproducible and station coverage is documented.',score=94);dialog(p)
    s.reload();expect(s.locator('.feedback')).to_contain_text('94/100');shot(s,'04_Student_feedback')
    passed('Professor evaluates revision 2; student reloads persisted feedback')
    nav(a,'Research reports');expect(a.locator('tbody').filter(has_text=title).last).to_contain_text('94')
    shot(a,'05_Administrator_reports');nav(a,'Overview');expect(a.locator('.metrics strong').first).to_be_visible();shot(a,'06_Administrator_overview')
    passed('Administrator reads resulting project participation and evaluation aggregates')
    nav(s,'My profile');button(s,'Edit profile').click()
    fill(s,biography='Research interests in water resources.',skills='Data analysis\nPython',researchInterests='Hydrology')
    dialog(s);expect(s.locator('.facts')).to_contain_text('Python');shot(s,'08_Student_profile')
    passed('Academic profile, skill list and research interests are persisted through the editor')
    nav(p,'Overview');expect(p.locator('.metrics')).to_contain_text('Applications');shot(p,'09_Professor_overview')
    nav(s,'Overview');expect(s.locator('.metrics')).to_contain_text('Active Projects');shot(s,'10_Student_overview')
    p.goto(base+'/projects/'+project_id);button(p,'Edit project').click()
    fill(p,description='Field observations and reproducible analysis of monitoring-station records.');dialog(p)
    expect(p.locator('.prose')).to_contain_text('monitoring-station')
    nav(a,'Academic catalog');button(a,'Research areas').click();expect(a.locator('tbody')).to_contain_text('Robotics');shot(a,'16_Academic_catalog');button(a,'Add area').click()
    fill(a,name='Field studies '+tag,description='A temporary academic area for testing the catalog.');dialog(a)
    row=a.locator('tr').filter(has_text='Field studies '+tag);button(row,'Edit').click();fill(a,description='Field research catalog entry.');dialog(a)
    expect(row).to_contain_text('Field research catalog entry.');button(row,'Delete').click();dialog(a,'Delete');expect(row).to_have_count(0)
    passed('Admin creates, edits and deletes an unused catalog entry')
    a.goto(base+'/projects/'+project_id);button(a,'Moderate visibility').click();select(a,'visibility','Hidden');dialog(a)
    expect(a.locator('.ribbon')).to_contain_text('Hidden');button(a,'Moderate visibility').click();select(a,'visibility','Visible');dialog(a)
    p.goto(base+'/projects/'+project_id);expect(p.locator('.ribbon')).to_contain_text('Closed')
    button(p,'Change status').click();select(p,'status','Open');dialog(p)
    passed('Administrator moderates visibility and professor updates the project brief')
    nav(a,'Accounts');button(a,'Create administrator').click();alternate='assistant-'+tag+'@example.edu'
    fill(a,displayName='Research Assistant '+tag,email=alternate,password=password);dialog(a)
    a.get_by_placeholder('Name or email').fill(alternate);button(a,'Manage').click()
    select(a,'role','Student');fill(a,academicNumber='AC-'+tag,degreeProgram='Engineering');select(a,'departmentId','1');dialog(a)
    expect(a.locator('tbody')).to_contain_text('Student')
    passed('Admin creates a second administrator and assigns a compatible academic role')
    nav(p,'Research reports');expect(p.locator('tbody').filter(has_text=title).last).to_contain_text('94')
    passed('Professor reads own project progress and evaluation report')
    # A second student withdraws a pending application. This leaves the evaluated student's history intact.
    visitor=browser.new_context(viewport={'width':1280,'height':850});v=visitor.new_page();audit(v)
    emails['Student']='second-'+tag+'@example.edu';v.goto(base+'/register')
    fill(v,displayName='Hana Adel',email=emails['Student'],password=password,number='S2-'+tag,degreeProgram='Engineering',studyLevel=2)
    select(v,'departmentId','1')
    button(v,'Create account').click();expect(v.get_by_role('heading',name='Welcome back')).to_be_visible();login(v,emails['Student'],password)
    v.goto(base+'/projects/'+project_id);button(v,'Apply to project').click();fill(v,motivation='Field data collection.');dialog(v,'Submit application')
    nav(v,'Applications');button(v,'Withdraw').click();dialog(v,'Withdraw');expect(v.locator('tbody')).to_contain_text('Withdrawn')
    nav(v,'My profile');button(v,'Change password').click();new_pwd=secrets.token_urlsafe(24)+'A1!'
    fill(v,currentPassword=password,newPassword=new_pwd);dialog(v)
    expect(v.get_by_role('heading',name='Welcome back')).to_be_visible();login(v,emails['Student'],new_pwd)
    button(v,'Sign out').click();dialog(v,'Sign out');expect(v.get_by_role('heading',name='Welcome back')).to_be_visible()
    v.goto(base+'/register');expect(v.locator('[name=departmentId]')).to_be_visible();shot(v,'11_Registration')
    passed('Pending application withdrawal, password rotation, fresh login and explicit logout')
    visitor.close()
    s.goto(base+'/users');expect(s.get_by_role('heading',name='Access restricted')).to_be_visible()
    assert s.request.get(base+'/api/admin/users').status==403
    assert s.request.post(base+'/api/auth/logout',headers={'Origin':base}).status==403
    passed('Student role route and API reject admin access; unmarked browser write rejected')
    s.set_viewport_size({'width':390,'height':844});s.goto(base+'/');button(s,'Toggle navigation').click();nav(s,'Applications')
    expect(s.locator('tbody')).to_contain_text('Accepted')
    assert s.evaluate('document.documentElement.scrollWidth <= innerWidth')
    shot(s,'07_Mobile_applications');passed('Mobile navigation and application table at 390 pixels')
    s.set_viewport_size({'width':820,'height':1050});s.goto(base+'/profile');expect(s.get_by_role('heading',name='My profile')).to_be_visible()
    assert s.evaluate('document.documentElement.scrollWidth <= innerWidth')
    passed('Tablet profile layout at 820 pixels')
    contexts[2].clear_cookies();s.reload();expect(s.get_by_text('Your session ended. Sign in again.')).to_be_visible()
    passed('Expired session returns to sign-in')
    assert not errors,errors
    passed('No unhandled JavaScript or unexpected console errors')
    return project_id
if __name__=='__main__':
    project_id=None; failure=None
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=os.environ.get('CHROMIUM_PATH'),args=json.loads(os.environ.get('CHROMIUM_ARGS','[]')))
            project_id=suite(browser);browser.close()
    except Exception as exc:
        failure=str(exc);raise
    finally:
        (OUT/'Browser_lifecycle.json').write_text(json.dumps({'tests':results,'failure':failure,'projectId':project_id,'consoleErrors':errors,'requests':requests},indent=2))

