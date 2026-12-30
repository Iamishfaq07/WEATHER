"""Offline pilot API mocks for the local production web build."""

import sys
import json
from pathlib import Path
from shutil import which

from playwright.sync_api import expect, sync_playwright

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=which("chromium"))
    page = browser.new_page(viewport={"width": 390, "height": 840}, reduced_motion="reduce")
    errors = []
    page.on("pageerror", lambda err: errors.append(str(err)))
    page.clock.install()
    page.route("**/api/pilot/weather/jammu", lambda route: route.fulfill(status=503))
    mock = Path(sys.argv[1])
    page.route(
        "**/api/pilot/weather/srinagar",
        lambda route: route.fulfill(
            path=mock / "synthetic-estimate.json", content_type="application/json"
        ),
    )
    page.route(
        "**/api/pilot/radar",
        lambda route: route.fulfill(
            path=mock / "synthetic-radar.json", content_type="application/json"
        ),
    )
    page.route("**/api/pilot/radar/*.png", lambda route: route.fulfill(status=503))
    page.goto("http://localhost:3000")
    page.locator(".pilotLink").click()
    cards = page.locator(".pilot .decisions")
    for phrase in [
        "CAMS model estimate, not a CPCB station",
        "Snow expected around",
        "Expected snow by place",
        "Estimated 0 °C level",
        "Mausam JK model outlook",
        "Elevated particles expected",
    ]:
        expect(cards).to_contain_text(phrase)
    atlas = page.locator(".pilot .atlas")
    cards.get_by_role("button", name="اردو", exact=True).click()
    expect(atlas).to_have_attribute("dir", "rtl")
    expect(atlas).to_contain_text("needs native review")
    expect(atlas.locator(".atlasGrid")).to_have_attribute("dir", "ltr")
    cards.get_by_role("button", name="English", exact=True).click()
    expect(atlas).to_have_attribute("dir", "ltr")
    cards.get_by_text("Farmer", exact=True).click()
    expect(cards).not_to_contain_text("Expected snow by place")
    expect(cards).to_contain_text("Mausam JK model outlook")
    cards.get_by_text("Show all", exact=True).click()
    expect(cards).not_to_contain_text("Forecast vs later model")
    cards.get_by_text("Model comparison", exact=True).click()
    expect(cards).to_contain_text("Forecast vs later model")
    cards.locator('input[type=date]').fill('2099-02-10')
    expect(cards).to_contain_text("No climate odds")
    cards.get_by_text("Tourist", exact=True).click()
    cards.get_by_text("7 days", exact=True).click()
    expect(cards).to_contain_text("33.6 cm")
    radar = page.locator(".radar")
    expect(radar).to_contain_text("Weather data by RainViewer")
    expect(radar).to_contain_text("Radar images disabled")
    expect(radar.get_by_role("slider")).to_have_count(0)
    expect(radar.get_by_role("button", name="Play")).to_have_count(0)
    expect(radar).to_contain_text("min ago")
    assert page.evaluate("document.documentElement.scrollWidth <= innerWidth")
    manifest = json.loads((mock / "synthetic-radar.json").read_text())
    manifest.update(tiles_available=True, tile_times=[f["time"] for f in manifest["frames"]])
    page.route("**/api/pilot/radar", lambda route: route.fulfill(json=manifest))
    radar.get_by_role("button", name="Retry").click()
    expect(radar).to_contain_text("Frame unavailable")
    expect(radar.get_by_role("slider")).to_have_count(0)
    tile = page.evaluate("""() => {
      const el = document.createElement('canvas');
      el.width = el.height = 256;
      el.getContext('2d').fillRect(110,60,15,22);
      return el.toDataURL().split(',')[1];
    }""")
    import base64
    page.route("**/api/pilot/radar/*.png", lambda route:route.fulfill(body=base64.b64decode(tile),content_type="image/png"))
    radar.get_by_role("button", name="Retry").click()
    expect(radar).to_contain_text("40 dBZ · moderate")
    expect(radar).to_contain_text("NOW")
    slider=radar.get_by_role("slider")
    before=slider.get_attribute("aria-valuetext")
    slider.press("ArrowLeft")
    expect(slider).not_to_have_attribute("aria-valuetext",before)
    expect(radar.get_by_role("button", name="Play")).to_have_attribute("aria-pressed","false")
    page.context.set_offline(True)
    page.clock.fast_forward(3700000)
    expect(page.locator(".pilot")).to_contain_text("Decisions unavailable")
    expect(cards).to_have_count(0)
    expect(page.locator(".pilot")).to_contain_text("Stale · retrieved")
    page.context.set_offline(False)
    page.get_by_role("combobox").select_option("jammu")
    expect(page.locator(".pilot h1")).to_contain_text("JAMMU")
    expect(page.locator(".pilot")).to_contain_text("Refresh unavailable")
    expect(page.locator(".pilotHero")).to_have_count(0)
    assert not errors, errors
    print("Mock pilot cards, radar clock, motion, weekly amounts, offline expiry passed")
    browser.close()
