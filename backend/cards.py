"""A single presentation contract for both clients. Pure, deterministic and offline."""

from datetime import timedelta

from pydantic import BaseModel

from backend.decisions import LEVELS, PLACES
from backend.products import AIR_LABEL, IST


class Card(BaseModel):
    key: str
    title: str
    imperial_title: str
    lines: list[str]
    imperial: list[str]
    source: str
    audience: list[str]
    level: str | None = None
    answer: str | None = None
    light_alert_at: str | None = None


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

    def add(key, title, lines, audience=(), level=None, citation=source, **extra):
        out.append(
            Card(
                key=key,
                **extra,
                title=title,
                imperial_title=imperial(title),
                lines=lines,
                imperial=[imperial(l) for l in lines],
                audience=list(audience),
                level=level,
                source=citation,
            )
        )

    def revision(site):
        if not site.previous_issue or site.previous24 is None or not site.series:
            return ""
        current = next(
            (r.time - timedelta(hours=1) for r in site.series[1:] if r.snowfall_cm > 0),
            None,
        )
        if current == site.previous_onset and site.previous24 == site.snow24:
            return ""

        def when(value):
            return stamp(value) + " IST" if value else "–"

        return f" · {stamp(site.previous_issue)} IST → {stamp(site.series[0].time)} IST · Snow {site.previous24:g} cm → {site.snow24:g} cm · Start {when(site.previous_onset)} → {when(current)} · Revised model hours"

    wet = [w for w in d.windows if w.kind != "dry"]
    dry = [w for w in d.windows if w.kind == "dry"]
    title = (
        "No measurable wet window in this run"
        if not wet
        else f"{wet[0].kind.title()} expected around {stamp(wet[0].start)} IST"
    )
    h = m.hourly[0]
    ending = [
        f"{name} {value:g} {unit}"
        for name, value, unit in (
            ("snow", h.snowfall_cm, "cm"),
            ("rain", h.rain_mm, "mm"),
            (
                "precipitation",
                h.precipitation_mm if not (h.rain_mm or h.snowfall_cm) else 0,
                "mm",
            ),
        )
        if value > 0
    ]
    if ending:
        title = (
            f"Hour ending {stamp(t)} IST · "
            + " · ".join(ending)
            + (f" · {title}" if wet else " · easing expected")
        )
    elif h.probability >= 30 or h.condition in (
        "rain",
        "snow",
        "drizzle",
        "storm",
        "freezing",
    ):
        title = (
            f"Hour ending {stamp(t)} IST · signal only · {h.probability}% · 0 mm"
            + (f" · {title}" if wet else "")
        )
    lines = [
        f"{w.kind.title()} · {between(w.start, w.end)}{' or later' if w.continues else ''} · {w.amount:g} {w.unit} · peak {between(w.peak_start, w.peak_end)} · max precipitation chance {w.probability}%"
        for w in wet
    ]
    lines += [
        f"Drier gap · {between(w.start, w.end)} · max chance {w.probability}%"
        for w in dry
    ]
    signals = [
        stamp(r.time)
        for r in m.travel_hours[1:25]
        if not (r.precipitation_mm or r.snowfall_cm or r.rain_mm)
        and (
            r.probability >= 30
            or r.condition in ("rain", "snow", "drizzle", "storm", "freezing")
        )
    ]
    for site in d.sites:
        if site.place == m.place_id and revision(site):
            lines.insert(0, revision(site).strip(" ·"))
    if signals:
        lines.append("Signal only · 0 mm · " + ", ".join(signals) + " IST")
    add(
        "timing",
        title,
        lines or ["Timing uncertain. No qualifying dry gap."],
        ["Student", "Farmer"],
    )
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
            air.append(
                "Still morning air can trap particles. The cause here is unknown."
            )
        air.append(
            "Mausam JK screening threshold · PM₂.₅ ≥35 µg/m³ · hourly, not regulatory"
        )
        if not m.demo and m.retrieved_at - aq.retrieved_at > timedelta(hours=1):
            air.insert(0, f"Stale · retrieved {stamp(aq.retrieved_at)} IST")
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
        "Allow extra time in poor visibility"
        if d.outlook
        else "Visibility along your day",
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
            [
                f"{city} · {period} · minimum {min(v)} m",
                "No official warning or travel status.",
            ],
            ["Driver", "Student"],
            {"yellow": "limited", "orange": "low", "red": "very low"}[d.outlook],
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

    def coverage(count):
        return f"{d.expected_places - count} of {d.expected_places} places unavailable"

    def issue(s):
        return s.series[0].time if s.series else t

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
            rows.append(
                f"{s.place.title()} · {total:g} cm{spread}{revision(s) if n == 24 else ''} · {between(issue(s), issue(s) + timedelta(hours=n))} · retrieved {stamp(s.retrieved_at)} IST"
            )
        add(
            "snow" + col,
            "Expected snow by place",
            [coverage(len(rows))] + (rows or ["Full interval unavailable."]),
            ["Tourist", "Driver"],
            citation=source.split(" · ", 1)[1],
        )
    levels = {s.place: s for s in d.sites}
    add(
        "gulmarg",
        "Compare Gulmarg elevations",
        [
            coverage(d.present_places),
            f"{len(set(LEVELS) - set(levels))} of 3 levels unavailable",
        ]
        + [
            f"{name.title()} · ~{s.elevation_m} m · {s.snow24:g} cm next 24 h · {stamp(issue(s))} IST · {s.wind_kmh:g} km/h · {s.visibility_m} m visibility · {stamp(s.retrieved_at)} IST"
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
    from backend.planning import local_plans

    local_plans(m, add, source)
    return out


def imperial(text):
    """Convert both endpoints together. Temperature errors are deltas."""
    import re

    def amount(match):
        scale = 25.4 if match[3] == "mm" else 2.54
        values = [
            f"{float(x) / scale:.2f}" for x in (match[1], match[2]) if x is not None
        ]
        return "–".join(values) + " in"

    text = re.sub(r"(\d+(?:\.\d+)?)(?:–(\d+(?:\.\d+)?))? (cm|mm)\b", amount, text)
    if "hourly metres (m)" in text:
        prefix, values = text.rsplit(" · ", 1)
        text = (
            prefix.replace("hourly metres (m)", "hourly miles (mi)")
            + " · "
            + " → ".join(f"{int(v) / 1609.344:.2f}" for v in values.split(" → "))
        )
    text = re.sub(
        r"(\d+(?:\.\d+)?) km/h", lambda v: f"{float(v[1]) / 1.609344:.1f} mph", text
    )
    text = re.sub(r"(\d+) m\b", lambda v: f"{float(v[1]) * 3.28084:.0f} ft", text)
    text = text.replace("1–10 °C", "34–50 °F")
    return re.sub(
        r"(-?\d+(?:\.\d+)?) °C",
        lambda m: f"{float(m[1]) * 1.8 + (0 if 'MAE' in text else 32):g} °F",
        text,
    )
