import json
from datetime import datetime, timedelta

import anthropic
import httpx2
import pytest
from fastapi.testclient import TestClient

from backend import ask, pilot
from backend.main import app
from backend.tests.test_pilot import now, sample  # noqa: F401

client = TestClient(app)
BODY = dict(place="srinagar", question="Will it snow tonight?")


def message(text="Snow is forecast at 23:00.", stop="end_turn"):
    content = [dict(type="thinking", thinking="", signature="x")]
    if text:
        content.append(dict(type="text", text=text))
    return dict(
        id="msg_test",
        type="message",
        role="assistant",
        model=ask.MODEL,
        content=content,
        stop_reason=stop,
        stop_sequence=None,
        usage=dict(input_tokens=10, output_tokens=5),
    )


@pytest.fixture
def claude(sample, monkeypatch):  # noqa: F811
    """The real SDK over a mocked transport, with one live stored forecast."""
    pilot.publish("srinagar", sample, now)
    clock = [now]

    class Clock(datetime):
        @classmethod
        def now(cls, tz=None):
            return clock[0].astimezone(tz)

    sent, replies = [], []

    def handle(request):
        sent.append(json.loads(request.content))
        status, body = replies.pop(0) if replies else (200, message())
        return httpx2.Response(status, json=body, headers={"request-id": "req_test"})

    fake = anthropic.Anthropic(
        api_key="test",
        max_retries=0,
        http_client=httpx2.Client(transport=httpx2.MockTransport(handle)),
    )
    monkeypatch.setattr(ask, "datetime", Clock)
    monkeypatch.setattr(ask, "claude", lambda: fake)
    monkeypatch.setattr(ask, "budget", ask.Budget())
    monkeypatch.setenv("ANTHROPIC_API_KEY", "test")
    fake.sent, fake.replies, fake.clock = sent, replies, clock
    return fake


def test_answer_is_grounded_and_dated(claude):
    snow = "پیش گوئی کے مطابق 23:00 پر برف باری ہوگی۔"
    claude.replies.append((200, message(text=snow)))
    response = client.post("/ask", json=BODY | {"language": "ur"})
    assert response.status_code == 200, response.text
    assert response.headers["cache-control"] == "no-store"
    data = response.json()
    assert data["answer"] == snow
    assert data["kind"] == "ai_summary" and "Not an official warning" in data["label"]
    assert data["valid_until"] == "2026-06-12T18:30:00Z"
    [request] = claude.sent
    prompt = request["messages"][0]["content"]
    assert request["model"] == "claude-haiku-5-5"
    assert "Will it snow tonight?" in prompt and prompt.endswith("Answer in Urdu.")
    assert "Will it snow" not in request["system"]
    # The 23:00 IST row carries the fixture's visibility, in local time.
    assert "Fri 12 Jun 23:00 | 0 | snow | 0% | 0.0 | 0.0 | 3420 |" in prompt
    assert "Air quality: unavailable" in prompt


@pytest.mark.parametrize(
    "language, text",
    [
        ("ur", "The question asks about tonight. " * 4 + "آج رات سردی ہوگی۔"),
        ("hi", "Snow is forecast at 23:00."),
        ("en", "Hmm, wait. " * 80),
    ],
)
def test_working_notes_and_wrong_script_are_not_shown(claude, language, text):
    claude.replies.append((200, message(text=text)))
    assert client.post("/ask", json=BODY | {"language": language}).status_code == 502


def test_imperial_values_are_converted_before_claude_sees_them(claude):
    assert client.post("/ask", json=BODY | {"units": "imperial"}).status_code == 200
    prompt = claude.sent[0]["messages"][0]["content"]
    assert "Fri 12 Jun 23:00 | 32 | snow | 0% | 0.0 | 0.0 | 2.1 |" in prompt
    assert "°F" in prompt and "mph" in prompt
    assert not any(unit in prompt for unit in ("°C", " mm", " cm", "km/h"))


@pytest.mark.parametrize(
    "change, status",
    [
        ({"place": "delhi"}, 404),
        ({"place": "jammu"}, 503),  # covered, but nothing stored
        ({"question": "  "}, 422),
        ({"question": "x" * 301}, 422),
        ({"language": "fr"}, 422),
        ({"units": "kelvin"}, 422),
    ],
)
def test_invalid_requests_never_reach_claude(claude, change, status):
    assert client.post("/ask", json=BODY | change).status_code == status
    assert not claude.sent


def test_expired_forecast_and_missing_key_are_refused(claude, monkeypatch):
    claude.clock[0] = now + timedelta(minutes=1)
    assert client.post("/ask", json=BODY).status_code == 503
    claude.clock[0] = now
    monkeypatch.delenv("ANTHROPIC_API_KEY")
    assert client.post("/ask", json=BODY).status_code == 503
    assert client.get("/pilot/weather/srinagar").status_code == 200
    assert not claude.sent


@pytest.mark.parametrize(
    "reply, status",
    [
        ((200, message(stop="refusal", text="")), 422),
        ((200, message(stop="max_tokens")), 502),
        ((200, message(text="")), 502),
        ((401, {"type": "error", "error": {"type": "authentication_error", "message": "private"}}), 503),
        ((429, {"type": "error", "error": {"type": "rate_limit_error", "message": "private"}}), 503),
        ((529, {"type": "error", "error": {"type": "overloaded_error", "message": "private"}}), 503),
    ],
)
def test_failures_are_plain_and_keep_the_question_out_of_logs(claude, capsys, reply, status):
    claude.replies.append(reply)
    response = client.post("/ask", json=BODY)
    assert response.status_code == status
    logs = capsys.readouterr().out
    assert "ask" in logs and "snow tonight" not in logs
    assert "private" not in response.text + logs


def test_limits_per_person_and_per_day(claude, monkeypatch):
    monkeypatch.setenv("MAUSAM_PROXY", "1")
    monkeypatch.setenv("MAUSAM_ASK_PER_HOUR", "2")
    monkeypatch.setenv("MAUSAM_ASK_PER_DAY", "3")

    def post(ip):
        return client.post("/ask", json=BODY, headers={"X-Real-IP": ip})

    assert [post(f"2001:db8::{i}").status_code for i in (1, 2, 3)] == [200, 200, 429]
    assert [post(f"192.0.2.{i}").status_code for i in (1, 2)] == [200, 429]
    assert int(post("192.0.2.3").headers["retry-after"]) > 0
    assert len(claude.sent) == 3


def test_address_header_is_ignored_without_a_proxy(claude, monkeypatch):
    monkeypatch.setenv("MAUSAM_ASK_PER_HOUR", "1")
    codes = [
        client.post("/ask", json=BODY, headers={"X-Real-IP": f"192.0.2.{i}"}).status_code
        for i in (1, 2)
    ]
    assert codes == [200, 429]


@pytest.mark.parametrize("reply", ["Expect 999.9 cm tomorrow.", "The highway is closed."])
def test_unsupported_claim_is_not_shown(claude, reply):
    claude.replies.append((200, message(text=reply)))
    assert client.post("/ask", json=BODY).status_code == 502
