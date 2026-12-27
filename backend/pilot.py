"""Opt-in Open-Meteo evaluation for the two-city personal pilot.

Run one writer with python -m backend.pilot. HTTP reads never contact providers.
"""
import argparse
import math
import os
import tempfile
import time
from datetime import UTC, datetime, timedelta, timezone
from pathlib import Path
from typing import Literal

import httpx
from fastapi import APIRouter, HTTPException, Response
from pydantic import BaseModel, Field

IST = timezone(timedelta(hours=5, minutes=30))
POINTS = {"srinagar": (34.0837, 74.7973), "jammu": (32.7266, 74.8570)}
STORE = Path(os.environ.get("MAUSAM_STORE", ".pilot"))
URL = "https://api.open-meteo.com/v1/forecast"
HOURLY = {
    "temperature_2m": ("°C", -90, 65), "weather_code": ("wmo code", 0, 99),
    "relative_humidity_2m": ("%", 0, 100), "apparent_temperature": ("°C", -120, 100),
    "wind_speed_10m": ("km/h", 0, 500), "wind_direction_10m": ("°", 0, 360),
    "uv_index": ("", 0, 40), "visibility": ("m", 0, 200000),
    "is_day": ("", 0, 1), "precipitation_probability": ("%", 0, 100),
}
DAILY = {
    "weather_code": HOURLY["weather_code"], "temperature_2m_max": HOURLY["temperature_2m"],
    "temperature_2m_min": HOURLY["temperature_2m"], "precipitation_probability_max": ("%", 0, 100),
}
CODES = {
    "sunny": (0, 1), "partly": (2,), "cloudy": (3,), "fog": (45, 48),
    "drizzle": (51, 53, 55), "freezing": (56, 57, 66, 67),
    "rain": (61, 63, 65, 80, 81, 82), "snow": (71, 73, 75, 77, 85, 86),
    "storm": (95, 96, 99),
}
SKY = {code: label for label, codes in CODES.items() for code in codes}
router = APIRouter()


class PilotHour(BaseModel):
    time: datetime
    temperature: int
    condition: str
    code: int
    night: bool
    probability: int


class PilotDay(BaseModel):
    start: datetime
    low: int
    high: int
    condition: str
    precipitation_probability: int


class Estimate(BaseModel):
    place_id: Literal["srinagar", "jammu"]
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


def check_block(raw, key, fields, length):
    values, units = raw[key], raw[key + "_units"]
    if units["time"] != "iso8601" or len(values["time"]) != length:
        raise ValueError(f"Invalid {key} time axis")
    for name, (unit, lo, hi) in fields.items():
        samples = values[name]
        if units[name] != unit or len(samples) != length:
            raise ValueError(f"Invalid {key} units or length for {name}")
        if not all(type(v) in (float, int) and lo <= v <= hi for v in samples):
            raise ValueError(f"Missing or invalid {name}")
    if any(code not in SKY for code in values["weather_code"]):
        raise ValueError("Unsupported weather code")
    return values


def normalize(place: str, raw: dict, received: datetime) -> Estimate:
    if received.tzinfo is None or raw["utc_offset_seconds"] != 19800 or raw["timezone"] != "Asia/Kolkata":
        raise ValueError("Unexpected time zone")
    grid = raw["latitude"], raw["longitude"]
    if not math.dist(grid, POINTS[place]) <= 0.25 or not -500 <= raw["elevation"] <= 9000:
        raise ValueError("Unexpected forecast point")
    now = received.astimezone(IST)
    midnight = now.replace(hour=0, minute=0, second=0, microsecond=0)
    start = midnight + timedelta(hours=now.hour)
    h = check_block(raw, "hourly", HOURLY, 168)
    d = check_block(raw, "daily", DAILY, 7)
    if any(x not in (0, 1) for x in h["is_day"]):
        raise ValueError("Invalid daylight flag")
    for i, value in enumerate(h["time"]):
        if value != (midnight + timedelta(hours=i)).strftime("%Y-%m-%dT%H:%M"):
            raise ValueError("Stale or discontinuous hourly series")
    hours = [
        PilotHour(time=(midnight + timedelta(hours=i)).astimezone(UTC),
             temperature=round(h["temperature_2m"][i]), code=h["weather_code"][i],
             condition=SKY[h["weather_code"][i]], night=not h["is_day"][i],
             probability=round(h["precipitation_probability"][i]))
        for i in range(now.hour, now.hour + 24)
    ]
    days = []
    for i, value in enumerate(d["time"]):
        day = midnight + timedelta(days=i)
        low, high = d["temperature_2m_min"][i], d["temperature_2m_max"][i]
        if value != day.date().isoformat() or low > high:
            raise ValueError("Invalid daily series")
        days.append(PilotDay(start=day.astimezone(UTC), low=round(low), high=round(high),
                        condition=SKY[d["weather_code"][i]],
                        precipitation_probability=round(d["precipitation_probability_max"][i])))
    i = now.hour
    return Estimate(
        place_id=place, requested_point=POINTS[place], grid_point=grid, elevation_m=raw["elevation"],
        as_of=start.astimezone(UTC), retrieved_at=received.astimezone(UTC),
        valid_until=start.astimezone(UTC) + timedelta(hours=1), hourly=hours, daily=days,
        humidity=round(h["relative_humidity_2m"][i]), feels=round(h["apparent_temperature"][i]),
        wind=round(h["wind_speed_10m"][i]),
        direction="N NE E SE S SW W NW".split()[int((h["wind_direction_10m"][i]+22.5)//45) % 8],
        uv=round(h["uv_index"][i]), visibility=round(h["visibility"][i]/1000, 1),
    )


def publish(place: str, raw: dict, received: datetime):
    snapshot = normalize(place, raw, received)
    STORE.mkdir(parents=True, exist_ok=True)
    target = STORE / f"{place}.json"
    with tempfile.NamedTemporaryFile("w", dir=STORE, delete=False) as f:
        f.write(snapshot.model_dump_json())
    os.replace(f.name, target)
    return snapshot


@router.get("/pilot/weather/{place}")
def read_weather(place: str, response: Response) -> Estimate:
    if place not in POINTS:
        raise HTTPException(404, "Outside pilot coverage")
    response.headers["Cache-Control"] = "no-store"
    try:
        result = Estimate.model_validate_json((STORE / f"{place}.json").read_text())
        if result.place_id != place:
            raise ValueError("Mismatched place")
        return result
    except (OSError, ValueError) as exc:
        raise HTTPException(503, "No validated forecast available") from exc


def refresh():
    failures = 0
    with httpx.Client(timeout=20) as client:
        for place, (lat, lon) in POINTS.items():
            try:
                today = datetime.now(IST).date()
                res = client.get(URL, params={
                    "latitude": lat, "longitude": lon, "timezone": "Asia/Kolkata",
                    "hourly": ",".join(HOURLY), "daily": ",".join(DAILY),
                    "start_date": today.isoformat(),
                    "end_date": (today + timedelta(days=6)).isoformat(),
                })
                res.raise_for_status()
                model = publish(place, res.json(), datetime.now(UTC))
                print(place, model.as_of, model.grid_point, model.elevation_m)
            except (httpx.HTTPError, ValueError, KeyError, TypeError, OSError) as exc:
                failures += 1
                print(f"{place}: preserved previous snapshot ({exc})")
    return int(failures > 0)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Refresh noncommercial pilot estimates")
    parser.add_argument("--watch", action="store_true", help="Refresh at startup and hourly in IST")
    if not parser.parse_args().watch:
        raise SystemExit(refresh())
    while True:
        failed = refresh()
        now = datetime.now(IST)
        next_hour = now.replace(minute=0, second=5, microsecond=0) + timedelta(hours=1)
        delay = (next_hour - now).total_seconds()
        time.sleep(min(300, delay) if failed else delay)
