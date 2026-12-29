"""Generate synthetic contracts in an isolated temp directory. No writer or HTTP."""

import tempfile
from datetime import UTC, datetime, timedelta
from pathlib import Path

from backend import pilot as p

t = datetime.now(UTC)
mid = t.astimezone(p.IST).replace(hour=0, minute=0, second=0, microsecond=0)
lat, lon = p.POINTS["srinagar"]
a = dict(latitude=lat, longitude=lon, elevation=1585, utc_offset_seconds=19800, timezone="Asia/Kolkata")


def fill(raw, fields, n, key="hourly", step=1):
    raw[key + "_units"] = dict(time="iso8601", **{k: v[0] for k, v in fields.items()})
    raw[key] = {k: [0] * n for k in fields}
    raw[key]["time"] = [
        (mid + timedelta(hours=i * step)).strftime("%Y-%m-%dT%H:%M" if step == 1 else "%Y-%m-%d")
        for i in range(n)
    ]


air = a.copy()
fill(a, p.HOURLY | p.FREEZING, 192)
fill(a, p.DAILY, 8, "daily", 24)
fill(air, p.AIR, 72)
air["hourly"]["pm2_5"] = [50] * 72
a["hourly"]["freezing_level_height"] = [1700] * 192
a["hourly"]["visibility"] = [435] * 192
a["hourly"]["weather_code"] = [71] * 192
a["hourly"]["precipitation_probability"] = [65] * 192
a["hourly"]["precipitation"] = [0.15] * 192
a["hourly"]["snowfall"] = [0.2] * 192
m, rows = p.decode("srinagar", a, t)
m.air_quality = p.air_quality(air, t, (lat, lon), m.as_of)
m.decisions = p.decisions(rows, m.decisions.sites, m.air_quality)
m.cards = p.cards(m)

frames = [{"path": "/v2/radar/" + str(i), "time": int(t.timestamp()) - 600 * (2 - i)} for i in range(3)]
rad = p.radar_manifest(dict(host="https://tilecache.rainviewer.com", radar=dict(past=frames)), t)
directory = Path(tempfile.mkdtemp(prefix="synthetic-mausam-"))
(directory / "synthetic-estimate.json").write_text(m.model_dump_json())
(directory / "synthetic-radar.json").write_text(rad.model_dump_json())
print(directory)
