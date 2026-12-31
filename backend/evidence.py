"""Optional writer inputs. Retain original time, source and spatial support."""

import os
import re
import tempfile
from datetime import UTC, date, datetime, timedelta
from io import BytesIO
from typing import Literal

import httpx
from PIL import Image
from pydantic import AwareDatetime, BaseModel, Field, model_validator

from backend.radar import png
from backend.transport import get

AIRPORTS = {"srinagar": ("VISR", 33.987, 74.774), "jammu": ("VIJU", 32.690, 74.838)}
LAYER = "MODIS_Terra_L3_NDSI_Snow_Cover_Daily"


class AirportReading(BaseModel):
    source: Literal["NOAA Aviation Weather Center · METAR"] = (
        "NOAA Aviation Weather Center · METAR"
    )
    kind: Literal["observed"] = "observed"
    station: Literal["VISR", "VIJU"]
    recorded_at: AwareDatetime
    retrieved_at: AwareDatetime
    valid_until: AwareDatetime
    temperature_c: float = Field(ge=-70, le=60)

    @model_validator(mode="after")
    def check_time(self):
        if not (
            self.recorded_at <= self.retrieved_at < self.valid_until
            and self.valid_until == self.recorded_at + timedelta(minutes=90)
        ):
            raise ValueError("Airport sample outside comparison window")
        return self


def observations(rows, now):
    if not isinstance(rows, list):
        raise TypeError("Invalid airport feed")
    results = {}
    for place, (station, lat, lon) in AIRPORTS.items():
        for row in rows:
            if row.get("icaoId") != station:
                continue
            if any(
                type(row.get(k)) not in (int, float)
                for k in ("obsTime", "temp", "lat", "lon")
            ):
                continue
            if not (abs(row["lat"] - lat) < 0.08 and abs(row["lon"] - lon) < 0.08):
                continue
            stamp = datetime.fromtimestamp(row["obsTime"], UTC)
            if not timedelta() <= now - stamp < timedelta(minutes=90):
                continue
            if place not in results or stamp > results[place].recorded_at:
                results[place] = AirportReading(
                    station=station,
                    recorded_at=stamp,
                    retrieved_at=now,
                    valid_until=stamp + timedelta(minutes=90),
                    temperature_c=row["temp"],
                )
    return results


def airport_refresh(client):
    res = get(
        client,
        "https://aviationweather.gov/api/data/metar",
        {"ids": "VISR,VIJU", "format": "json"},
    )
    return observations(res.json() if res.content else [], datetime.now(UTC))


class SnowImage(BaseModel):
    source: Literal["NASA GIBS · MODIS Terra daily NDSI"] = (
        "NASA GIBS · MODIS Terra daily NDSI"
    )
    day: date
    retrieved_at: AwareDatetime


def checked_image(data):
    png(data)
    with Image.open(BytesIO(data)) as img:
        if getattr(img, "is_animated", False) or img.convert("RGBA").getbbox() is None:
            raise ValueError("No image")
    return data


def snow_images(client, store, today):
    # WMTS may lag the current date. Never substitute a different day under
    # the label requested. Cache the advertised layer date once per UTC day.
    catalog = store / "ndsi.catalog"
    if (
        catalog.exists()
        and datetime.fromtimestamp(catalog.stat().st_mtime, UTC).date() == today
    ):
        latest = date.fromisoformat(catalog.read_text())
    else:
        xml = get(
            client,
            "https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/1.0.0/WMTSCapabilities.xml",
        ).text
        layer = next(
            (
                part
                for part in xml.split("<Layer>")
                if f"<ows:Identifier>{LAYER}</ows:Identifier>" in part
            ),
            "",
        )
        stamp = re.search(r"<Default>([0-9-]{10})</Default>", layer)
        if not stamp:
            raise ValueError("Missing layer date")
        latest = date.fromisoformat(stamp[1])
        catalog.write_text(str(latest))
    for old in store.glob("ndsi-*.png"):
        if old.stem[5:] < str(today - timedelta(days=90)):
            old.unlink()
    result = []
    for offset in range(7):
        day = min(latest, today - timedelta(days=1)) - timedelta(days=offset)
        if (today - day).days > 90:
            continue
        path = store / f"ndsi-{day}.png"
        if not path.exists() and len(result) < 7:
            url = (
                f"https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/{LAYER}"
                f"/default/{day}/GoogleMapsCompatible_Level8/7/51/90.png"
            )
            try:
                data = checked_image(get(client, url).content)
            except httpx.HTTPStatusError as exc:
                if exc.response.status_code == 404:
                    continue
                raise
            except ValueError:
                continue
            with tempfile.NamedTemporaryFile("wb", dir=store, delete=False) as f:
                f.write(data)
            os.replace(f.name, path)
        if path.exists():
            result.append(
                SnowImage(
                    day=day,
                    retrieved_at=datetime.fromtimestamp(path.stat().st_mtime, UTC),
                )
            )
    return result
