"""Keep provider tests offline, regardless of a developer's writer configuration."""

import httpx
import pytest


@pytest.fixture(autouse=True)
def offline(monkeypatch):
    def unexpected_request(*args, **kwargs):
        pytest.fail("Use a mocked transport for provider requests")

    monkeypatch.setattr(httpx.HTTPTransport, "handle_request", unexpected_request)
    for option in ("COMMERCIAL", "REGIONAL", "AIR", "RADAR", "FORECAST", "TILES"):
        monkeypatch.delenv("MAUSAM_" + option, raising=False)
