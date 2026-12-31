"""Mausam JK demo service and read-only private forecast pilot."""

import json
from datetime import datetime, timedelta
from pathlib import Path
from typing import Literal

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

from backend.ask import router as ask_router
from backend.field import FieldGuide, guide
from backend.cards import Card, cards
from backend.decisions import PLACES, Decisions, PointHour, Site, decisions, point_hours
from backend.pilot import router as pilot_router
from backend.products import AirHour, AirValues

ROOT = Path(__file__).resolve().parents[1]
CITIES = json.loads((ROOT / "fixtures/cities.json").read_text())
REPLAY = json.loads((ROOT / "fixtures/replay.json").read_text())
NOW = datetime.fromisoformat("2026-03-27T04:30:00Z")
app = FastAPI(title="Mausam JK • demo", version="0.1.0")
app.include_router(pilot_router)
app.include_router(ask_router)
Condition = Literal["sunny", "partly", "cloudy", "rain"]


class DemoAir(AirValues):
    kind: Literal["fictional"] = "fictional"
    source_id: str = "synthetic-v1"
    attribution: str = "Fictional example"
    hourly: list[AirHour]
    retrieved_at: datetime
    valid_until: datetime


class Hour(BaseModel):
    probability: int
    rain_mm: float
    precipitation_mm: float
    snowfall_cm: float
    visibility_m: int
    cloud_cover: int
    time: datetime
    temperature: int
    condition: Condition


class Day(BaseModel):
    start: datetime
    low: int
    high: int
    condition: Condition
    precipitation_probability: int


class Change(BaseModel):
    time: datetime
    before: Condition
    after: Condition


class Comparison(BaseModel):
    baseline: datetime | None
    status: Literal["available", "comparison_unavailable"]
    changes: list[Change]


class Notice(BaseModel):
    id: str
    revision: int
    title: str
    issued: datetime
    expires: datetime
    action: Literal["issue", "update", "cancel"]
    places: list[str]


class Report(BaseModel):
    id: str
    title: str
    issued: datetime
    text: str


class Snapshot(BaseModel):
    field_guide: FieldGuide | None = None
    demo: Literal[True] = True
    place_id: str
    division: str
    revision: int
    as_of: datetime
    valid_until: datetime
    kind: Literal["fictional"] = "fictional"
    attribution: str = "Fictional demo"
    retrieved_at: datetime
    decisions: Decisions
    cards: list[Card] = Field(default_factory=list)
    air_quality: DemoAir
    freezing_level_m: int
    travel_hours: list[Hour]
    source_id: str = "synthetic-v1"
    station_available: bool = False
    feels: int
    wind: int
    direction: str
    humidity: int
    visibility: int
    uv: int
    hourly: list[Hour]
    daily: list[Day]
    comparison: Comparison
    exercise_history: list[Notice]
    reports: list[Report]
    warning_checked_at: datetime | None = None
    road_status: Literal["unknown"] = "unknown"


def city(place: str):
    if place not in CITIES:
        raise HTTPException(404, "Outside pilot coverage")
    return CITIES[place]


def forecast(place: str, revision: int):
    data = city(place)
    codes = dict(p="partly", s="sunny", r="rain", c="cloudy")
    hours = []
    for i, (temp, code) in enumerate(zip(data["temps"], data["conditions"], strict=True)):
        condition = codes[code]
        if revision == 1:
            condition = data["previous"].get(str(i), condition)
        # Instantaneous symbols describe the hour ahead in the demo.
        # Accumulation is stamped at its END, including the final wet hour.
        rain = 1.6 if i and hours[-1].condition == "rain" else 0
        hours.append(
            Hour(
                probability=40 if rain or condition == "rain" else 5,
                rain_mm=rain,
                precipitation_mm=rain,
                snowfall_cm=0,
                cloud_cover={"sunny": 8, "partly": 32, "cloudy": 78, "rain": 92}[condition],
                visibility_m=350 if place == "srinagar" and i in (4, 5) else data["visibility"] * 1000,
                time=NOW + timedelta(hours=i),
                temperature=temp,
                condition=condition,
            )
        )
    return hours


@app.get("/weather/{place}/changes")
def compare(place: str, since: int | None = None) -> Comparison:
    city(place)
    if since not in (1, 2):
        return Comparison(status="comparison_unavailable", changes=[], baseline=None)
    before = {hour.time: hour.condition for hour in forecast(place, since)}
    changes = [
        Change(time=h.time, before=before[h.time], after=h.condition)
        for h in forecast(place, 2)
        if h.time in before and before[h.time] != h.condition
    ]
    return Comparison(
        status="available", changes=changes, baseline=NOW - timedelta(hours=3 if since == 1 else 0)
    )


def history(place: str, now: datetime) -> list[Notice]:
    # Retain withdrawals for prior recipients even after a scope reduction.
    seen = set()
    result = []
    for raw in REPLAY["notices"]:
        notice = Notice(**raw)
        if notice.issued > now:
            continue
        if place in notice.places:
            seen.add(notice.id)
        if notice.id in seen:
            result.append(notice)
    return result


def active_exercises(place: str, now: datetime) -> list[Notice]:
    latest = {}
    for notice in history(place, now):
        if notice.id not in latest or latest[notice.id].revision < notice.revision:
            latest[notice.id] = notice
    return [
        n for n in latest.values() if place in n.places and n.action != "cancel" and now < n.expires
    ]


@app.get("/events")
def events(place: str) -> list[Report]:
    city(place)
    return [
        Report(**item)
        for item in REPLAY["reports"]
        if item["place"] == place
        and item["status"] == "approved"
        and datetime.fromisoformat(item["issued"]) <= NOW
    ]


def demo_series(place, snow, index):
    if place in CITIES:
        rows = forecast(place, 2)
        return point_hours(rows + [rows[0].model_copy(update={"time": NOW + timedelta(days=1)})])
    # A fictional mountain storm for the time slider. Its sum matches the table.
    return [
        PointHour(
            time=NOW + timedelta(hours=i),
            humidity=78,
            temperature=[1, 2, -1, -3, 0, 1, 1, 1, -5, -9][index] + max(0, 4 - abs(i - 4)),
            visibility_m=6000 - 400 * index if not (8 <= i < 12 and snow) else 430,
            snowfall_cm=snow / 4 if 8 <= i < 12 else 0,
            precipitation_mm=snow / 4 if 8 <= i < 12 else 0,
        )
        for i in range(25)
    ]


@app.get("/weather/{place}")
def snapshot(place: str) -> Snapshot:
    data = city(place)
    midnight = NOW - timedelta(hours=10)  # 00:00 IST
    days = [
        Day(
            start=midnight + timedelta(days=i),
            low=lo,
            high=hi,
            condition=condition,
            precipitation_probability=pop,
        )
        for i, (lo, hi, condition, pop) in enumerate(data["days"])
    ]
    h = forecast(place, 2)
    travel = h + [row.model_copy(update={"time": row.time + timedelta(days=1)}) for row in h]
    a = [
        AirHour(
            time=r.time,
            pm2_5=(54 if place == "jammu" else 12) + i % 5,
            pm10=86,
            us_aqi=146 if place == "jammu" else 55,
            european_aqi=49,
        )
        for i, r in enumerate(h)
    ]
    air = DemoAir(
        **a[0].model_dump(exclude={"time"}),
        hourly=a,
        retrieved_at=NOW,
        valid_until=NOW + timedelta(hours=1),
    )
    sites = [
        Site(
            place=k,
            latitude=PLACES[k][0],
            longitude=PLACES[k][1],
            series=demo_series(k, snow, i),
            elevation_m=z,
            snow24=snow,
            snow7=snow * 2,
            previous24=snow * 0.8,
            previous_issue=NOW-timedelta(hours=3),
            previous_onset=NOW+timedelta(hours=9) if snow else None,
            previous7=snow * 1.5,
            wind_kmh=9 + i,
            visibility_m=city(k)["visibility"] * 1000 if k in CITIES else 6000 - 400 * i,
            freezing_level_m=2400,
            retrieved_at=NOW,
        )
        for i, (k, (_, _, z)) in enumerate(PLACES.items())
        for snow in [[0, 0, 6, 8, 1, 0, 0, 0, 10, 14][i]]
    ]
    result = Snapshot(
        **data,
        retrieved_at=NOW,
        air_quality=air,
        travel_hours=travel,
        freezing_level_m=2400,
        decisions=decisions(travel, sites, air),
        place_id=place,
        revision=2,
        as_of=NOW,
        valid_until=NOW + timedelta(hours=1),
        hourly=h,
        daily=days,
        comparison=compare(place, 1),
        exercise_history=history(place, NOW),
        reports=events(place),
    )
    result.cards = cards(result)
    result.field_guide = guide(result)
    return result


if __name__ == "__main__":
    (ROOT / "contracts/openapi.json").write_text(json.dumps(app.openapi(), indent=2) + "\n")
    # Bundle the same public synthetic fixtures for static previews and cold starts.
    examples = {key: snapshot(key).model_dump(mode="json") for key in CITIES}
    (ROOT / "apps/web/app/demo.json").write_text(json.dumps(examples, indent=2) + "\n")
    (ROOT / "apps/mobile/assets/demo.json").write_text(json.dumps(examples, indent=2) + "\n")
