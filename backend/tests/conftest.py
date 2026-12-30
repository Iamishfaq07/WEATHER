"""Keep provider tests offline, regardless of a developer's writer configuration."""

import httpx
import httpx2
import pytest


@pytest.fixture(autouse=True)
def offline(monkeypatch):
    def unexpected_request(*args, **kwargs):
        pytest.fail("Use a mocked transport for provider requests")

    monkeypatch.setattr(httpx.HTTPTransport, "handle_request", unexpected_request)
    monkeypatch.setattr(httpx2.HTTPTransport, "handle_request", unexpected_request)
    for option in ("COMMERCIAL", "REGIONAL", "AIR", "RADAR", "FORECAST", "TILES"):
        monkeypatch.delenv("MAUSAM_" + option, raising=False)
    for name in ("ANTHROPIC_API_KEY", "MAUSAM_PROXY", "MAUSAM_ASK_PER_HOUR", "MAUSAM_ASK_PER_DAY"):
        monkeypatch.delenv(name, raising=False)
