from datetime import timedelta

import pytest
from fastapi.testclient import TestClient

from backend.main import NOW, REPLAY, active_exercises, app

client = TestClient(app)


@pytest.mark.parametrize('city', ['srinagar', 'jammu'])
def test_snapshot(city):
    data = client.get('/weather/' + city).json()
    assert data['demo'] and not data['station_available']
    assert data['warning_checked_at'] is None and data['road_status'] == 'unknown'
    assert len(data['hourly']) == len({h['time'] for h in data['hourly']}) == 24
    assert len(data['daily']) == 7
    assert data['daily'][0]['start'] == '2026-03-26T18:30:00Z'
    assert data['hourly'][0]['time'] == data['as_of']


def test_outside_pilot():
    assert client.get('/weather/leh').status_code == 404


def test_same_hours():
    path = '/weather/srinagar/changes'
    assert client.get(path).json()['status'] == 'comparison_unavailable'
    assert client.get(path + '?since=2').json()['changes'] == []
    changes = client.get(path + '?since=1').json()['changes']
    assert len(changes) == 4
    assert changes[0] == dict(time='2026-03-27T12:30:00Z', before='cloudy', after='rain')


def test_review_filter():
    assert [r['id'] for r in client.get('/events?place=jammu').json()] == ['local-2']


def test_exercise_update_cancel_and_expiration(monkeypatch):
    before_update = NOW - timedelta(hours=2)
    after_update = NOW - timedelta(hours=1)
    assert active_exercises('srinagar', before_update)
    assert not active_exercises('srinagar', after_update)
    assert active_exercises('jammu', after_update)
    assert not active_exercises('jammu', NOW)
    monkeypatch.setitem(REPLAY, 'notices', REPLAY['notices'][:2])
    assert not active_exercises('jammu', NOW + timedelta(minutes=30))
