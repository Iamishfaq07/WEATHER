"""Small, reproducible planning products. All hours are instants, totals end there."""

import math
from datetime import UTC, datetime, timedelta
from typing import Literal

from pydantic import BaseModel, Field, model_validator

from backend.decisions import HOUR, PLACES
from backend.planning import sun
from backend.products import IST, check_block, local_day


class Recent(BaseModel):
    time: datetime
    temperature_c: float = Field(ge=-90, le=65)
    apparent_c: float = Field(ge=-120, le=100)
    interval_seconds: Literal[900]


def recent(raw, received):
    """Optional Open-Meteo current block, distinct from the hourly timeline."""
    if "current" not in raw:
        return None
    row, units = raw["current"], raw["current_units"]
    if any(
        units[k] != v
        for k, v in {
            "time": "iso8601",
            "interval": "seconds",
            "temperature_2m": "°C",
            "apparent_temperature": "°C",
        }.items()
    ):
        raise ValueError("Unknown current units")
    stamp = datetime.strptime(row["time"], "%Y-%m-%dT%H:%M").replace(tzinfo=IST)
    if stamp.minute % 15 or not timedelta() <= received - stamp < timedelta(minutes=15):
        raise ValueError("Current sample is outside its interval")
    return Recent(
        time=stamp.astimezone(UTC),
        temperature_c=row["temperature_2m"],
        apparent_c=row["apparent_temperature"],
        interval_seconds=row["interval"],
    )


class SnowScenarios(BaseModel):
    source: Literal["ECMWF IFS 0.25° via Open-Meteo · CC BY 4.0"] = (
        "ECMWF IFS 0.25° via Open-Meteo · CC BY 4.0"
    )
    retrieved_at: datetime
    start: datetime
    end: datetime
    complete: int = Field(ge=46, le=51)
    above_one_cm: int = Field(ge=0, le=51)
    p10_cm: float = Field(ge=0)
    median_cm: float = Field(ge=0)
    p90_cm: float = Field(ge=0)

    @model_validator(mode="after")
    def check(self):
        if (
            self.above_one_cm > self.complete
            or self.end != self.start + 24 * HOUR
            or not self.p10_cm <= self.median_cm <= self.p90_cm
        ):
            raise ValueError("Invalid snow distribution")
        return self


def snow_scenarios(raw, point, start, received):
    midnight = local_day(raw, received, point, 0.45)
    rows = check_block(raw, "hourly", {}, 72, midnight)
    offset = (start - midnight) // HOUR + 1
    if not 1 <= offset <= 48:
        raise ValueError("Incomplete ensemble horizon")
    totals = []
    # One control plus 50 perturbations. Never replace missing members with zeros.
    for i in range(51):
        key = f"snowfall_member{i:02}" if i else "snowfall"
        if key not in rows:
            continue
        if raw["hourly_units"][key] != "cm" or len(rows[key]) != 72:
            raise ValueError("Invalid member shape")
        values = rows[key][offset : offset + 24]
        if any(v is None for v in values):
            continue
        if any(type(v) not in (int, float) or not 0 <= v <= 500 for v in values):
            raise ValueError("Invalid snowfall")
        totals.append(math.fsum(values))
    if len(totals) < 46:
        raise ValueError("Insufficient members")
    totals.sort()

    def quantile(p):
        x = (len(totals) - 1) * p
        a = int(x)
        return round(totals[a] + (totals[math.ceil(x)] - totals[a]) * (x - a), 1)

    return SnowScenarios(
        start=start,
        end=start + 24 * HOUR,
        retrieved_at=received,
        complete=len(totals),
        above_one_cm=sum(v >= 1 for v in totals),
        p10_cm=quantile(0.1),
        median_cm=quantile(0.5),
        p90_cm=quantile(0.9),
    )


class Departure(BaseModel):
    delay: Literal[2, 4, 6]
    # Each index is a departure offset in hours, starting one hour after issue.
    suggested: list[int] = Field(min_length=24, max_length=24)


class Morning(BaseModel):
    ridge_degrees: int
    light_at: datetime


class Stability(BaseModel):
    first_issue: datetime
    last_issue: datetime
    count: int = Field(ge=2, le=6)
    start: datetime
    end: datetime
    minimum_mm: float
    maximum_mm: float
    wet_updates: int


class FieldGuide(BaseModel):
    departures: list[Departure]
    morning: list[Morning]
    freeze_hours: int
    chill_hours: int
    coldest_at: datetime
    low_c: float
    stability: Stability | None = None


def visibility_band(m):
    return sum(m < limit for limit in (1000, 500, 200))


def leg(rows, i):
    a, b = rows[i : i + 2]
    hazards = frozenset(
        h.condition for h in (a, b) if h.condition in ("storm", "freezing", "snow")
    )
    if b.snowfall_cm > 0:
        hazards |= {"snow"}
    return (
        visibility_band(min(a.visibility_m, b.visibility_m)),
        hazards,
        b.precipitation_mm,
        b.probability,
    )


def departures(rows, delay):
    options = {i: (leg(rows, i), leg(rows, i + delay)) for i in range(1, 25)}

    def ranking(i):
        a, b = options[i]
        return (
            sum(h[0] > 0 for h in (a, b)),
            max(a[0], b[0]),
            len(a[1]) + len(b[1]),
            round(a[2] + b[2], 2),
            max(a[3], b[3]),
        )

    best = []
    for i, pair in options.items():
        allowed = [
            j
            for j, candidate in options.items()
            if abs(i - j) <= 2
            and all(
                new[0] <= old[0] and new[1] <= old[1]
                for new, old in zip(candidate, pair)
            )
        ]
        best.append(min(allowed, key=lambda j: (ranking(j), abs(i - j), j)))
    return Departure(delay=delay, suggested=best)


def guide(model, stability=None):
    rows = model.travel_hours
    if len(rows) != 48 or any(
        h.time != model.as_of + i * HOUR for i, h in enumerate(rows)
    ):
        raise ValueError("Incomplete planning interval")
    tomorrow = model.as_of.astimezone(IST).replace(hour=0) + timedelta(days=1)
    lat, lon, _ = PLACES[model.place_id]
    lights = [
        Morning(
            ridge_degrees=a,
            light_at=sun(tomorrow, lat, lon, a - 0.833, True).astimezone(UTC),
        )
        for a in (0, 5, 10, 15, 20, 25, 30)
    ]
    hours = rows[:24]

    def c(h):
        raw = getattr(h, "temperature_c", None)
        return raw if raw is not None else h.temperature

    low = min(hours, key=c)
    return FieldGuide(
        departures=[departures(rows, n) for n in (2, 4, 6)],
        morning=lights,
        freeze_hours=sum(c(h) <= 0 for h in hours),
        chill_hours=sum(c(h) < 7 for h in hours),
        coldest_at=low.time,
        low_c=c(low),
        stability=stability,
    )


def track_updates(m, rows, history):
    """Match the same future six endpoints, never rolling totals of different hours."""
    history = [
        r
        for r in history
        if 0 < (m.as_of - datetime.fromisoformat(r["issue"])) / HOUR <= 24
    ]
    history = history[-5:] + [
        {
            "issue": m.as_of.isoformat(),
            "totals": {r.time.isoformat(): r.precipitation_mm for r in rows[1:31]},
        }
    ]
    keys = [r.time.isoformat() for r in rows[1:7]]
    matched = [
        (r["issue"], round(sum(r["totals"][k] for k in keys), 1))
        for r in history
        if all(k in r["totals"] for k in keys)
    ]
    if len(matched) < 2:
        return history, None
    amounts = [n for _, n in matched]
    return history, Stability(
        first_issue=matched[0][0],
        last_issue=m.as_of,
        start=m.as_of,
        end=m.as_of + 6 * HOUR,
        count=len(amounts),
        minimum_mm=min(amounts),
        maximum_mm=max(amounts),
        wet_updates=sum(n > 0 for n in amounts),
    )
