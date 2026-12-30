from datetime import timedelta

from backend.cards import cards
from backend.main import snapshot
from backend.planning import (
    IST,
    cloud_base,
    layers,
    light_score,
    rank_days,
    refreeze,
    sun,
)


def test_plan_sources_and_boundaries():
    m = snapshot("jammu")
    plans = {c.key: c for c in cards(m)}
    for key in (
        "cold",
        "gondola",
        "dal",
        "wear",
        "sun",
        "school",
        "walking",
        "picnic",
        "guess",
        "route",
        "ice",
        "breathing",
        "sky",
    ):
        assert "Fictional demo" in plans[key].source and "IST" in plans[key].source
    assert plans["guess"].answer in ("Srinagar", "Jammu", "Tie")
    assert len(plans["walking"].lines) == 7
    assert plans["cold"].level is None
    for row in m.travel_hours:
        row.temperature = -3
    cold = next(c for c in cards(m) if c.key == "cold")
    assert cold.level == "cold" and "CO" in " ".join(cold.lines)
    assert "closure prediction" in plans["school"].lines[-1]


def test_derived_scores():
    m = snapshot("srinagar")
    assert len(layers(0, 25, 35)) == 3 and len(layers(11, 24, 34)) == 1
    assert len(rank_days(m.daily, "Walking")) == 7
    a, b = m.travel_hours[:2]
    a.temperature = 1
    a.precipitation_mm = 1
    b.temperature = 0
    assert refreeze([a, b]) == (a, b)
    b.time += timedelta(hours=8)
    assert refreeze([a, b]) is None
    a.cloud_cover = 30
    a.probability = 0
    a.visibility_m = 20000
    assert light_score(a) == 100
    a.cloud_cover = 99
    assert light_score(a) < 80
    day = m.as_of.astimezone(IST).replace(hour=0, minute=0)
    assert 5 <= sun(day, 34, 75, -0.833, True).hour <= 7
    assert 17 <= sun(day, 34, 75, -0.833, False).hour <= 19
    town = next(s for s in m.decisions.sites if s.place == "gulmarg")
    assert cloud_base(town.series[0], town.elevation_m) > town.elevation_m


def test_all_issue_hours_and_alert_thresholds():
    m = snapshot("srinagar")
    for hour in range(24):
        shift = timedelta(hours=hour - 10)
        current = m.model_copy(deep=True)
        current.as_of += shift
        current.valid_until += shift
        for row in current.travel_hours:
            row.time += shift
            row.cloud_cover = 100
            row.probability = 100
        for site in current.decisions.sites:
            for h in site.series:
                h.time += shift
        plans = {c.key: c for c in cards(current)}
        assert plans["sun"].light_alert_at is None
        assert "school" in plans and "sky" in plans
        for row in current.travel_hours:
            row.cloud_cover = 30
            row.probability = 0
            row.visibility_m = 11000
        assert next(c for c in cards(current) if c.key == "sun").light_alert_at


def test_revision_and_grounded_trips():
    m = snapshot("srinagar")
    plans = {c.key: c for c in cards(m)}
    assert any("cm →" in line for line in plans["snow24"].lines)
    assert all(
        "mm" in line and "visibility" in line for line in plans["compare"].lines[:2]
    )
    assert any("Gulmarg" in line and "IST" in line for line in plans["trip"].lines)
    m.decisions.sites = [s for s in m.decisions.sites if s.place != "gulmarg"]
    plans = {c.key: c for c in cards(m)}
    assert "alternative" not in plans
    assert any(
        "Gulmarg · Regional estimates unavailable" in line
        for line in plans["trip"].lines
    )
