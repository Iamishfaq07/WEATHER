"""Pure decisions. All times are instants. An accumulation ends at its timestamp."""

from datetime import datetime, timedelta
from typing import Literal

from pydantic import BaseModel, Field, model_validator

from backend.products import IST

# Approximate reference elevations, not instrument sites. Upper levels are
# separate requested forecast points, never inferred by a lapse rate.
PLACES = {
    "srinagar": (34.0837, 74.7973, 1585),
    "jammu": (32.7266, 74.8570, 327),
    "gulmarg": (34.0484, 74.3805, 2650),
    "sonamarg": (34.2995, 75.2933, 2730),
    "pahalgam": (34.0161, 75.315, 2130),
    "patnitop": (33.085, 75.329, 2024),
    "banihal": (33.437, 75.195, 1666),
    "kupwara": (34.526, 74.255, 1577),
    "kongdoori": (34.038, 74.366, 3050),
    "apharwat": (34.032, 74.351, 3980),
}
LEVELS = ["gulmarg", "kongdoori", "apharwat"]
HOUR = timedelta(hours=1)


class Window(BaseModel):
    kind: Literal["snow", "rain", "precipitation", "dry"]
    start: datetime
    end: datetime
    peak_start: datetime | None = None
    peak_end: datetime | None = None
    amount: float
    unit: Literal["cm", "mm"]
    probability: int
    continues: bool


def exact(h):
    c = getattr(h, 'temperature_c', None)
    return h.temperature if c is None else c


class PointHour(BaseModel):
    temperature_c: float | None = None
    wind_kmh: float | None = None
    humidity: int | None = Field(default=None, ge=0, le=100)
    time: datetime
    temperature: int = Field(ge=-90, le=65)
    visibility_m: int = Field(ge=0, le=200000)
    snowfall_cm: float = Field(ge=0, le=500)
    precipitation_mm: float = Field(ge=0, le=1000)


def point_hours(rows):
    return [
        PointHour(
            temperature_c=getattr(h, "temperature_c", None),
            wind_kmh=getattr(h, "wind_kmh", None),
            humidity=getattr(h, "humidity", None),
            time=h.time,
            temperature=h.temperature,
            visibility_m=h.visibility_m,
            snowfall_cm=h.snowfall_cm,
            precipitation_mm=h.precipitation_mm,
        )
        for h in rows[:25]
    ]


class Site(BaseModel):
    grid_point: tuple[float,float] | None = None
    # Include the endpoint so the final accumulation has a full 24-hour span.
    series: list[PointHour] | None = Field(default=None, min_length=25, max_length=25)
    latitude: float | None = None
    longitude: float | None = None
    place: str
    elevation_m: int
    snow24: float
    snow7: float | None
    previous24: float | None = None
    previous_onset: datetime | None = None
    previous_issue: datetime | None = None
    previous7: float | None = None
    wind_kmh: float
    visibility_m: int
    freezing_level_m: int | None
    retrieved_at: datetime

    @model_validator(mode="after")
    def check_series(self):
        if self.series is None:
            return self  # snapshot saved by the previous writer
        if (
            self.place not in PLACES
            or (self.latitude, self.longitude) != PLACES[self.place][:2]
        ):
            raise ValueError("Unknown reference point")
        start = self.series[0].time
        if (
            start.tzinfo is None
            or not start <= self.retrieved_at < start + HOUR
            or any(h.time != start + i * HOUR for i, h in enumerate(self.series))
        ):
            raise ValueError("Invalid regional time axis")
        if round(sum(h.snowfall_cm for h in self.series[1:]), 1) != self.snow24:
            raise ValueError("Inconsistent snow total")
        return self


class ComparisonScore(BaseModel):
    samples: int = 0
    earlier_snow_cm: float | None = None
    revised_snow_cm: float | None = None
    mean_absolute_error_c: float | None = None
    snow_agreement_pct: int | None = None


class Decisions(BaseModel):
    expected_places: Literal[8] = 8
    present_places: int = Field(ge=0, le=8)
    windows: list[Window]
    visibility_m: list[int]
    air_episode: bool | None
    pm_peak: datetime | None
    frost: bool
    chill_hours: int
    storm_proxy: bool
    winter: bool
    outlook: Literal["yellow", "orange", "red"] | None
    sites: list[Site]
    comparison: ComparisonScore


def category(h):
    if h.snowfall_cm > 0:
        return "snow"
    if h.rain_mm > 0:
        return "rain"
    if h.precipitation_mm > 0:
        return "precipitation"
    if h.probability < 30 and h.condition not in {
        "drizzle",
        "rain",
        "snow",
        "storm",
        "freezing",
    }:
        return "dry"
    return None


def timing(rows):
    windows = []
    i = 0
    while i < len(rows):
        kind = category(rows[i])
        j = i + 1
        while (
            j < len(rows)
            and category(rows[j]) == kind
            and rows[j].time - rows[j - 1].time == HOUR
        ):
            j += 1
        block = rows[i:j]
        if kind and (kind != "dry" or len(block) >= 2):
            values = [
                r.snowfall_cm
                if kind == "snow"
                else r.rain_mm
                if kind == "rain"
                else r.precipitation_mm
                for r in block
            ]
            peak = values.index(max(values))
            last = peak
            while last + 1 < len(values) and values[last + 1] == values[peak]:
                last += 1
            windows.append(
                Window(
                    kind=kind,
                    start=block[0].time - HOUR,
                    end=block[-1].time,
                    peak_start=block[peak].time - HOUR if kind != "dry" else None,
                    peak_end=block[last].time if kind != "dry" else None,
                    amount=round(sum(values), 1),
                    unit="cm" if kind == "snow" else "mm",
                    probability=max(r.probability for r in block),
                    continues=j == len(rows),
                )
            )
        i = j
    return windows


def score(pairs):
    # Compare only independent, matched six-hour lead forecasts against the
    # later model analysis. No observations or station skill are implied.
    n = len(pairs)
    result = ComparisonScore(samples=n)
    if n >= 24:
        result.mean_absolute_error_c = round(sum(x["error"] for x in pairs) / n, 1)
        result.snow_agreement_pct = round(100 * sum(x["match"] for x in pairs) / n)
    return result


def decisions(hours, sites, air=None, comparison=None):
    current = hours[0]
    vis = [h.visibility_m for h in hours[:7]]
    month_day = current.time.astimezone(IST).strftime("%m%d")
    minimum = min(vis)
    return Decisions(
        present_places=len({s.place for s in sites} - set(LEVELS[1:])),
        windows=timing(hours[1:25]),
        visibility_m=vis,
        frost=any(exact(h) <= 0 for h in hours[:24]),
        chill_hours=sum(exact(h) < 7 for h in hours[:24]),
        storm_proxy=any(h.condition == "storm" for h in hours[:24]),
        winter=month_day >= "1221" or month_day <= "0129",
        air_episode=air.pm2_5 >= 35 if air else None,
        pm_peak=max(air.hourly, key=lambda a: a.pm2_5).time if air else None,
        outlook="red"
        if minimum < 200
        else "orange"
        if minimum < 500
        else "yellow"
        if minimum < 1000
        else None,
        sites=sorted(sites, key=lambda p: (-p.snow24, p.place)),
        comparison=comparison or ComparisonScore(),
    )


def site_summary(place, rows, retrieved, previous=None):
    def total(n, samples):
        if len(samples) < n:
            return None
        return round(sum(h.snowfall_cm for h in samples[:n]), 1)

    previous = previous or []
    return Site(
        place=place,
        latitude=PLACES[place][0],
        longitude=PLACES[place][1],
        series=point_hours(rows),
        elevation_m=PLACES[place][2],
        retrieved_at=retrieved,
        snow24=total(24, rows[1:]),
        snow7=total(168, rows[1:]),
        previous24=total(24, previous),
        previous_onset=next((r.time-HOUR for r in previous[:24] if r.snowfall_cm>0),None),
        previous7=total(168, previous),
        wind_kmh=rows[0].wind_kmh,
        visibility_m=rows[0].visibility_m,
        freezing_level_m=rows[0].freezing_level_m,
    )
