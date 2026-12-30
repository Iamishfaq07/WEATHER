import json
import re
from pathlib import Path

import httpx
import pytest

from backend import transport
from backend.decisions import LEVELS, PLACES
from backend.main import snapshot

root = Path(__file__).resolve().parents[2]


def test_places_match():
    towns = set(PLACES) - set(LEVELS[1:])
    for path, start, end in [
        ("apps/web/app/Atlas.tsx", "const towns = [", "]"),
        ("apps/mobile/lib/weather.dart", "const region = [", "]"),
        (
            "apps/mobile/ios/Glances/ForecastCard.swift",
            '["Jammu",',
            "].contains(value.city)",
        ),
    ]:
        content = (root / path).read_text()
        block = start + content.split(start)[1].split(end)[0]
        assert set(re.findall(r"""['"]([a-z]+)['"]""", block.lower())) == towns


def test_retry_backoff_and_throttle(monkeypatch):
    waits = []
    monkeypatch.setattr(transport.time, "sleep", waits.append)
    monkeypatch.setattr(transport, "blocked", {})
    with httpx.Client(
        transport=httpx.MockTransport(lambda req: httpx.Response(503))
    ) as c:
        with pytest.raises(httpx.HTTPStatusError):
            transport.get(c, "https://example.invalid")
    assert waits == [0.25, 0.5]
    with httpx.Client(
        transport=httpx.MockTransport(
            lambda req: httpx.Response(429, headers={"Retry-After": "90"})
        )
    ) as c:
        with pytest.raises(httpx.HTTPStatusError):
            transport.get(c, "https://example.invalid")
        with pytest.raises(OSError):
            transport.get(c, "https://example.invalid")


def test_phrase_coverage():
    table = json.loads((root / "fixtures/phrases.json").read_text())
    pattern = re.compile(
        r"(?<![a-zA-Z])(?:"
        + "|".join(map(re.escape, sorted(table, key=len, reverse=True)))
        + r")(?![a-zA-Z₀-₉])"
    )
    cases = []
    for name in ("srinagar", "jammu"):
        for c in snapshot(name).cards:
            cases.extend([c.title, c.imperial_title, c.source, *c.lines, *c.imperial])
    for file, start, end in [
        ("outlook", "enum Topic {", "const Topic("),
        ("reminders", "enum Preset {", "const Preset("),
        ("companion", "for (final s in [", "])"),
    ]:
        text = (
            (root / f"apps/mobile/lib/{file}.dart")
            .read_text()
            .split(start)[1]
            .split(end)[0]
        )
        cases.extend(re.findall("'([^']+)'", text))
    cases.extend(
        re.findall(
            r'word\("([^"]+)"\)',
            "".join(
                f.read_text()
                for f in (root / "apps/mobile/ios/Glances").glob("*.swift")
            ),
        )
    )
    allowed = {k.title() for k in PLACES} | set(
        "IST mm cm ft in km mph mi US AQI CAMS CPCB PM CC BY Open Meteo UV IMD SACHET NH JK Mausam".split()
    )
    for i in range(2):
        failures = set()
        for text in cases:
            output = pattern.sub(lambda m: table[m[0]][i], text)
            failures.update(set(re.findall("[a-zA-Z]{2,}", output)) - allowed)
        assert not failures, sorted(failures)
