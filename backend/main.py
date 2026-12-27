"""Mausam JK demo service and read-only private forecast pilot."""
import json
from datetime import datetime, timedelta
from pathlib import Path
from typing import Literal

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from backend.pilot import router as pilot_router

ROOT = Path(__file__).resolve().parents[1]
CITIES = json.loads((ROOT / 'fixtures/cities.json').read_text())
REPLAY = json.loads((ROOT / 'fixtures/replay.json').read_text())
NOW = datetime.fromisoformat('2026-03-27T04:30:00Z')
app = FastAPI(title='Mausam JK • demo', version='0.1.0')
app.include_router(pilot_router)
Condition = Literal['sunny', 'partly', 'cloudy', 'rain']


class Hour(BaseModel):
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
    status: Literal['available', 'comparison_unavailable']
    changes: list[Change]


class Notice(BaseModel):
    id: str
    revision: int
    title: str
    issued: datetime
    expires: datetime
    action: Literal['issue', 'update', 'cancel']
    places: list[str]


class Report(BaseModel):
    id: str
    title: str
    issued: datetime
    text: str


class Snapshot(BaseModel):
    demo: Literal[True] = True
    place_id: str
    division: str
    revision: int
    as_of: datetime
    valid_until: datetime
    kind: Literal['model_estimate'] = 'model_estimate'
    source_id: str = 'synthetic-v1'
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
    road_status: Literal['unknown'] = 'unknown'


def city(place: str):
    if place not in CITIES:
        raise HTTPException(404, 'Outside pilot coverage')
    return CITIES[place]


def forecast(place: str, revision: int):
    data = city(place)
    codes = dict(p='partly', s='sunny', r='rain', c='cloudy')
    hours = []
    for i, (temp, code) in enumerate(zip(data['temps'], data['conditions'], strict=True)):
        condition = codes[code]
        if revision == 1:
            condition = data['previous'].get(str(i), condition)
        hours.append(Hour(time=NOW + timedelta(hours=i), temperature=temp, condition=condition))
    return hours


@app.get('/weather/{place}/changes')
def compare(place: str, since: int | None = None) -> Comparison:
    city(place)
    if since not in (1, 2):
        return Comparison(status='comparison_unavailable', changes=[], baseline=None)
    before = {hour.time: hour.condition for hour in forecast(place, since)}
    changes = [Change(time=h.time, before=before[h.time], after=h.condition)
               for h in forecast(place, 2)
               if h.time in before and before[h.time] != h.condition]
    return Comparison(status='available', changes=changes,
                      baseline=NOW - timedelta(hours=3 if since == 1 else 0))


def history(place: str, now: datetime) -> list[Notice]:
    # Retain withdrawals for prior recipients even after a scope reduction.
    seen = set()
    result = []
    for raw in REPLAY['notices']:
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
    return [n for n in latest.values()
            if place in n.places and n.action != 'cancel' and now < n.expires]


@app.get('/events')
def events(place: str) -> list[Report]:
    city(place)
    return [Report(**item) for item in REPLAY['reports']
            if item['place'] == place and item['status'] == 'approved'
            and datetime.fromisoformat(item['issued']) <= NOW]


@app.get('/weather/{place}')
def snapshot(place: str) -> Snapshot:
    data = city(place)
    midnight = NOW - timedelta(hours=10)  # 00:00 IST
    days = [Day(start=midnight + timedelta(days=i), low=lo, high=hi,
                condition=condition, precipitation_probability=pop)
            for i, (lo, hi, condition, pop) in enumerate(data['days'])]
    return Snapshot(**data, place_id=place, revision=2, as_of=NOW,
                    valid_until=NOW + timedelta(hours=1),
                    hourly=forecast(place, 2), daily=days, comparison=compare(place, 1),
                    exercise_history=history(place, NOW), reports=events(place))


if __name__ == '__main__':
    (ROOT / 'contracts/openapi.json').write_text(json.dumps(app.openapi(), indent=2) + '\n')
    # Bundle the same public synthetic fixtures for static previews and cold starts.
    examples = {key: snapshot(key).model_dump(mode='json') for key in CITIES}
    (ROOT / 'apps/web/app/demo.json').write_text(json.dumps(examples, indent=2) + '\n')
    (ROOT / 'apps/mobile/assets/demo.json').write_text(json.dumps(examples, indent=2) + '\n')
