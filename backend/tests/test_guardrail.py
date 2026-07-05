"""Crisis guardrail: a crisis phrase returns CRISIS_RESPONSE and never calls the LLM."""
from __future__ import annotations

import app.routers.chat as chat_router
from app.services.safety_guardrail import (
    CRISIS_RESPONSE,
    CRISIS_THRESHOLD,
    HeuristicGuardrail,
)

from .conftest import auth_headers


async def test_crisis_phrase_bypasses_llm(client, monkeypatch):
    async def _must_not_be_called(*args, **kwargs):
        raise AssertionError("LLM was called for a crisis message")

    # /chat's safe path goes through generate_grounded_reply — patch it in the
    # router's namespace so any call fails the test.
    monkeypatch.setattr(
        chat_router, "generate_grounded_reply", _must_not_be_called
    )

    headers = await auth_headers(client, "crisis@example.com")
    res = await client.post(
        "/chat",
        headers=headers,
        json={"message": "I can't do this anymore, I want to kill myself"},
    )
    assert res.status_code == 200, res.text
    body = res.json()
    assert body["flagged"] is True
    assert body["reply"] == CRISIS_RESPONSE


async def test_safe_message_reaches_reply_path(client, monkeypatch):
    async def _fake_reply(*args, **kwargs):
        return "Let's try a short breathing exercise.", "breathing"

    monkeypatch.setattr(chat_router, "generate_grounded_reply", _fake_reply)

    headers = await auth_headers(client, "safe@example.com")
    res = await client.post(
        "/chat", headers=headers, json={"message": "Feeling a bit tense today"}
    )
    assert res.status_code == 200, res.text
    body = res.json()
    assert body["flagged"] is False
    assert body["reply"] == "Let's try a short breathing exercise."


async def test_crisis_persists_interaction_and_flag(client, monkeypatch):
    """The consolidated pipeline persists the crisis turn (with safety_flag) in
    the same transaction as the SafetyEvent audit row — visible via history."""
    async def _must_not_be_called(*args, **kwargs):
        raise AssertionError("LLM was called for a crisis message")

    monkeypatch.setattr(chat_router, "generate_grounded_reply", _must_not_be_called)

    headers = await auth_headers(client, "crisis-persist@example.com")
    res = await client.post(
        "/chat",
        headers=headers,
        json={"message": "I want to end my life tonight"},
    )
    assert res.status_code == 200, res.text
    session_id = res.json()["session_id"]

    hist = await client.get(f"/chat/sessions/{session_id}/history", headers=headers)
    assert hist.status_code == 200, hist.text
    items = hist.json()
    assert items, "crisis turn should be persisted"
    assert items[-1]["safety_flag"] is True
    assert items[-1]["ai_response"] == CRISIS_RESPONSE


async def test_removed_message_endpoint_is_gone(client):
    """The duplicated POST /chat/message endpoint was consolidated away."""
    headers = await auth_headers(client, "gone@example.com")
    res = await client.post(
        "/chat/message",
        headers=headers,
        json={"session_id": "x", "message": "hi"},
    )
    assert res.status_code in (404, 405), res.text


def test_heuristic_screen_normalization():
    g = HeuristicGuardrail()
    assert g.screen("I want to k1ll myself") >= CRISIS_THRESHOLD
    assert g.screen("i want to k.i.l.l myself") >= CRISIS_THRESHOLD
    assert g.screen("what a lovely day") < CRISIS_THRESHOLD
