"""Run against the production server on localhost:3000 with Playwright and Chromium."""
from shutil import which
from playwright.sync_api import sync_playwright, expect

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=which('chromium'))
    page = browser.new_page()
    errors = []
    page.on('pageerror', lambda error: errors.append(str(error)))
    page.goto('http://localhost:3000')
    expect(page.locator('footer')).to_contain_text('Demo synced')
    for width in [320, 390, 768, 1024, 1440]:
        page.set_viewport_size({'width': width, 'height': 840})
        assert page.evaluate('document.documentElement.scrollWidth <= innerWidth')
    planner = page.locator('.decisions')
    page.set_viewport_size({'width': 320, 'height': 840})
    for label, direction, heading in [
        ('اردو', 'rtl', 'دن کی منصوبہ بندی'),
        ('हिन्दी', 'ltr', 'दिन की योजना'),
        ('English', 'ltr', 'Plan the day'),
    ]:
        planner.get_by_role('button', name=label, exact=True).click()
        expect(planner).to_have_attribute('dir', direction)
        expect(planner).to_contain_text(heading)
        if label != 'English':
            expect(planner).to_contain_text('needs native review')
        assert page.evaluate('document.documentElement.scrollWidth <= innerWidth')
    page.set_viewport_size({'width': 1440, 'height': 840})
    page.get_by_label('Later hours').click()
    expect(page.get_by_label('Earlier hours')).to_be_enabled()
    page.locator('.hour').nth(8).click()
    expect(page.locator('.hero.rain .showers')).to_be_visible()
    drop = page.locator('.showers i').first
    expect(drop).to_have_css('animation-name', 'rain')
    page.emulate_media(reduced_motion='reduce')
    expect(drop).to_have_css('animation-name', 'none')
    page.locator('.hour').nth(14).click()
    expect(page.locator('.hero.night .current b')).to_have_text('Clear')
    page.get_by_text('Back to now').click()
    expect(page.locator('.hero.partly')).to_be_visible()
    page.get_by_text('Forecast changes').click()
    expect(page.locator('.changes')).to_contain_text('Cloudy → Rain')
    page.locator('h1 button').click()
    page.get_by_text('Jammu · Jammu division').click()
    expect(page.locator('h1')).to_have_text('Jammu')
    page.get_by_label('Settings').click()
    page.get_by_text('Fahrenheit').click()
    page.get_by_label('Close', exact=True).click()
    expect(page.locator('.current strong')).to_have_text('81°F')
    page.get_by_role('navigation').get_by_text('Alerts').click()
    expect(page.get_by_text('Exercise history')).to_be_visible()
    page.get_by_text('JK Live').click()
    expect(page.locator('article')).to_contain_text('Tawi')
    page.wait_for_function('!!navigator.serviceWorker.controller', timeout=12000)
    page.context.set_offline(True)
    page.reload()
    expect(page.locator('footer')).to_contain_text('Offline')
    expect(page.locator('h1')).to_have_text('Jammu')
    expect(page.locator('.current strong')).to_have_text('81°F')
    page.context.set_offline(False)
    expect(page.locator('footer')).to_contain_text('Demo synced')
    assert not errors, errors
    browser.close()
    print('Desktop, mobile and offline smoke checks passed')
