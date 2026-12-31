"""Opt-in Open-Meteo evaluation for the personal pilot.

Run one writer with python -m backend.pilot. HTTP reads never contact providers.
"""

import argparse
import json
import os
import tempfile
import time
from contextlib import contextmanager
from datetime import UTC, date, datetime, timedelta
from pathlib import Path
from typing import Literal

import httpx
from fastapi import APIRouter, HTTPException, Response
from pydantic import BaseModel, Field, model_validator

from backend.cards import Card, cards
from backend.decisions import PLACES, Decisions, decisions, score, site_summary
from backend.evidence import (
    AIRPORTS,
    AirportReading,
    SnowImage,
    airport_refresh,
    checked_image,
    snow_images,
)
from backend.field import (
    FieldGuide,
    Recent,
    SnowScenarios,
    guide,
    recent,
    snow_scenarios,
    track_updates,
)
from backend.products import (
    AIR,
    AIR_URL,
    IST,
    RADAR_URL,
    AirQuality,
    Radar,
    air_quality,
    check_block,
    local_day,
    radar_manifest,
)
from backend.radar import cache_tiles, png, visible
from backend.transport import get

POINTS = {k: v[:2] for k, v in PLACES.items()}
STORE = Path(os.environ.get("MAUSAM_STORE", ".pilot"))
URL = "https://api.open-meteo.com/v1/forecast"
HOURLY = {
    "rain": ("mm", 0, 1000),
    "precipitation": ("mm", 0, 1000),
    "snowfall": ("cm", 0, 500),
    "cloud_cover": ("%", 0, 100),
    "temperature_2m": ("°C", -90, 65),
    "weather_code": ("wmo code", 0, 99),
    "relative_humidity_2m": ("%", 0, 100),
    "apparent_temperature": ("°C", -120, 100),
    "wind_speed_10m": ("km/h", 0, 500),
    "wind_direction_10m": ("°", 0, 360),
    "uv_index": ("", 0, 40),
    "visibility": ("m", 0, 200000),
    "is_day": ("", 0, 1),
    "precipitation_probability": ("%", 0, 100),
}
FREEZING = {"freezing_level_height": ("m", -500, 12000)}
DAILY = {
    "rain_sum": ("mm", 0, 3000),
    "precipitation_sum": ("mm", 0, 3000),
    "snowfall_sum": ("cm", 0, 1500),
    "weather_code": HOURLY["weather_code"],
    "temperature_2m_max": HOURLY["temperature_2m"],
    "temperature_2m_min": HOURLY["temperature_2m"],
    "precipitation_probability_max": ("%", 0, 100),
}
CODES = {
    "sunny": (0, 1),
    "partly": (2,),
    "cloudy": (3,),
    "fog": (45, 48),
    "drizzle": (51, 53, 55),
    "freezing": (56, 57, 66, 67),
    "rain": (61, 63, 65, 80, 81, 82),
    "snow": (71, 73, 75, 77, 85, 86),
    "storm": (95, 96, 99),
}
SKY = {code: label for label, codes in CODES.items() for code in codes}
router = APIRouter()


class Amounts(BaseModel):
    rain_mm: float = Field(ge=0)
    precipitation_mm: float = Field(ge=0)
    snowfall_cm: float = Field(ge=0)
    cloud_cover: int = Field(ge=0, le=100)


class PilotHour(Amounts):
    temperature_c: float | None = Field(default=None, ge=-90, le=65)
    wind_from_deg: float | None = Field(default=None, ge=0, le=360)
    apparent_c: float | None = Field(default=None, ge=-120, le=100)
    humidity: int = Field(ge=0, le=100)
    freezing_level_m: int | None = None
    visibility_m: int
    wind_kmh: float
    time: datetime
    temperature: int
    condition: str
    code: int
    night: bool
    probability: int


class PilotDay(Amounts):
    start: datetime
    low: int
    high: int
    condition: str
    precipitation_probability: int


class Estimate(Amounts):
    airport: AirportReading | None = None
    snow_images: list[SnowImage] = Field(default_factory=list, max_length=14)
    field_guide: FieldGuide | None = None
    recent: Recent | None = None
    snow_scenarios: SnowScenarios | None = None
    freezing_level_m: int | None = None
    air_quality: AirQuality | None = None
    visibility_m: int
    place_id: Literal[
        "srinagar",
        "jammu",
        "gulmarg",
        "sonamarg",
        "pahalgam",
        "patnitop",
        "banihal",
        "kupwara",
        "kongdoori",
        "apharwat",
    ]
    cards: list[Card] = Field(default_factory=list)
    decisions: Decisions
    travel_hours: list[PilotHour] = Field(min_length=48, max_length=48)
    demo: Literal[False] = False
    source_id: Literal["open-meteo-blend-v1"] = "open-meteo-blend-v1"
    kind: Literal["model_estimate"] = "model_estimate"
    attribution: str = "Open-Meteo • CC BY 4.0 • rounded and grouped"
    source_url: str = "https://open-meteo.com/"
    license_url: str = "https://creativecommons.org/licenses/by/4.0/"
    requested_point: tuple[float, float]
    grid_point: tuple[float, float]
    elevation_m: float
    retrieved_at: datetime
    as_of: datetime
    valid_until: datetime
    feels: int
    humidity: int
    wind: int
    direction: str
    visibility: float
    uv: int
    hourly: list[PilotHour] = Field(min_length=24, max_length=24)
    daily: list[PilotDay] = Field(min_length=7, max_length=7)

    @model_validator(mode="after")
    def check_alignment(self):
        step = timedelta(hours=1)
        if (
            any(
                t.tzinfo is None
                for t in (self.as_of, self.retrieved_at, self.valid_until)
            )
            or self.valid_until != self.as_of + step
            or not self.as_of <= self.retrieved_at < self.valid_until
            or any(
                getattr(self, key) != getattr(self.hourly[0], key)
                for key in (
                    *Amounts.model_fields,
                    "humidity",
                    "visibility_m",
                    "freezing_level_m",
                )
            )
            or any(
                day.start
                != self.as_of.astimezone(IST).replace(
                    hour=0, minute=0, second=0, microsecond=0
                )
                + timedelta(days=i)
                or day.low > day.high
                for i, day in enumerate(self.daily)
            )
            or self.hourly != self.travel_hours[:24]
            or any(
                h.time != self.as_of + step * i for i, h in enumerate(self.travel_hours)
            )
            or any(
                s.series and abs(s.series[0].time - self.as_of) > step
                for s in self.decisions.sites
            )
        ):
            raise ValueError("Forecast timelines disagree")
        if (
            self.requested_point != POINTS[self.place_id]
            or self.as_of.astimezone(IST).minute
            or self.as_of.second
            or self.as_of.microsecond
            or any(
                h.temperature_c is not None and h.temperature != round(h.temperature_c)
                for h in self.travel_hours
            )
            or any(
                h.condition != SKY.get(h.code) or not 0 <= h.probability <= 100
                for h in self.travel_hours
            )
        ):
            raise ValueError("Inconsistent hourly weather")
        if (
            self.airport
            and self.airport.station != AIRPORTS.get(self.place_id, (None,))[0]
        ):
            raise ValueError("Wrong airport")
        if (
            self.recent
            and not self.as_of
            <= self.recent.time
            <= self.retrieved_at
            < self.recent.time + timedelta(minutes=15)
        ):
            raise ValueError("Unmatched recent sample")
        if self.snow_scenarios and (
            self.snow_scenarios.start != self.as_of
            or not self.as_of - 6 * step
            < self.snow_scenarios.retrieved_at
            < self.valid_until
        ):
            raise ValueError("Unmatched ensemble")
        air = self.air_quality
        if air and (
            air.valid_until != self.valid_until
            or any(
                getattr(air, key) != getattr(air.hourly[0], key)
                for key in ("pm2_5", "pm10", "us_aqi", "european_aqi")
            )
            or any(h.time != self.hourly[i].time for i, h in enumerate(air.hourly))
        ):
            raise ValueError("Air timeline differs from weather")
        return self


def amounts(h, i):
    return {
        "rain_mm": round(h["rain"][i], 1),
        "precipitation_mm": round(h["precipitation"][i], 1),
        "snowfall_cm": round(h["snowfall"][i], 1),
        "cloud_cover": round(h["cloud_cover"][i]),
        "visibility_m": round(h["visibility"][i]),
        "freezing_level_m": round(h["freezing_level_height"][i])
        if "freezing_level_height" in h
        else None,
    }


def normalize(place: str, raw: dict, received: datetime) -> Estimate:
    return decode(place, raw, received)[0]


def decode(place, raw, received):
    midnight = local_day(raw, received, POINTS[place])
    grid = raw["latitude"], raw["longitude"]
    if not -500 <= raw["elevation"] <= 9000:
        raise ValueError("Unexpected forecast height")
    now = received.astimezone(IST)
    start = midnight + timedelta(hours=now.hour)
    days_count = len(raw["daily"]["time"])
    if days_count not in (7, 8):
        raise ValueError("Incomplete calendar days")
    size = 24 * days_count
    h = check_block(raw, "hourly", HOURLY, size, midnight)
    if "freezing_level_height" in h:
        check_block(raw, "hourly", FREEZING, size, midnight)
    d = check_block(raw, "daily", DAILY, days_count, midnight)
    if any(code not in SKY for code in h["weather_code"] + d["weather_code"]):
        raise ValueError("Unsupported weather code")
    if any(x not in (0, 1) for x in h["is_day"]):
        raise ValueError("Invalid daylight flag")
    hours = [
        PilotHour(
            **amounts(h, i),
            humidity=round(h["relative_humidity_2m"][i]),
            wind_kmh=round(h["wind_speed_10m"][i], 1),
            time=(midnight + timedelta(hours=i)).astimezone(UTC),
            temperature=round(h["temperature_2m"][i]),
            temperature_c=h["temperature_2m"][i],
            apparent_c=h["apparent_temperature"][i],
            wind_from_deg=h["wind_direction_10m"][i],
            code=h["weather_code"][i],
            condition=SKY[h["weather_code"][i]],
            night=not h["is_day"][i],
            probability=round(h["precipitation_probability"][i]),
        )
        for i in range(now.hour, size)
    ]
    days = []
    for i, value in enumerate(d["time"]):
        day = midnight + timedelta(days=i)
        low, high = d["temperature_2m_min"][i], d["temperature_2m_max"][i]
        if value != day.date().isoformat() or low > high:
            raise ValueError("Invalid daily series")
        days.append(
            PilotDay(
                start=day.astimezone(UTC),
                low=round(low),
                high=round(high),
                condition=SKY[d["weather_code"][i]],
                rain_mm=round(d["rain_sum"][i], 1),
                precipitation_mm=round(d["precipitation_sum"][i], 1),
                snowfall_cm=round(d["snowfall_sum"][i], 1),
                cloud_cover=round(sum(h["cloud_cover"][i * 24 : (i + 1) * 24]) / 24),
                precipitation_probability=round(d["precipitation_probability_max"][i]),
            )
        )
    i = now.hour
    model = Estimate(
        **amounts(h, i),
        place_id=place,
        requested_point=POINTS[place],
        grid_point=grid,
        elevation_m=raw["elevation"],
        as_of=start.astimezone(UTC),
        retrieved_at=received.astimezone(UTC),
        valid_until=start.astimezone(UTC) + timedelta(hours=1),
        hourly=hours[:24],
        daily=days[:7],
        travel_hours=hours[:48],
        decisions=decisions(hours, [site_summary(place, hours, received)]),
        humidity=round(h["relative_humidity_2m"][i]),
        feels=round(h["apparent_temperature"][i]),
        wind=round(h["wind_speed_10m"][i]),
        direction=["N", "NE", "E", "SE", "S", "SW", "W", "NW"][
            int((h["wind_direction_10m"][i] + 22.5) // 45) % 8
        ],
        uv=round(h["uv_index"][i]),
        visibility=round(h["visibility"][i] / 1000, 1),
    )

    model.cards = cards(model)
    model.field_guide = guide(model)
    try:
        model.recent = recent(raw, received)
    except ERRORS:
        log("recent_unavailable", place=place)
    return model, hours


def publish(place: str, raw: dict, received: datetime):
    snapshot = normalize(place, raw, received)
    save(place, snapshot.model_dump_json())
    return snapshot


def save(key, text):
    STORE.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", dir=STORE, delete=False) as f:
        f.write(text)
    os.replace(f.name, STORE / f"{key}.json")


@router.get(
    "/pilot/snow/{day}.png",
    response_class=Response,
    responses={200: {"content": {"image/png": {}}}},
)
def snow_image(day: date):
    if not 1 <= (datetime.now(UTC).date() - day).days <= 90:
        raise HTTPException(404, "Outside archive")
    try:
        image = checked_image((STORE / f"ndsi-{day}.png").read_bytes())
    except (ValueError, OSError) as exc:
        raise HTTPException(404, "Snow image unavailable") from exc
    return Response(content=image, media_type="image/png")


@router.get("/pilot/radar")
def read_radar(response: Response) -> Radar:
    response.headers["Cache-Control"] = "no-store"
    try:
        m = Radar.model_validate_json((STORE / "radar.json").read_text())
        m.latest_frame_age_seconds = max(
            0, int(datetime.now(UTC).timestamp()) - m.frames[-1].time
        )
        available = []
        for frame in m.frames:
            if frame.time in m.tile_times:
                try:
                    if visible((STORE / "tiles" / f"{frame.time}.png").read_bytes()):
                        available.append(frame.time)
                except (OSError, ValueError, SyntaxError):
                    pass
        m.tile_times = available
        m.tiles_available = bool(available)
        return m
    except (OSError, ValueError) as exc:
        raise HTTPException(503, "No validated radar manifest") from exc


@router.get(
    "/pilot/radar/{stamp}.png",
    response_class=Response,
    responses={200: {"content": {"image/png": {}}}},
)
def read_tile(stamp: int):
    manifest = read_radar(Response())
    if stamp not in {frame.time for frame in manifest.frames}:
        raise HTTPException(404, "Frame outside manifest")
    if stamp not in manifest.tile_times:
        raise HTTPException(503, "Images disabled or unavailable")
    try:
        data = png((STORE / "tiles" / f"{stamp}.png").read_bytes())
    except (ValueError, OSError) as exc:
        raise HTTPException(503, "J&K radar tile unavailable") from exc
    return Response(data, media_type="image/png", headers={"Cache-Control": "no-store"})


@router.get("/pilot/weather/{place}")
def read_weather(place: str, response: Response) -> Estimate:
    if place not in POINTS:
        raise HTTPException(404, "Outside pilot coverage")
    response.headers["Cache-Control"] = "no-store"
    try:
        result = Estimate.model_validate_json((STORE / f"{place}.json").read_text())
        if result.place_id != place:
            raise ValueError("Mismatched place")
        derived = decisions(
            result.travel_hours,
            result.decisions.sites,
            result.air_quality,
            result.decisions.comparison,
        )
        if result.field_guide and result.field_guide != guide(
            result, result.field_guide.stability
        ):
            raise ValueError("Planning contract mismatch")
        if result.decisions != derived or result.cards != cards(result):
            raise ValueError("Decision contract mismatch")
        response.headers["X-Forecast-Expired"] = str(
            datetime.now(UTC) >= result.valid_until
        ).lower()
        response.headers["X-Valid-Until"] = result.valid_until.isoformat()
        return result
    except (OSError, ValueError) as exc:
        raise HTTPException(503, "No validated forecast available") from exc


ERRORS = (
    httpx.HTTPError,
    ValueError,
    KeyError,
    TypeError,
    OSError,
    IndexError,
    OverflowError,
)


class Availability(BaseModel):
    state: Literal["fresh", "stale", "expired", "unavailable"]
    retrieved_at: datetime | None = None
    valid_until: datetime | None = None
    air_available: bool = False


class Coverage(BaseModel):
    healthy: bool
    heartbeat: datetime | None
    checked_at: datetime
    places: dict[str, Availability]
    radar: Availability


@router.get("/pilot/status")
def coverage(response: Response) -> Coverage:
    """Report the store's age and gaps, without causing a refresh."""
    response.headers["Cache-Control"] = "no-store"
    now = datetime.now(UTC)

    def info(load, interval):
        try:
            m = load()
            if m.retrieved_at > now:
                raise ValueError("future snapshot")
            return Availability(
                state="expired"
                if now >= m.valid_until
                else "stale"
                if now - m.retrieved_at >= interval
                else "fresh",
                retrieved_at=m.retrieved_at,
                valid_until=m.valid_until,
                air_available=isinstance(m, Estimate)
                and m.air_quality is not None
                and now < m.valid_until,
            )
        except (HTTPException, ValueError, TypeError):
            return Availability(state="unavailable")

    places = {
        k: info(lambda k=k: read_weather(k, Response()), timedelta(minutes=30))
        for k in POINTS
    }
    try:
        heartbeat = datetime.fromisoformat(
            json.loads((STORE / "health.json").read_text())["at"]
        )
        recent = timedelta() <= now - heartbeat < timedelta(minutes=25)
    except ERRORS:
        heartbeat, recent = None, False
    healthy = recent and all(
        places[k].state in ("fresh", "stale") for k in ("srinagar", "jammu")
    )
    if not healthy:
        response.status_code = 503
    return Coverage(
        healthy=healthy,
        heartbeat=heartbeat,
        checked_at=now,
        places=places,
        radar=info(lambda: read_radar(response), timedelta(minutes=5)),
    )


@contextmanager
def writer_lock():
    STORE.mkdir(exist_ok=True, parents=True)
    # Close the descriptor to release the lock, including on process exit.
    with (STORE / ".writer.lock").open("a+b") as lock:
        try:
            if os.name == "nt":
                import msvcrt

                lock.seek(0)
                msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl

                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except (BlockingIOError, PermissionError) as exc:
            raise RuntimeError("Another pilot writer owns this store") from exc
        yield


def enabled(name, default="1"):
    return os.getenv("MAUSAM_" + name, default) == "1"


def log(event, **fields):
    print(
        json.dumps({"at": datetime.now(UTC).isoformat(), "event": event, **fields}),
        flush=True,
    )


def fetch(client, url, params=None):
    res = get(client, url, params)
    res.raise_for_status()
    return res.json()


def air_for(client, estimate):
    if not enabled("AIR"):
        return None
    key = f"air-{estimate.place_id}"
    now = datetime.now(UTC)
    point = estimate.requested_point
    try:
        cached = json.loads((STORE / f"{key}.json").read_text())
        received = datetime.fromisoformat(cached["received"])
        if timedelta() <= now - received < timedelta(hours=6):
            return air_quality(cached["data"], received, point, estimate.as_of)
    except ERRORS:
        pass
    try:
        negative = STORE / f"{key}.failed"
        if negative.exists() and time.time() - negative.stat().st_mtime < 600:
            return None
        raw = fetch(
            client,
            AIR_URL,
            {
                "latitude": point[0],
                "longitude": point[1],
                "timezone": "Asia/Kolkata",
                "hourly": ",".join(AIR),
                "forecast_days": 3,
            },
        )
        received = datetime.now(UTC)
        product = air_quality(raw, received, point, estimate.as_of)
        save(key, json.dumps({"received": received.isoformat(), "data": raw}))
        return product
    except ERRORS as exc:
        if STORE.exists():
            (STORE / f"{key}.failed").touch()
        log(
            "air_unavailable",
            place=estimate.place_id,
            error=type(exc).__name__,
            reason=str(exc)[:180],
        )
        return None


def archive(m, rows):
    # One bounded file per location. Preserve the last run and 7 days of
    # hourly six-hour lead predictions for model-to-model checks.
    key = "history-" + m.place_id
    try:
        old = json.loads((STORE / f"{key}.json").read_text())
        if old["grid"] != list(m.grid_point) or old["height"] != m.elevation_m:
            raise ValueError("Grid changed")
        past = [PilotHour.model_validate(h) for h in old["hours"]]
        leads, pairs = old["leads"], old["pairs"]
        updates = old.get("updates", [])
    except ERRORS:
        past, leads, pairs, updates = [], {}, [], []
    try:
        updates, stability = track_updates(m, rows, updates)
    except ERRORS:
        updates, stability = track_updates(m, rows, [])
    m.field_guide = guide(m, stability)
    before = (
        [h for h in past if h.time > m.as_of] if past and past[0].time < m.as_of else []
    )
    prior = leads.pop(m.as_of.isoformat(), None)
    if prior:
        pairs.append(
            {
                "error": abs(prior[0] - rows[0].temperature),
                "match": (prior[1] > 0) == (rows[0].snowfall_cm > 0),
            }
        )
    leads[rows[6].time.isoformat()] = [rows[6].temperature, rows[6].snowfall_cm]
    leads = {k: v for k, v in leads.items() if datetime.fromisoformat(k) > m.as_of}
    save(
        key,
        json.dumps(
            {
                "grid": m.grid_point,
                "updates": updates,
                "height": m.elevation_m,
                "hours": [r.model_dump(mode="json") for r in rows],
                "leads": leads,
                "pairs": pairs[-168:],
            }
        ),
    )
    result = score(pairs[-168:])
    if prior:
        result.earlier_snow_cm = prior[1]
        result.revised_snow_cm = rows[0].snowfall_cm
    site = site_summary(m.place_id, rows, m.retrieved_at, before)
    site.grid_point = m.grid_point
    if len(before) >= 24 and all(
        a.time == b.time for a, b in zip(before[:24], rows[1:25])
    ):
        site.previous_issue = past[0].time
    return site, result


def ensemble_for(client, m):
    if not enabled("ENSEMBLE", "0"):
        return None
    key = "ensemble-" + m.place_id
    try:
        existing = json.loads((STORE / (key + ".json")).read_text())
        received = datetime.fromisoformat(existing["received"])
        if timedelta() <= m.retrieved_at - received < timedelta(hours=6):
            return snow_scenarios(
                existing["data"], m.requested_point, m.as_of, received
            )
    except ERRORS:
        pass
    try:
        lat, lon = m.requested_point
        raw = fetch(
            client,
            "https://ensemble-api.open-meteo.com/v1/ensemble",
            {
                "latitude": lat,
                "longitude": lon,
                "elevation": m.elevation_m,
                "timezone": "Asia/Kolkata",
                "forecast_days": 3,
                "hourly": "snowfall",
                "models": "ecmwf_ifs025",
            },
        )
        received = datetime.now(UTC)
        if received >= m.valid_until:
            return None
        product = snow_scenarios(raw, m.requested_point, m.as_of, received)
        save(key, json.dumps({"received": received.isoformat(), "data": raw}))
        return product
    except ERRORS as exc:
        log("ensemble_unavailable", place=m.place_id, error=type(exc).__name__)
        return None


def refresh(*, radar_only=False):
    if os.getenv("MAUSAM_COMMERCIAL", "0") != "0":
        raise RuntimeError("Private providers disabled for commercial use")
    STORE.mkdir(exist_ok=True, parents=True)
    failures = 0
    batch = []
    regional = enabled("REGIONAL", "0")
    with httpx.Client(timeout=20) as client:
        for place, (lat, lon) in (
            POINTS.items() if enabled("FORECAST") and not radar_only else []
        ):
            try:
                if not regional and place not in ("jammu", "srinagar"):
                    continue
                today = datetime.now(IST).date()
                params = {
                    "latitude": lat,
                    "longitude": lon,
                    "timezone": "Asia/Kolkata",
                    "hourly": ",".join(HOURLY | FREEZING),
                    "current": "temperature_2m,apparent_temperature",
                    "daily": ",".join(DAILY),
                    "start_date": today.isoformat(),
                    "end_date": (today + timedelta(days=7)).isoformat(),
                }
                if place in ("gulmarg", "kongdoori", "apharwat"):
                    params["elevation"] = PLACES[place][2]
                try:
                    raw = fetch(client, URL, params)
                except httpx.HTTPStatusError as exc:
                    if exc.response.status_code != 400:
                        raise
                    params.pop("current")
                    raw = fetch(client, URL, {**params, "hourly": ",".join(HOURLY)})
                now = datetime.now(UTC)
                if isinstance(raw, dict) and "freezing_level_height" in raw["hourly"]:
                    try:
                        check_block(
                            raw,
                            "hourly",
                            FREEZING,
                            len(raw["hourly"]["time"]),
                            local_day(raw, now, POINTS[place]),
                        )
                    except ERRORS:
                        raw["hourly"].pop("freezing_level_height")
                        log("freezing_unavailable", place=place)
                model, rows = decode(place, raw, now)
                model.air_quality = air_for(client, model)
                model.snow_scenarios = ensemble_for(client, model)
                site, comparison = archive(model, rows)
                batch.append((model, rows, site, comparison))
                log(
                    "weather",
                    place=place,
                    as_of=str(model.as_of),
                    temperature_c=model.hourly[0].temperature_c,
                    elevation_m=model.elevation_m,
                    grid_point=model.grid_point,
                    recent_c=model.recent.temperature_c if model.recent else None,
                    freezing_level_m=model.freezing_level_m,
                    rain_mm=model.rain_mm,
                    snowfall_cm=model.snowfall_cm,
                    pm2_5=model.air_quality.pm2_5 if model.air_quality else None,
                )
            except ERRORS as exc:
                failures += 1
                log(
                    "forecast_retained",
                    place=place,
                    error=type(exc).__name__,
                    reason=str(exc)[:180],
                )
        airports, images = {}, []
        if batch and enabled("METAR", "0"):
            try:
                client.headers["User-Agent"] = (
                    "MausamJK/1.0 (github.com/Iamishfaq07/WEATHER)"
                )
                airports = airport_refresh(client)
                log("airport_comparison", places=list(airports))
            except ERRORS as exc:
                log("airport_unavailable", error=type(exc).__name__)
        if batch and enabled("GIBS", "0"):
            try:
                images = snow_images(client, STORE, datetime.now(UTC).date())
                log("satellite", days=len(images))
            except ERRORS as exc:
                log("satellite_unavailable", error=type(exc).__name__)
        for model, rows, _, comparison in batch:
            model.airport = airports.get(model.place_id)
            model.snow_images = images
            sites = [
                site
                for other, _, site, _ in batch
                if abs(other.as_of - model.as_of) <= timedelta(hours=1)
            ]
            model.decisions = decisions(rows, sites, model.air_quality, comparison)
            model.cards = cards(model)
            save(model.place_id, model.model_dump_json())
        if enabled("RADAR"):
            try:
                manifest = radar_manifest(fetch(client, RADAR_URL), datetime.now(UTC))
                count = (
                    cache_tiles(client, STORE, manifest) if enabled("TILES", "0") else 0
                )
                save("radar", manifest.model_dump_json())
                if enabled("TILES", "0") and not count:
                    failures += 1
                log(
                    "radar",
                    frames=len(manifest.frames),
                    cached_tiles=count,
                    tiles_available=manifest.tiles_available,
                )
            except ERRORS as exc:
                failures += 1
                log("radar_retained", error=type(exc).__name__, reason=str(exc)[:180])
    save(
        "health",
        json.dumps({"at": datetime.now(UTC).isoformat(), "failures": failures}),
    )
    return int(failures > 0)


def cli():
    parser = argparse.ArgumentParser(
        description="Refresh noncommercial pilot estimates"
    )
    parser.add_argument(
        "--watch",
        action="store_true",
        help="Hourly weather and ten-minute radar updates",
    )
    if not parser.parse_args().watch:
        raise SystemExit(refresh())
    last = None
    while True:
        now = datetime.now(IST)
        hour = now.replace(minute=0, second=0, microsecond=0)
        refresh(radar_only=hour == last)
        now = datetime.now(IST)
        last = now.replace(minute=0, second=0, microsecond=0)
        time.sleep(
            max(
                1,
                (
                    now.replace(minute=now.minute // 10 * 10, second=5, microsecond=0)
                    + timedelta(minutes=10)
                    - datetime.now(IST)
                ).total_seconds(),
            )
        )


if __name__ == "__main__":
    with writer_lock():
        cli()
