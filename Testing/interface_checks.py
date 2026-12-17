"""Read-only interface checks against an isolated seeded Nexus instance."""
import json, os
from pathlib import Path
from playwright.sync_api import sync_playwright, expect

base = os.getenv('NEXUS_BASE_URL', 'http://localhost:5080').rstrip('/')
screens = Path(__file__).resolve().parents[1] / 'Screenshots'
screens.mkdir(exist_ok=True)
with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=os.getenv('CHROMIUM_PATH'),
                                 args=json.loads(os.getenv('CHROMIUM_ARGS', '[]')))
    p = browser.new_page(viewport={'width': 1366, 'height': 768})
    p.set_default_timeout(9000)
    errors = []
    p.on('pageerror', lambda e: errors.append(str(e)))
    p.on('console', lambda m: errors.append(m.text) if m.type in ('warning','error') and not m.text.startswith('Failed to load resource:') else None)

    def widths(page):
        for width in (320, 390, 768, 820, 1024, 1366):
            p.set_viewport_size({'width': width, 'height': 844 if width < 800 else 768})
            p.wait_for_timeout(380)
            assert p.evaluate('document.documentElement.scrollWidth <= innerWidth'), (page, width)
            if width == 390 and page in ('login', 'overview'):
                p.screenshot(path=screens / ('17_Mobile_login.png' if page=='login' else '18_Mobile_dashboard.png'), full_page=True)
        print('PASS viewport widths 320, 390, 768, 820, 1024, 1366 on', page)

    p.goto(base + '/login')
    p.locator('.wordmark').wait_for()
    p.get_by_role('button', name='Show password').click()
    expect(p.locator('[name=password]')).to_have_attribute('type', 'text')
    p.get_by_role('button', name='Hide password').click()
    expect(p.locator('[name=password]')).to_have_attribute('type', 'password')
    assert p.locator('.wave').evaluate('e=>e.getAnimations({subtree:true}).length>0')
    print('PASS password visibility and active SVG motion')
    widths('login')
    p.goto(base + '/register')
    p.locator('[name=departmentId]').wait_for()
    widths('registration')
    p.goto(base + '/login')
    p.locator('[name=email]').fill(os.environ['NEXUS_ADMIN_EMAIL'])
    p.locator('[name=password]').fill(os.environ['NEXUS_ADMIN_PASSWORD'])
    with p.expect_response('**/api/reports/summary') as response:
        p.get_by_role('button', name='Sign in').click()
    data = response.value.json()[0]
    p.locator('.metrics strong').first.wait_for()
    p.wait_for_timeout(1100)
    values = list(map(int, p.locator('.metrics strong').all_text_contents()))
    assert values == list(data.values()), (values, data)
    assert p.locator('.recharts-bar-rectangle path').count() == len(values)
    print('PASS final counter values and bar count match /api/reports/summary', data)
    widths('overview')
    p.get_by_role('button', name='Collapse navigation').click()
    p.wait_for_timeout(450)
    assert p.locator('aside').bounding_box()['width'] < 90
    p.get_by_role('button', name='Expand navigation').click()
    p.locator('summary.identity').click()
    p.locator('.account a').click()
    expect(p.locator('h1')).to_have_text('My profile')
    print('PASS navigation collapse, expand and account dropdown')
    p.emulate_media(reduced_motion='reduce')
    p.goto(base + '/')
    p.locator('.metrics strong').first.wait_for()
    assert list(map(int, p.locator('.metrics strong').all_text_contents())) == values
    assert not p.evaluate('document.getAnimations().length')
    print('PASS reduced motion renders final values without CSS animation')
    for path in ('projects','applications','tasks','users','catalog','reports','profile'):
        p.goto(base+'/'+path)
        p.locator('.page-title').wait_for()
        p.wait_for_load_state('networkidle')
        assert p.locator('[role=alert]').count()==0, path
        widths(path)
    p.goto(base+'/unavailable-page')
    expect(p.locator('h1')).to_have_text('Page unavailable')
    p.get_by_text('Return to overview').click()
    p.locator('.metrics').wait_for()
    p.locator('aside').get_by_role('button', name='Sign out').click()
    expect(p.get_by_role('dialog')).to_be_visible()
    p.keyboard.press('Escape')
    expect(p.get_by_role('dialog')).to_have_count(0)
    print('PASS missing page recovery and modal Escape')
    # Hold a real response for inspection. No replacement payloads.
    pending = []
    p.route('**/api/me', lambda route: pending.append(route), times=1)
    p.goto(base+'/',wait_until='commit')
    p.locator('.skeleton').wait_for()
    while not pending:
        p.wait_for_timeout(20)
    pending[0].continue_()
    p.locator('.metrics').wait_for()
    print('PASS branded skeleton clears after real response')
    assert not errors, errors
    print('PASS no unexpected console warnings or errors')
    browser.close()
