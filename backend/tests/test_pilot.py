from datetime import UTC, datetime, timedelta

import pytest
from fastapi.testclient import TestClient

from backend import pilot
from backend.main import app

client = TestClient(app)
now = datetime(2026, 6, 12, 18, 29, tzinfo=UTC)
midnight = now.astimezone(pilot.IST).replace(hour=0, minute=0)


@pytest.fixture
def sample(tmp_path, monkeypatch):
    monkeypatch.setattr(pilot, "STORE", tmp_path)
    result = dict(latitude=34.06, longitude=74.81, elevation=1589,
                  utc_offset_seconds=19800, timezone="Asia/Kolkata")
    for key, fields, step in [
        ("hourly", pilot.HOURLY, 1),
        ("daily", pilot.DAILY, 24)
    ]:
        count = 168 // step
        result[key + "_units"] = {"time": "iso8601", **{k: v[0] for k, v in fields.items()}}
        result[key] = {k: [0] * count for k in fields}
        result[key]["time"] = [
            (midnight + timedelta(hours=i * step)).strftime("%Y-%m-%dT%H:%M" if step == 1 else "%Y-%m-%d")
            for i in range(count)
        ]
    result["hourly"]["weather_code"][23] = 85
    result["hourly"]["visibility"][23] = 3420
    return result


def test_real_model_route_is_separate(sample):
    assert client.get("/pilot/weather/leh").status_code == 404
    assert client.get("/pilot/weather/jammu").status_code == 503
    assert client.get("/weather/jammu").json()["demo"] is True
    pilot.publish("srinagar", sample, now)
    response = client.get("/pilot/weather/srinagar")
    assert response.headers["cache-control"] == "no-store"
    data = response.json()
    assert data["demo"] is False and "exercise_history" not in data
    assert data["hourly"][0]["condition"] == "snow" and data["hourly"][0]["night"]
    assert data["visibility"] == 3.4
    assert data["valid_until"] == "2026-06-12T18:30:00Z"
    assert data["hourly"][-1]["time"] == "2026-06-13T16:30:00Z"
    assert data["daily"][0]["start"] == "2026-06-11T18:30:00Z"


@pytest.mark.parametrize("mutation", ["location", "offset", "unit", "gap", "order", "missing", "code", "range"])
def test_invalid_fetch_never_overwrites_saved_values(sample, mutation):
    pilot.publish("srinagar", sample, now)
    path = pilot.STORE / "srinagar.json"
    old = path.read_bytes()
    if mutation == "location":
        sample["latitude"] = 40
    elif mutation == "offset":
        sample["utc_offset_seconds"] = 0
    elif mutation == "unit":
        sample["hourly_units"]["temperature_2m"] = "°F"
    elif mutation == "gap":
        sample["hourly"]["time"].pop()
    elif mutation == "order":
        sample["hourly"]["time"][23] = sample["hourly"]["time"][24]
    elif mutation == "missing":
        sample["hourly"]["temperature_2m"][0] = None
    elif mutation == "code":
        sample["daily"]["weather_code"][0] = 4
    elif mutation == "range":
        sample["daily"]["temperature_2m_max"][2] = -1
    with pytest.raises(ValueError):
        pilot.publish("srinagar", sample, now)
    assert path.read_bytes() == old


def test_worker_requests_local_dates_and_preserves_previous_day(sample, monkeypatch):
    # Reproduce a provider that still returns yesterday's series at local midnight.
    saved = pilot.publish("srinagar", sample, now)
    rollover = now + timedelta(minutes=1)

    class Clock(datetime):
        @classmethod
        def now(cls, tz):
            return rollover.astimezone(tz)

    requested = []

    def reply(request):
        requested.append(request.url.params)
        return pilot.httpx.Response(200, json=sample)

    mock = pilot.httpx.Client(transport=pilot.httpx.MockTransport(reply))
    monkeypatch.setattr(pilot.httpx, "Client", lambda **kwargs: mock)
    monkeypatch.setattr(pilot, "datetime", Clock)
    assert pilot.refresh() == 1
    assert len(requested) == 2
    for params in requested:
        assert params["start_date"] == "2026-06-13"
        assert params["end_date"] == "2026-06-19"
    assert pilot.Estimate.model_validate_json(
        (pilot.STORE / "srinagar.json").read_text()
    ) == saved
    assert saved.valid_until == rollover
