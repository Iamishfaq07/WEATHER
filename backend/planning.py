"""Local planning heuristics. No provider IO or operational predictions."""

from datetime import datetime, timedelta
from math import acos, cos, degrees, log, pi, radians, sin

from backend.decisions import HOUR, PLACES
from backend.products import IST


def stamp(t):
    return t.astimezone(IST).strftime("%d %b %H:%M")


def score(x):
    return max(0, min(100, round(x)))


def sun(day, lat, lon, altitude, morning):
    """NOAA fractional-year approximation, flat horizon. Return nearest five minutes."""
    angle = 2 * pi * (day.timetuple().tm_yday - 1) / 365
    equation = 229.18 * (
        0.000075
        + 0.001868 * cos(angle)
        - 0.032077 * sin(angle)
        - 0.014615 * cos(2 * angle)
        - 0.040849 * sin(2 * angle)
    )
    dec = (
        0.006918
        - 0.399912 * cos(angle)
        + 0.070257 * sin(angle)
        - 0.006758 * cos(2 * angle)
        + 0.000907 * sin(2 * angle)
        - 0.002697 * cos(3 * angle)
        + 0.00148 * sin(3 * angle)
    )
    phi = radians(lat)
    hour = degrees(
        acos((sin(radians(altitude)) - sin(phi) * sin(dec)) / (cos(phi) * cos(dec)))
    )
    minutes = 720 + 330 - 4 * lon - equation + (-4 if morning else 4) * hour
    return day + timedelta(minutes=round(minutes / 5) * 5)


def light_score(row):
    return score(
        100
        - abs(row.cloud_cover - 30)
        - row.probability * 0.4
        - max(0, 10000 - row.visibility_m) / 250
    )


def cloud_base(row, elevation):
    if not row.humidity:
        return None
    t = row.temperature
    gamma = log(row.humidity / 100) + 17.62 * t / (243.12 + t)
    dew = 243.12 * gamma / (17.62 - gamma)
    return round((elevation + 125 * (t - dew)) / 100) * 100


def refreeze(rows):
    wet = None
    for h in rows:
        if h.temperature > 0 and (h.precipitation_mm > 0 or h.rain_mm > 0):
            wet = h
        if wet and h.temperature <= 0 and h.time - wet.time <= 8 * HOUR:
            return wet, h
    return None


def layers(feels, wind, pm):
    items = [
        "Thermals · pheran · gloves"
        if feels <= 0
        else "Pheran"
        if feels <= 10
        else "Light layers"
    ]
    if wind >= 25:
        items.append("Windproof layer")
    if pm is not None and pm >= 35:
        items.append("Particulate mask")
    return items


def rank_days(days, activity):
    target = 18 if activity == "Walking" else 23
    return sorted(
        days,
        key=lambda d: (d.precipitation_probability + 2 * abs(d.high - target), d.start),
    )


def local_plans(m, add, source):
    rows = m.travel_hours
    t = m.as_of.astimezone(IST)
    day = t.replace(hour=0, minute=0, second=0, microsecond=0)
    night = day + (18 if t.hour >= 6 else -6) * HOUR
    night_rows = [h for h in rows if night <= h.time < night + 12 * HOUR]
    cold = min(night_rows, key=lambda h: h.temperature)
    danger = cold.temperature <= -3
    safety = [
        "Insulate exposed pipes. Never thaw with flame.",
        "Ventilate. Never sleep with an unvented bukhari or gas heater.",
        "CO · Headache, dizziness or nausea? Get outside and seek emergency help.",
        "Keep kangri away from bedding and skin. No charcoal indoors.",
    ]
    add(
        "cold",
        "Protect pipes tonight" if danger else "Night low",
        [f"{stamp(cold.time)} IST · {cold.temperature} °C"]
        + (safety if danger else []),
        ["Farmer", "Student"],
        "cold" if danger else None,
    )
    sites = {s.place: s for s in m.decisions.sites if s.series}
    g = sites.get("gulmarg")
    lines = []
    if g:
        base = cloud_base(g.series[0], g.elevation_m)
        lines = [
            f"Gulmarg · {stamp(g.series[0].time)} IST · 24 h {g.snow24:g} cm"
            + (f" · 7 d {g.snow7:g} cm" if g.snow7 is not None else ""),
            "Carry chains · check rules"
            if g.snow24 or g.series[0].temperature <= 0
            else "Check chain rules",
        ]
        if base is not None:
            lines.append(f"Cloud base proxy ~{base} m")
        for phase, name in enumerate(("kongdoori", "apharwat"), 1):
            s = sites.get(name)
            if s:
                wind = (
                    "Wind disruption possible"
                    if s.wind_kmh >= 35
                    else "Below wind screen"
                )
                view = score(
                    s.visibility_m / 100
                    - (40 if base is not None and base < s.elevation_m else 0)
                )
                lines.append(
                    f"{name.title()} · {stamp(s.series[0].time)} IST · {wind} · {s.wind_kmh:g} km/h · View {view}/100 · retrieved {stamp(s.retrieved_at)} IST"
                )
        lines.append("Check operator. No lift status.")
    add(
        "gondola",
        "Gulmarg · Gondola",
        lines or ["Regional estimates unavailable."],
        ["Tourist"],
        citation=source
        + (f" · Gulmarg · retrieved {stamp(g.retrieved_at)} IST" if g else ""),
    )
    sr = sites.get("srinagar")
    streak = longest = 0
    if sr:
        for h in sr.series[:24]:
            streak = streak + 1 if h.temperature < 0 else 0
            longest = max(streak, longest)
    start = day.replace(
        month=12, day=21, year=day.year - (day.month == 1 and day.day <= 29)
    )
    if day >= start + 40 * 24 * HOUR:
        start = start.replace(year=start.year + 1)
    remaining = ((start + 40 * 24 * HOUR if day >= start else start) - day).days
    season = "Chillai Kalan" if day >= start else "Until Chillai Kalan"
    add(
        "dal",
        "Dal · freezing pressure" if longest >= 6 else "Dal · cold exposure",
        [
            f"Srinagar · {stamp(sr.series[0].time)} IST · 24 h · {longest} h < 0 °C · retrieved {stamp(sr.retrieved_at)} IST"
            if sr
            else "Regional estimates unavailable.",
            f"{season} · {remaining} d",
            "Air only. Ice unknown. Stay off lake ice.",
        ],
        ["Tourist", "Student"],
    )
    aq = m.air_quality
    airsource = (
        source
        if not aq or m.demo
        else source + f" · {aq.label} · retrieved {stamp(aq.retrieved_at)} IST"
    )
    wear = layers(m.feels, m.wind, aq.pm2_5 if aq else None)
    add(
        "wear",
        " · ".join(wear),
        [
            f"{stamp(t)} IST · Feels {m.feels} °C · Wind {m.wind} km/h",
            "≤0 °C · Thermals · pheran · gloves",
            "1–10 °C · Pheran",
            ">10 °C · Light layers",
            safety[-1],
        ],
        ["Student", "Tourist"],
        citation=airsource,
    )
    lat, lon, _ = PLACES[m.place_id]
    events = []
    bright = []
    for morning in (True, False):

        def event(d, alt, morning=morning):
            return sun(d, lat, lon, alt, morning)

        d = day if event(day, -0.833) > t else day + 24 * HOUR
        at = event(d, -0.833)
        row = min(rows, key=lambda h: abs(h.time - at))
        value = light_score(row)
        if value >= 80:
            bright.append(at)
        verdict = "Promising" if value >= 80 else "Mixed" if value >= 50 else "Poor"
        windows = []
        for name, a, b in [("Golden", -4, 6), ("Blue", -6, -4)]:
            lo, hi = sorted([event(d, a), event(d, b)])
            windows.append(f"{name} {lo:%H:%M}–{hi:%H:%M}")
        events.append(
            f"{'Sunrise' if morning else 'Sunset'} · {verdict} · {value}/100 · ~{stamp(at)} IST · "
            + " · ".join(windows)
        )
    add(
        "sun",
        "Light outlook",
        events + ["Flat horizon · approximate"],
        ["Tourist"],
        light_alert_at=min(bright).isoformat() if bright else None,
    )
    school = [r for r in rows if day + 31 * HOUR <= r.time < day + 34 * HOUR]
    causes = []
    if any(h.snowfall_cm > 0 for h in school):
        causes.append("Snow")
    if min(h.visibility_m for h in school) < 1000:
        causes.append("Low visibility")
    if min(h.temperature for h in school) <= -3:
        causes.append("cold")
    add(
        "school",
        "Allow extra time" if causes else "School run",
        [
            f"{stamp(school[0].time)}–09:00 IST · "
            + " · ".join(
                causes
                + [f"{max(h.probability for h in school)}% max precipitation chance"]
            ),
            "No closure prediction. Check school.",
        ],
        ["Student"],
    )
    for activity in ("Walking", "Picnic"):
        order = rank_days(m.daily, activity)
        add(
            activity.lower(),
            activity + " · " + stamp(order[0].start)[:6],
            [
                f"{stamp(d.start)[:6]} IST · {d.high} °C · {d.precipitation_probability}% max precipitation chance"
                for d in order
            ],
            ["Tourist"],
        )
    pair = [sites.get(k) for k in ("srinagar", "jammu")]
    if all(pair) and all(s.series[0].time <= day + 23 * HOUR for s in pair):
        target = day + 23 * HOUR
        temps = [
            next(h.temperature for h in s.series if h.time == target) for s in pair
        ]
        add(
            "guess",
            "Which is warmer?",
            [
                f"{stamp(target)} IST",
                *[
                    f"{s.place.title()} · {v} °C · retrieved {stamp(s.retrieved_at)} IST"
                    for s, v in zip(pair, temps)
                ],
            ],
            answer="Tie"
            if temps[0] == temps[1]
            else "Srinagar"
            if temps[0] > temps[1]
            else "Jammu",
        )
    route = []
    for name, offset in zip(("jammu", "patnitop", "banihal", "srinagar"), (0, 3, 5, 8)):
        s = sites.get(name)
        eta = t + HOUR * (offset + 1)
        if not s:
            route.append(name.title() + " · Regional estimates unavailable.")
            continue
        h = next(r for r in s.series if r.time == eta)
        caution = h.visibility_m < 1000 or h.snowfall_cm > 0 or h.temperature <= 0
        route.append(
            f"{name.title()} · {stamp(eta)} IST · "
            + ("Caution · " if caution else "")
            + f"{h.temperature} °C · {h.visibility_m} m visibility · {h.snowfall_cm:g} cm · retrieved {stamp(s.retrieved_at)} IST"
        )
    add(
        "route",
        "NH-44 · Weather only",
        [
            "Example schedule · no traffic estimate",
            *route,
            "No official warning or travel status.",
        ],
        ["Driver"],
    )
    ice = refreeze(rows)
    add(
        "ice",
        "Refreeze possible" if ice else "Refreeze screen",
        (
            [
                f"{stamp(ice[0].time)} IST · {ice[0].temperature} °C → {stamp(ice[1].time)} IST · {ice[1].temperature} °C",
                f"Review departure before {stamp(ice[1].time - HOUR)} IST",
            ]
            if ice
            else ["No matching signal"]
        )
        + ["Road surface unknown."],
        ["Driver"],
    )
    if aq and 5 <= t.hour < 11 and m.decisions.air_episode:
        stress = 1 + int(m.feels <= 5) + int(m.humidity < 35)
        add(
            "breathing",
            "Limit outdoor exertion",
            [
                f"{stamp(t)} IST · {stress}/3 · {m.feels} °C · PM₂.₅ {aq.pm2_5:g} µg/m³ · {m.humidity}%",
                "Particulate mask",
            ],
            ["Student"],
            citation=airsource,
        )
    sky = []
    for h in night_rows:
        if 6 <= h.time.astimezone(IST).hour < 19:
            continue
        phase = (
            (h.time - datetime(2000, 1, 6, 23, 44, tzinfo=IST)).total_seconds()
            / 86400
            / 29.53059
        ) % 1
        moon = round(50 * (1 - cos(2 * pi * phase)))
        sky.append(
            (
                score(
                    100
                    - h.cloud_cover * 0.65
                    - moon * 0.2
                    - max(0, 10000 - h.visibility_m) / 500
                ),
                h,
                moon,
            )
        )
    if sky:
        value, h, moon = max(sky, key=lambda a: a[0])
        add(
            "sky",
            "Aasmaan · " + stamp(h.time) + " IST",
            [
                f"{value}/100 · Cloud {h.cloud_cover}% · Moon ~{moon}% · {h.visibility_m} m visibility"
            ]
            + [f"{stamp(r.time)} IST · {v}/100" for v, r, _ in sky],
            ["Tourist"],
        )

    # Compare two complete upcoming blocks, using the same hourly forecast.
    blocks = []
    for hour in (20, 7):
        origin = day + hour * HOUR
        if origin < t:
            origin += 24 * HOUR
        block = [h for h in rows if origin < h.time <= origin + 3 * HOUR]
        wet = sum(r.precipitation_mm for r in block)
        visibility = min(r.visibility_m for r in block)
        blocks.append(
            (
                wet,
                -visibility,
                f"{stamp(origin)}–{hour + 3:02d}:00 IST · {wet:g} mm · {visibility} m visibility",
            )
        )
    winner = min(blocks, key=lambda b: b[:2])
    add(
        "compare",
        "Compare departures",
        [b[2] for b in blocks]
        + [
            "Tie"
            if blocks[0][:2] == blocks[1][:2]
            else "Less rain or better visibility · " + winner[2],
            "No official warning or travel status.",
        ],
        ["Driver"],
    )
    trip = []
    for name in ("jammu", "srinagar", "gulmarg"):
        s = sites.get(name)
        if not s:
            trip.append(name.title() + " · Regional estimates unavailable.")
            continue
        for local in (day, day + 24 * HOUR):
            hours = [
                r
                for r in s.series
                if local <= r.time < local + 24 * HOUR and r.time >= t
            ]
            if not hours:
                continue
            low = min(h.temperature for h in hours)
            kit = layers(low, s.wind_kmh, None)
            if any(h.precipitation_mm for h in hours):
                kit.append("Waterproof layer")
            trip.append(
                f"{name.title()} · {stamp(hours[0].time)}–{hours[-1].time.astimezone(IST):%H:%M} IST · {low} °C · "
                + " · ".join(kit)
                + f" · retrieved {stamp(s.retrieved_at)} IST"
            )
    add("trip", "Trip layers", trip, ["Tourist"])
    if g and "sonamarg" in sites and sites["sonamarg"].snow24 > g.snow24:
        s = sites["sonamarg"]
        add(
            "alternative",
            "Compare Sonamarg",
            [
                f"24 h · Sonamarg {s.snow24:g} cm · {stamp(s.series[0].time)} IST · retrieved {stamp(s.retrieved_at)} IST",
                f"Gulmarg {g.snow24:g} cm · {stamp(g.series[0].time)} IST · retrieved {stamp(g.retrieved_at)} IST",
                "No official warning or travel status.",
            ],
            ["Tourist"],
        )
