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
    result = dict(
        latitude=34.06,
        longitude=74.81,
        elevation=1589,
        utc_offset_seconds=19800,
        timezone="Asia/Kolkata",
    )
    for key, fields, step in [("hourly", pilot.HOURLY, 1), ("daily", pilot.DAILY, 24)]:
        count = 168 // step
        result[key + "_units"] = {
            "time": "iso8601",
            **{k: v[0] for k, v in fields.items()},
        }
        result[key] = {k: [0] * count for k in fields}
        result[key]["time"] = [
            (midnight + timedelta(hours=i * step)).strftime(
                "%Y-%m-%dT%H:%M" if step == 1 else "%Y-%m-%d"
            )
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


@pytest.mark.parametrize(
    "mutation",
    ["location", "offset", "unit", "gap", "order", "missing", "code", "range"],
)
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
    monkeypatch.setenv("MAUSAM_RADAR", "0")  # isolate the two forecast requests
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
        assert (
            params["end_date"] == "2026-06-20"
        )  # Eight calendar days for rolling 168 hours
    assert (
        pilot.Estimate.model_validate_json((pilot.STORE / "srinagar.json").read_text())
        == saved
    )
    assert saved.valid_until == rollover


def air():
    return dict(
        latitude=34.06,
        longitude=74.8,
        timezone="Asia/Kolkata",
        utc_offset_seconds=19800,
        hourly_units={"time": "iso8601", **{k: v[0] for k, v in pilot.AIR.items()}},
        hourly={
            "time": [
                (midnight + timedelta(hours=i)).strftime("%Y-%m-%dT%H:%M")
                for i in range(72)
            ],
            **{k: list(range(72)) for k in pilot.AIR},
        },
    )


def test_totals_and_optional_height(sample):
    h = sample["hourly"]
    h["rain"][23], h["snowfall"][23], h["precipitation"][23] = 1.24, 2.26, 6
    h["cloud_cover"][23] = 72
    sample["daily"]["snowfall_sum"][0] = 4.55
    assert pilot.normalize("srinagar", sample, now).freezing_level_m is None
    sample["hourly_units"]["freezing_level_height"] = "m"
    h["freezing_level_height"] = [1800] * 168
    m = pilot.normalize("srinagar", sample, now)
    assert (
        m.rain_mm,
        m.snowfall_cm,
        m.precipitation_mm,
        m.freezing_level_m,
        m.cloud_cover,
    ) == (
        1.2,
        2.3,
        6,
        1800,
        72,
    )
    assert m.daily[0].cloud_cover == 3 and m.daily[0].snowfall_cm == 4.5
    assert m.hourly[0].freezing_level_m == 1800
    for key in [
        "rain",
        "snowfall",
        "precipitation",
        "cloud_cover",
        "freezing_level_height",
    ]:
        old = sample["hourly_units"][key]
        sample["hourly_units"][key] = "in"
        with pytest.raises(ValueError):
            pilot.normalize("srinagar", sample, now)
        sample["hourly_units"][key] = old


@pytest.mark.parametrize("problem", ["missing", "gap", "unit", "offline", "ok"])
def test_optional_air(sample, monkeypatch, problem):
    from copy import deepcopy

    class Clock(datetime):
        @classmethod
        def now(cls, tz):
            return now.astimezone(tz)

    def reply(request):
        q = request.url.params
        jammu = q["latitude"].startswith("32")
        if request.url.host.startswith("air-"):
            assert (
                q["forecast_days"] == "3"
                and "start_date" not in q
                and "end_date" not in q
            )
            a = air()
            if problem == "offline":
                return pilot.httpx.Response(503)
            if problem == "gap":
                a["hourly"]["time"][1] = a["hourly"]["time"][0]
            if problem == "unit":
                a["hourly_units"]["pm10"] = "mg"
            if problem == "missing":
                a["hourly"]["us_aqi"][-1] = None
        else:
            a = deepcopy(sample)
        if jammu:
            a.update(latitude=32.75, longitude=74.86)
        return pilot.httpx.Response(200, json=a)

    mock = pilot.httpx.Client(transport=pilot.httpx.MockTransport(reply))
    monkeypatch.setattr(pilot.httpx, "Client", lambda **kw: mock)
    monkeypatch.setattr(pilot, "datetime", Clock)
    monkeypatch.setenv("MAUSAM_RADAR", "0")
    assert pilot.refresh() == 0
    result = client.get("/pilot/weather/srinagar").json()
    assert result["kind"] == "model_estimate"
    aq = result["air_quality"]
    if problem == "ok":
        assert (
            len(aq["hourly"]) == 24
            and aq["pm2_5"] == 23
            and aq["hourly"][-1]["pm10"] == 46
        )
        assert aq["label"] == "CAMS model estimate, not a CPCB station"
        aq["pm2_5"] += 1
        with pytest.raises(ValueError, match="Air timeline"):
            pilot.Estimate.model_validate(result)
    else:
        assert aq is None


def test_past_only(sample):
    assert client.get("/pilot/radar").status_code == 503
    raw = {
        "host": "https://tilecache.rainviewer.com",
        "radar": {
            "past": [{"time": int(now.timestamp()), "path": "/v2/radar/123"}],
            "nowcast": [{}],
        },
    }
    pilot.save("radar", pilot.radar_manifest(raw, now).model_dump_json())
    result = client.get("/pilot/radar").json()
    assert (
        result["frames"] == raw["radar"]["past"]
        and result["kind"] == "radar_observation"
    )
    raw["radar"]["past"][0]["time"] += 60
    with pytest.raises(ValueError):
        pilot.radar_manifest(raw, now)


def test_guard(monkeypatch):
    monkeypatch.setenv("MAUSAM_COMMERCIAL", "1")
    with pytest.raises(RuntimeError):
        pilot.refresh()


def test_radar_tile_reads_are_local(sample):
    import zlib

    from backend.radar import png

    def chunk(key, body=b""):
        return (
            len(body).to_bytes(4, "big")
            + key
            + body
            + zlib.crc32(key + body).to_bytes(4, "big")
        )

    stamp = int(now.timestamp())
    manifest = pilot.radar_manifest(
        {
            "host": "https://tilecache.rainviewer.com",
            "radar": {"past": [{"time": stamp, "path": "/v2/radar/123"}]},
        },
        now,
    )
    pilot.save("radar", manifest.model_dump_json())
    route = f"/pilot/radar/{stamp}.png"
    assert client.get(route).status_code == 503
    assert client.get(f"/pilot/radar/{stamp + 1}.png").status_code == 404
    header = chunk(b"IHDR", b"\0\0\1\0" * 2 + bytes([8, 0, 0, 0, 0]))
    img = (
        b"\x89PNG\r\n\x1a\n"
        + header
        + chunk(b"IDAT", zlib.compress(bytes(257 * 256)))
        + chunk(b"IEND")
    )
    with pytest.raises(ValueError):
        png(img[:-1])

    def reply(request):
        assert request.url.path.endswith("/256/7/90/51/2/1_1.png")
        return pilot.httpx.Response(200, content=img)

    with pilot.httpx.Client(transport=pilot.httpx.MockTransport(reply)) as fake:
        assert pilot.cache_tiles(fake, pilot.STORE, manifest) == 1
    pilot.save("radar", manifest.model_dump_json())
    assert client.get("/pilot/radar").json()["tiles_available"]
    assert client.get(route).content == img

    # A transparent tile is a valid past response but supplies no visible map.
    blank = (b"\x89PNG\r\n\x1a\n"
             + chunk(b"IHDR", b"\0\0\1\0" * 2 + bytes([8, 6, 0, 0, 0]))
             + chunk(b"IDAT", zlib.compress(bytes(1025 * 256)))
             + chunk(b"IEND"))
    (pilot.STORE / "tiles" / f"{stamp}.png").write_bytes(blank)
    assert not client.get("/pilot/radar").json()["tiles_available"]
    assert client.get(route).status_code == 503
    with pilot.httpx.Client(transport=pilot.httpx.MockTransport(lambda _: pytest.fail("unexpected refetch"))) as fake:
        assert pilot.cache_tiles(fake, pilot.STORE, manifest) == 1
        assert not manifest.tiles_available and not manifest.tile_times


def test_regional_rolling_horizons_and_history(sample):
    for key, step, start in [("daily", 24, 7), ("hourly", 1, 168)]:
        for name, values in sample[key].items():
            values.extend(
                [values[-1]] * (24 // step)
                if name != "time"
                else [
                    (midnight + timedelta(hours=(start + i) * step)).strftime(
                        "%Y-%m-%d" if step == 24 else "%Y-%m-%dT%H:%M"
                    )
                    for i in range(24 // step)
                ]
            )
    sample["hourly"]["snowfall"] = [1.0] * 192
    model, rows = pilot.decode("srinagar", sample, now)
    site, _ = pilot.archive(model, rows)
    assert site.snow24 == 24 and site.snow7 == 168
    assert len(model.travel_hours) == 48 and model.travel_hours[0] == model.hourly[0]
    assert site.previous24 is None


def test_history_compares_the_same_target_hours(sample):
    start = now - timedelta(hours=6)
    sample["hourly"]["snowfall"] = [1] * 168
    first, rows = pilot.decode("srinagar", sample, start)
    pilot.archive(first, rows)
    sample["hourly"]["snowfall"] = [0] * 168
    latest, rows = pilot.decode("srinagar", sample, now)
    site, comparison = pilot.archive(latest, rows)
    assert site.previous24 == 24 and site.snow24 == 0
    assert comparison.samples == 1 and comparison.mean_absolute_error_c is None
    assert comparison.earlier_snow_cm == 1 and comparison.revised_snow_cm == 0
    assert not any("recorded" in line for c in latest.cards for line in c.lines)


def test_air_micro_unit_alias_and_wrong_timezone():
    raw = air()
    raw["hourly_units"]["pm2_5"] = "μg/m³"
    start = now.replace(minute=30) - timedelta(hours=1)
    assert pilot.air_quality(raw, now, pilot.POINTS["srinagar"], start).pm2_5 == 23
    raw["timezone"] = "UTC"
    with pytest.raises(ValueError):
        pilot.air_quality(raw, now, pilot.POINTS["srinagar"], start)


def test_store_health_and_writer_exclusion(sample, monkeypatch):
    class Clock(datetime):
        @classmethod
        def now(cls, tz):
            return now.astimezone(tz)

    monkeypatch.setattr(pilot, "datetime", Clock)
    assert (
        client.get("/pilot/status").json()["places"]["srinagar"]["state"]
        == "unavailable"
    )
    pilot.publish("srinagar", sample, now - timedelta(minutes=32))
    response = client.get("/pilot/status")
    assert response.headers["cache-control"] == "no-store"
    assert response.json()["places"]["srinagar"]["state"] == "stale"
    assert response.json()["radar"]["state"] == "unavailable"
    with pilot.writer_lock(), pytest.raises(RuntimeError, match="Another pilot writer"):
        with pilot.writer_lock():
            pass
    with pilot.writer_lock():
        assert pilot.STORE.is_dir()


def test_regional_series_and_clock(sample):
    from backend.decisions import Site

    m = pilot.normalize("srinagar", sample, now)
    s = m.decisions.sites[0]
    assert (s.latitude, s.longitude) == pilot.POINTS["srinagar"]
    assert len(s.series) == 25 and s.series[0].time == m.as_of
    raw = s.model_dump()
    raw["series"][1]["time"] = m.as_of
    with pytest.raises(ValueError):
        Site.model_validate(raw)
    demo = client.get("/weather/srinagar").json()
    assert len(demo["decisions"]["sites"]) == 10
    for site in demo["decisions"]["sites"]:
        assert sum(h["snowfall_cm"] for h in site["series"][1:]) == site["snow24"]


def test_store_rejects_mixed_issue_hours(sample):
    model = pilot.normalize("srinagar", sample, now)
    site = model.decisions.sites[0]
    site.retrieved_at -= timedelta(hours=2)
    for h in site.series:
        h.time -= timedelta(hours=2)
    pilot.save(model.place_id, model.model_dump_json())
    assert client.get("/pilot/weather/srinagar").status_code == 503
    assert (
        client.get("/pilot/status").json()["places"]["srinagar"]["state"]
        == "unavailable"
    )


def test_air_ist_midnight_rollover_and_six_hour_cache():
    start = midnight + timedelta(days=1)
    received = start + timedelta(minutes=8)
    point = pilot.POINTS["srinagar"]
    raw = air()
    product = pilot.air_quality(raw, received, point, start)
    assert (
        product.retrieved_at == received
        and product.valid_until == start + timedelta(hours=1)
    )
    assert product.pm2_5 == 24 and product.hourly[-1].pm10 == 47
    assert product.hourly[0].time == start
    with pytest.raises(ValueError):
        pilot.air_quality(raw, received, point, start + timedelta(minutes=1))
    with pytest.raises(ValueError):
        pilot.air_quality(
            raw, start + timedelta(hours=6), point, start + timedelta(hours=6)
        )
    raw["hourly"]["time"][11] = raw["hourly"]["time"][10]
    with pytest.raises(ValueError):
        pilot.air_quality(raw, received, point, start)


def test_stale_headers_and_tampered_cards(sample):
    assert client.get("/pilot/status").status_code == 503
    m = pilot.publish("srinagar", sample, now)
    response = client.get("/pilot/weather/srinagar")
    assert (
        response.headers["x-forecast-expired"]
        == str(datetime.now(UTC) >= m.valid_until).lower()
    )
    assert m.decisions.present_places == 1 and m.decisions.expected_places == 8
    assert "7 of 8" in next(c for c in m.cards if c.key == "snow24").lines[0]
    m.cards[0].title = "Incorrect"
    pilot.save("srinagar", m.model_dump_json())
    assert client.get("/pilot/weather/srinagar").status_code == 503


def test_current_hour_amount_and_signal(sample):
    sample["hourly"]["snowfall"][23] = 0.4
    m = pilot.normalize("srinagar", sample, now)
    assert "snow 0.4 cm" in m.cards[0].title and "No measurable" not in m.cards[0].title
    sample["hourly"]["snowfall"][23] = 0
    sample["hourly"]["precipitation_probability"][23] = 55
    assert "signal only" in pilot.normalize("srinagar", sample, now).cards[0].title


def test_adjacent_issue_keeps_own_clock(sample):
    m = pilot.normalize("srinagar", sample, now)
    s = m.decisions.sites[0]
    s.retrieved_at -= timedelta(hours=1)
    for h in s.series:
        h.time -= timedelta(hours=1)
    m.cards = pilot.cards(m)
    pilot.save(m.place_id, m.model_dump_json())
    assert client.get("/pilot/weather/srinagar").status_code == 200


def test_bad_manifest_degrades_writer(sample, monkeypatch):
    monkeypatch.setenv("MAUSAM_FORECAST", "0")
    monkeypatch.setattr(pilot, "fetch", lambda *args: {})
    assert pilot.refresh() == 1
    assert (pilot.STORE / "health.json").exists()


def test_air_and_tile_failures_are_negatively_cached(sample, monkeypatch):
    calls = []

    def reply(request):
        calls.append(request.url.host)
        return pilot.httpx.Response(404)

    model = pilot.normalize("srinagar", sample, now)
    pilot.STORE.mkdir(exist_ok=True)
    manifest = pilot.radar_manifest(
        dict(
            host="https://tilecache.rainviewer.com",
            radar=dict(past=[dict(time=int(now.timestamp()), path="/v2/radar/demo")]),
        ),
        now,
    )
    with pilot.httpx.Client(transport=pilot.httpx.MockTransport(reply)) as fake:
        for _ in range(2):
            assert pilot.air_for(fake, model) is None
            assert pilot.cache_tiles(fake, pilot.STORE, manifest) == 0
    assert len(calls) == 2


@pytest.mark.parametrize("field", ["rain_mm", "precipitation_mm", "cloud_cover", "snowfall_cm",
                                    "humidity", "visibility_m", "freezing_level_m", "daily"])
def test_reject_inconsistent_summary(sample, field):
    raw = pilot.normalize("srinagar", sample, now).model_dump()
    if field == "daily":
        raw["daily"][1]["start"] += timedelta(hours=1)
    else:
        raw[field] = (raw[field] or 0) + 1
    with pytest.raises(ValueError, match="timelines disagree"):
        pilot.Estimate.model_validate(raw)


def test_cloud_is_instantaneous_but_rain_is_hour_ending():
    from backend.main import forecast

    onset, following = forecast("srinagar", 2)[8:10]
    assert onset.condition == "rain" and onset.cloud_cover == 92
    assert onset.rain_mm == 0 and following.rain_mm == 1.6
