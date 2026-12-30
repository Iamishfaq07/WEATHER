"""Validated secondary products. No provider IO in this module."""

import math
from datetime import UTC, datetime, timedelta, timezone
from typing import Literal

from pydantic import BaseModel, Field, model_validator

IST = timezone(timedelta(hours=5, minutes=30))
AIR_URL = "https://air-quality-api.open-meteo.com/v1/air-quality"
RADAR_URL = "https://api.rainviewer.com/public/weather-maps.json"
AIR_LABEL = "CAMS model estimate, not a CPCB station"
AIR = {
    "pm2_5": ("µg/m³", 0, 5000),
    "pm10": ("µg/m³", 0, 10000),
    "us_aqi": ("USAQI", 0, 2000),
    "european_aqi": ("EAQI", 0, 2000),
}
HOSTS = {"https://tilecache.rainviewer.com", "https://radar.rainviewer.com"}


def local_day(raw, received, point, tolerance=0.25):
    if (
        received.tzinfo is None
        or raw["utc_offset_seconds"] != 19800
        or raw["timezone"] != "Asia/Kolkata"
    ):
        raise ValueError("Unexpected time zone")
    if not math.dist((raw["latitude"], raw["longitude"]), point) <= tolerance:
        raise ValueError("Unexpected grid point")
    return received.astimezone(IST).replace(hour=0, minute=0, second=0, microsecond=0)


def check_block(raw, key, fields, length, midnight):
    values, units = raw[key], raw[key + "_units"]
    if units["time"] != "iso8601" or len(values["time"]) != length:
        raise ValueError(f"Invalid {key} time axis")
    for i, stamp in enumerate(values["time"]):
        date = midnight + (timedelta(days=i) if key == "daily" else timedelta(hours=i))
        if stamp != date.strftime("%Y-%m-%d" if key == "daily" else "%Y-%m-%dT%H:%M"):
            raise ValueError(f"Discontinuous {key} time axis")
    for name, (unit, lo, hi) in fields.items():
        samples = values[name]
        if (
            str(units[name]).replace("μ", "µ") != unit
            or not isinstance(samples, list)
            or len(samples) != length
        ):
            raise ValueError(f"Invalid {key} units or length for {name}")
        if not all(type(v) in (float, int) and lo <= v <= hi for v in samples):
            raise ValueError(f"Missing or invalid {name}")
    return values


class AirValues(BaseModel):
    pm2_5: float = Field(ge=0, le=5000)
    pm10: float = Field(ge=0, le=10000)
    us_aqi: int = Field(ge=0, le=2000)
    european_aqi: int = Field(ge=0, le=2000)


class AirHour(AirValues):
    time: datetime


class AirQuality(AirValues):
    kind: Literal["model_estimate"] = "model_estimate"
    source_id: Literal["cams-global"] = "cams-global"
    label: Literal["CAMS model estimate, not a CPCB station"] = AIR_LABEL
    attribution: str = "CAMS via Open-Meteo · CC BY 4.0"
    retrieved_at: datetime
    valid_until: datetime
    hourly: list[AirHour] = Field(min_length=24, max_length=24)


def air_quality(raw, received, point, start):
    midnight = local_day(raw, received, point, 0.6)
    # Shortly after IST midnight the provider can still return a three-day
    # block starting yesterday. Match by the actual first timestamp, never by
    # the receipt hour. Continue to validate every one of the 72 samples.
    previous = midnight - timedelta(days=1)
    if received - midnight < timedelta(hours=6) and raw["hourly"]["time"][:1] == [
        previous.strftime("%Y-%m-%dT%H:%M")
    ]:
        midnight = previous
    h = check_block(raw, "hourly", AIR, 72, midnight)
    shift, remainder = divmod(start - midnight, timedelta(hours=1))
    if remainder or not 0 <= shift <= 48:
        raise ValueError("Air series does not cover forecast")
    rows = [
        AirHour(
            time=start + timedelta(hours=i - shift),
            pm2_5=round(h["pm2_5"][i], 1),
            pm10=round(h["pm10"][i], 1),
            us_aqi=round(h["us_aqi"][i]),
            european_aqi=round(h["european_aqi"][i]),
        )
        for i in range(shift, shift + 24)
    ]
    return AirQuality(
        **rows[0].model_dump(exclude={"time"}),
        hourly=rows,
        retrieved_at=received.astimezone(UTC),
        valid_until=start + timedelta(hours=1),
    )


class Frame(BaseModel):
    time: int = Field(strict=True, gt=0)
    path: str = Field(pattern=r"^/v2/radar/[a-zA-Z0-9_-]{1,100}$")


class Radar(BaseModel):
    tiles_available: bool = False
    tile_times: list[int] = Field(default_factory=list)
    latest_frame_age_seconds: int = Field(default=0, ge=0)
    kind: Literal["radar_observation"] = "radar_observation"
    source_id: Literal["rainviewer"] = "rainviewer"
    attribution: Literal["Weather data by RainViewer"] = "Weather data by RainViewer"
    host: str
    retrieved_at: datetime
    valid_until: datetime
    frames: list[Frame] = Field(min_length=1, max_length=30)
    tile_template: Literal["{host}{path}/256/{z}/{x}/{y}/2/1_1.png"] = (
        "{host}{path}/256/{z}/{x}/{y}/2/1_1.png"
    )

    @model_validator(mode="after")
    def check(self):
        if self.host not in HOSTS or self.retrieved_at.utcoffset() is None:
            raise ValueError("Unknown radar origin")
        times = [f.time for f in self.frames]
        if times != sorted(set(times)) or times[-1] > self.retrieved_at.timestamp():
            raise ValueError("Invalid past frames")
        if any(b - a > 1800 for a, b in zip(times, times[1:])) or len(
            {f.path for f in self.frames}
        ) != len(times):
            raise ValueError("Invalid radar sequence")
        if (
            times[-1] < self.retrieved_at.timestamp() - 3600
            or self.valid_until != self.retrieved_at + timedelta(minutes=10)
        ):
            raise ValueError("Stale manifest")
        return self


def radar_manifest(raw, received):
    return Radar(
        host=raw["host"],
        frames=raw["radar"]["past"],
        retrieved_at=received,
        valid_until=received + timedelta(minutes=10),
    )
