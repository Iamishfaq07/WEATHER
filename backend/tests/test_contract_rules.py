import re
from pathlib import Path

import httpx
import pytest

from backend import transport
from backend.decisions import LEVELS, PLACES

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


def test_english_only_clients():
    for path in ("apps/mobile/assets","apps/web/app"):
        assert not (root/path/"phrases.json").exists()
    for path in ("apps/mobile/lib","apps/web/app"):
        for file in (root/path).rglob("*"):
            if file.suffix in (".dart",".tsx"):
                assert not re.search(r"[\u0600-\u06ff\u0900-\u097f]",file.read_text()),file
