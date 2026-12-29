"""A single presentation contract for both clients. Pure, deterministic and offline."""

from datetime import timedelta

from pydantic import BaseModel

from backend.decisions import LEVELS, PLACES
from backend.products import AIR_LABEL, IST


class Card(BaseModel):
    key: str
    title: str
    lines: list[str]
    imperial: list[str]
    source: str
    audience: list[str]
    level: str | None = None


def stamp(t):
    return t.astimezone(IST).strftime("%d %b %H:%M")


def between(a, b):
    return f"{stamp(a)}–{stamp(b)} IST"


def cards(m):
    d, aq = m.decisions, m.air_quality
    t = m.as_of
    city = m.place_id.title()
    label = "Fictional demo" if m.demo else "Open-Meteo estimate · CC BY 4.0"
    source = f"{city} · {label} · {stamp(m.retrieved_at)} IST · valid to {stamp(m.valid_until)} IST"
    out = []

    def add(key, title, lines, audience=(), level=None, citation=source):
        out.append(
            Card(
                key=key,
                title=title,
                lines=lines,
                imperial=[imperial(l) for l in lines],
                audience=list(audience),
                level=level,
                source=citation,
            )
        )

    wet = [w for w in d.windows if w.kind != "dry"]
    dry = [w for w in d.windows if w.kind == "dry"]
    title = (
        "No measurable wet window in this run"
        if not wet
        else f"{wet[0].kind.title()} expected around {stamp(wet[0].start)} IST"
    )
    lines = [
        f"{w.kind.title()} · {between(w.start, w.end)}{' or later' if w.continues else ''} · {w.amount:g} {w.unit} · peak {between(w.peak_start, w.peak_end)} · max precipitation chance {w.probability}%"
        for w in wet
    ]
    lines += [f"Drier gap · {between(w.start, w.end)} · max chance {w.probability}%" for w in dry]
    add("timing", title, lines or ["Timing uncertain. No qualifying dry gap."], ["Student", "Farmer"])
    if not aq:
        add(
            "air",
            "Air estimates unavailable",
            ["No station reading. Check local guidance."],
            ["Student"],
        )
    else:
        peak = max(aq.hourly, key=lambda r: r.pm2_5)
        air = [
            "PM₂.₅ %.1f µg/m³ · PM₁₀ %.1f µg/m³ · US AQI %d · European AQI %d"
            % (aq.pm2_5, aq.pm10, aq.us_aqi, aq.european_aqi),
            f"Peak PM₂.₅ · {peak.pm2_5:g} µg/m³ at {stamp(peak.time)} IST",
        ]
        if 5 <= peak.time.astimezone(IST).hour < 11:
            air.append("Still morning air can trap particles. The cause here is unknown.")
        if d.air_episode:
            air.append(
                "Reduce strenuous outdoor activity. Consider a well-fitting particulate mask on the school run and filtered indoor air."
            )
        citation = (
            source
            if m.demo
            else f"{city} · {AIR_LABEL} · {aq.attribution} · {stamp(aq.retrieved_at)} IST · valid to {stamp(aq.valid_until)} IST"
        )
        add(
            "air",
            "Elevated particles expected" if d.air_episode else "Air at a glance",
            air,
            ["Student"],
            "episode" if d.air_episode else None,
            citation,
        )
    v = d.visibility_m
    period = between(t, t + timedelta(hours=6))
    add(
        "visibility",
        "Allow extra time in poor visibility" if d.outlook else "Visibility along your day",
        [
            f"{period} · hourly metres (m) · " + " → ".join(map(str, v)),
            "This city forecast cannot confirm fog or the status of Srinagar airport or NH-44. Check official updates.",
        ],
        ["Driver", "Student"],
    )
    if d.outlook:
        add(
            "outlook",
            "Mausam JK model outlook · low visibility"
            if not m.demo
            else "Fictional visibility exercise",
            [f"{city} · {period} · minimum {min(v)} m", "No official warning or travel status."],
            ["Driver", "Student"],
            d.outlook,
        )
    f = m.freezing_level_m
    line = (
        ["Freezing height unavailable."]
        if f is None
        else [
            f"Estimated 0 °C level · {f} m above sea level",
            " · ".join(
                f"{name.title()} ~{PLACES[name][2]} m "
                + (
                    "near"
                    if abs(PLACES[name][2] - f) <= 250
                    else "above"
                    if PLACES[name][2] > f
                    else "below"
                )
                for name in ("srinagar", "gulmarg")
            ),
            "One model column. Snow also depends on moisture and the air below this level.",
        ]
    )
    add("freezing", "Where air reaches freezing", line, ["Tourist", "Driver"])
    for n, col in [(24, "24"), (168, "7")]:
        rows = []
        for s in sorted(d.sites, key=lambda r: -(getattr(r, "snow" + col) or 0)):
            total = getattr(s, "snow" + col)
            if s.place in LEVELS[1:] or total is None:
                continue
            old = getattr(s, "previous" + col)
            spread = (
                f" · runs {min(total, old):g}–{max(total, old):g} cm"
                if old is not None and old != total
                else ""
            )
            rows.append(f"{s.place.title()} · {total:g} cm{spread} · {stamp(s.retrieved_at)} IST")
        add(
            "snow" + col,
            "Expected snow by place",
            [between(t, t + timedelta(hours=n))] + (rows or ["Full interval unavailable."]),
            ["Tourist", "Driver"],
            citation=source.split(" · ", 1)[1],
        )
    levels = {s.place: s for s in d.sites}
    add(
        "gulmarg",
        "Compare Gulmarg elevations",
        [
            f"{name.title()} · ~{s.elevation_m} m · {s.snow24:g} cm next 24 h · now {s.wind_kmh:g} km/h · {s.visibility_m} m visibility · {stamp(s.retrieved_at)} IST"
            for name in LEVELS
            if (s := levels.get(name))
        ]
        or ["Regional estimates unavailable."],
        ["Tourist"],
        citation=source.split(" · ", 1)[1],
    )
    add(
        "orchard",
        "Frost possible" if d.frost else "Orchard outlook",
        [
            f"Next 24 h · {d.chill_hours} h below 7 °C · short-term apple chill proxy",
            "Storm code present. Hail is possible, unconfirmed."
            if d.storm_proxy
            else "No storm code. This proxy cannot rule out hail.",
        ],
        ["Farmer"],
    )
    c = d.comparison
    details = []
    if c.earlier_snow_cm is not None:
        details.append(
            f"Hour ending {stamp(t)} IST · six-hour forecast {c.earlier_snow_cm:g} cm → revised estimate {c.revised_snow_cm:g} cm"
        )
    details.append(
        "Waiting for 24 matched model hours."
        if c.mean_absolute_error_c is None
        else f"{c.samples} matched hours · temperature MAE {c.mean_absolute_error_c:g} °C · snow occurrence agreement {c.snow_agreement_pct}%"
    )
    details.append("No station verification or climate normal available.")
    add("verification", "Forecast vs later model", details)
    if d.winter:
        add(
            "winter",
            "Chillai Kalan",
            ["Kashmir’s traditional cold season runs from 21 December to 29 January."],
        )
    return out


def imperial(text):
    """Convert both endpoints together. Temperature errors are deltas."""
    import re

    def amount(match):
        scale = 25.4 if match[3] == "mm" else 2.54
        values = [f"{float(x) / scale:.2f}" for x in (match[1], match[2]) if x is not None]
        return "–".join(values) + " in"

    text = re.sub(r"(\d+(?:\.\d+)?)(?:–(\d+(?:\.\d+)?))? (cm|mm)\b", amount, text)
    return re.sub(
        r"(-?\d+(?:\.\d+)?) °C",
        lambda m: f"{float(m[1]) * 1.8 + (0 if 'MAE' in text else 32):g} °F",
        text,
    )
