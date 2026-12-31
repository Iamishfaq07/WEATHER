# ruff: noqa: F811
"""End-stamped planning, optional evidence and temperature fidelity. No HTTP."""

from datetime import UTC, datetime, timedelta
from io import BytesIO

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from backend import evidence, pilot
from backend.decisions import HOUR
from backend.field import guide, recent, snow_scenarios, track_updates
from backend.main import app, snapshot
from backend.tests.test_pilot import midnight, now, sample  # noqa: F401


def test_same_place_out_and_back():
    m = snapshot("srinagar")
    plan = m.field_guide.departures[2]
    assert plan.delay == 6
    assert m.travel_hours[8].precipitation_mm == 0
    assert m.travel_hours[9].precipitation_mm == 1.6
    assert plan.suggested[1] == 1  # 11 AM return ends at 6 PM, before accumulation
    for choice in m.field_guide.departures:
        assert len(choice.suggested) == 24
        assert all(
            1 <= j <= 24 and abs(i - j) <= 2 for i, j in enumerate(choice.suggested, 1)
        )
    m.travel_hours[1].condition = "storm"
    assert guide(m).departures[2].suggested[1] == 2
    m.travel_hours[1].condition = "sunny"
    m.travel_hours[1].visibility_m = 100
    assert guide(m).departures[2].suggested[1] == 2
    m.travel_hours[3].time += HOUR
    with pytest.raises(ValueError):
        guide(m)


def test_actual_temperature_before_rounding(sample):
    sample["hourly"]["temperature_2m"][23:25] = [0.4, 6.9]
    sample["hourly"]["temperature_2m"][25:48] = [7] * 23
    m = pilot.normalize("srinagar", sample, now)
    assert m.hourly[0].temperature == 0 and m.hourly[0].temperature_c == 0.4
    assert not m.decisions.frost and m.field_guide.freeze_hours == 0
    assert m.field_guide.chill_hours == m.decisions.chill_hours == 2
    assert m.field_guide.low_c == 0.4
    assert all(
        a.light_at < b.light_at
        for a, b in zip(m.field_guide.morning, m.field_guide.morning[1:])
    )
    assert m.field_guide.morning[0].light_at.astimezone(pilot.IST).day == 13


def test_quarter_hour_is_distinct(sample):
    sample.update(
        current={
            "time": "2026-06-12T23:45",
            "temperature_2m": 5.2,
            "apparent_temperature": 2.3,
            "interval": 900,
        },
        current_units={
            "time": "iso8601",
            "temperature_2m": "°C",
            "apparent_temperature": "°C",
            "interval": "seconds",
        },
    )
    assert recent(sample, now).temperature_c == 5.2
    m = pilot.normalize("srinagar", sample, now)
    assert m.hourly[0].temperature == 0 and m.recent.temperature_c == 5.2
    sample["current"]["time"] = "2026-06-12T23:30"
    assert pilot.normalize("srinagar", sample, now).recent is None
    sample["current_units"]["temperature_2m"] = "°F"
    with pytest.raises(ValueError):
        recent(sample, now)


def test_distribution_uses_totals_and_keeps_dry_members(sample):
    point = pilot.POINTS["srinagar"]
    hours = sample["hourly"] = {"time": sample["hourly"]["time"][:72]}
    for i in range(51):
        name = "snowfall" if i == 0 else f"snowfall_member{i:02}"
        sample["hourly_units"][name] = "cm"
        hours[name] = [0.0] * 72
        hours[name][23] = 100  # outside interval
        if i >= 21:
            hours[name][24 + i % 24] = 1
    a = snow_scenarios(sample, point, midnight + 23 * HOUR, now)
    assert (a.complete, a.above_one_cm, a.p10_cm, a.median_cm, a.p90_cm) == (
        51,
        30,
        0,
        1,
        1,
    )
    for i in range(1, 7):
        hours[f"snowfall_member{i:02}"][32] = None
    with pytest.raises(ValueError, match="Insufficient"):
        snow_scenarios(sample, point, midnight + 23 * HOUR, now)
    sample["hourly_units"]["snowfall"] = "mm"
    with pytest.raises(ValueError, match="shape"):
        snow_scenarios(sample, point, midnight + 23 * HOUR, now)


def test_stability_uses_same_hours_and_replaces_duplicate():
    m = snapshot("srinagar")
    rows = m.travel_hours
    history, first = track_updates(m, rows, [])
    assert first is None
    history, again = track_updates(m, rows, history)
    assert again is None and len(history) == 1
    m.as_of += 3 * HOUR
    rows[9].precipitation_mm = 2.3
    _, match = track_updates(m, rows[3:], history)
    assert (match.minimum_mm, match.maximum_mm, match.count) == (1.6, 2.3, 2)


def test_airport_identity_age_and_coordinate_checks():
    row = {
        "icaoId": "VISR",
        "obsTime": now.timestamp(),
        "lat": 33.99,
        "lon": 74.77,
        "temp": -2,
    }
    for change in [
        {"temp": None},
        {"lat": 32},
        {"icaoId": "VIXX"},
        {"obsTime": now.timestamp() + 1},
        {"obsTime": now.timestamp() - 5400},
    ]:
        assert not evidence.observations([row | change], now)
    assert evidence.observations([row], now)["srinagar"].kind == "observed"


def test_snow_image_reads_local_validated_png(tmp_path, monkeypatch):
    monkeypatch.setattr(pilot, "STORE", tmp_path)
    day = datetime.now(UTC).date() - timedelta(days=1)
    path = tmp_path / f"ndsi-{day}.png"
    url = f"/pilot/snow/{day}.png"
    client = TestClient(app)
    assert client.get(url).status_code == 404
    path.write_bytes(b"corrupt")
    assert client.get(url).status_code == 404
    for size in [128, 256]:
        buf = BytesIO()
        Image.new("RGBA", (size, size), "white").save(buf, format="PNG")
        path.write_bytes(buf.getvalue())
        assert client.get(url).status_code == (200 if size == 256 else 404)


def test_legacy_snapshot_and_mismatched_planner(sample):
    m = pilot.normalize("srinagar", sample, now)
    client = TestClient(app)
    pilot.save("srinagar", m.model_dump_json(exclude={"field_guide"}))
    assert client.get("/pilot/weather/srinagar").status_code == 200
    m.field_guide.departures[0].suggested[0] = 23
    pilot.save("srinagar", m.model_dump_json())
    assert client.get("/pilot/weather/srinagar").status_code == 503
