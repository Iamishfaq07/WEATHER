from datetime import timedelta

from backend.decisions import HOUR, decisions, score, timing
from backend.main import snapshot


def test_end_stamped_amount_windows_and_gaps():
    m = snapshot("srinagar")
    a, b, c = m.decisions.windows
    assert (a.kind, b.kind, c.kind) == ("dry", "rain", "dry")
    assert b.start == m.as_of + 8 * HOUR and b.end == m.as_of + 10 * HOUR and b.amount == 3.2
    assert c.continues and c.end == m.as_of + 24 * HOUR
    rows = m.hourly[3:7]
    for row, n in zip(rows, [1, 3, 3, 1]):
        row.snowfall_cm = n
    w = timing(rows)[0]
    assert (
        w.unit == "cm" and w.amount == 8 and w.peak_start == rows[0].time and w.peak_end == rows[2].time
    )
    rows[1].time += timedelta(minutes=10)
    assert len(timing(rows)) > 1


def test_grounded_fixture_and_episode():
    j = snapshot("jammu")
    assert j.kind == j.air_quality.kind == "fictional"
    assert j.decisions.air_episode and not j.decisions.outlook
    assert all("Fictional" in c.source for c in j.cards)
    s = snapshot("srinagar")
    assert s.decisions.outlook == "orange"
    assert not s.decisions.air_episode
    assert s.decisions.sites[0].snow24 >= s.decisions.sites[-1].snow24
    f = s.travel_hours[0]
    f.temperature = -2
    f.condition = "storm"
    d = decisions(s.travel_hours, [])
    assert d.frost and d.chill_hours == 1 and d.storm_proxy and d.air_episode is None


def test_no_premature_score():
    pairs = [dict(error=2, match=True)] * 23
    assert score(pairs).mean_absolute_error_c is None
    assert score(pairs + [dict(error=2, match=False)]).snow_agreement_pct == 96


def test_temperature_and_accumulation_units():
    from backend.cards import imperial

    assert imperial("2.54–5.08 cm · 25.4 mm · 0 °C") == "1.00–2.00 in · 1.00 in · 32 °F"
    assert imperial("MAE 2 °C") == "MAE 3.6 °F"
