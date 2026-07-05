"""End-to-end integration flows (Phase 7).

Covers paths the unit tests don't: the admin crisis-audit route being invisible
when unconfigured, and the full pipeline physiological ingest -> cached stress
context -> chat grounding using the REAL model artifact.
"""
from __future__ import annotations

import warnings

import pytest

from app.config import get_settings
from app.main import app
from app.services.ml_service import MLService

from .conftest import auth_headers

FEATURES = {
    "mean_hr": 82.0,
    "rmssd": 22.0,
    "sdnn": 30.0,
    "pnn50": 6.0,
    "hf_power": 180.0,
    "mean_scl": 3.4,
    "scr_peak_count": 2,
    "mean_scr_amplitude": 0.18,
}


async def test_admin_safety_events_invisible_when_unset(client):
    """ADMIN_API_KEY is empty by default -> the route is a 404, key or not."""
    r1 = await client.get("/admin/safety-events")
    r2 = await client.get(
        "/admin/safety-events", headers={"X-Admin-Api-Key": "anything"}
    )
    assert r1.status_code == 404
    assert r2.status_code == 404


@pytest.fixture()
def ml_loaded():
    """Attach the real MLService to app.state for the estimate route, then detach."""
    path = get_settings().model_path_resolved
    if not path.exists():
        pytest.skip(f"model artifact not present at {path}")
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        app.state.ml_service = MLService(path)
    try:
        yield
    finally:
        if hasattr(app.state, "ml_service"):
            del app.state.ml_service


async def test_physio_ingest_grounds_chat(client, ml_loaded):
    """estimate -> stress context cached -> chat reply is grounded (stress_state
    resolved from the reading, not 'unknown')."""
    headers = await auth_headers(client, "integration@example.com")

    # Create a session to attach the reading to.
    sess = await client.post("/sessions", headers=headers, json={})
    assert sess.status_code == 201, sess.text
    session_id = sess.json()["session_id"]

    est = await client.post(
        "/physiological/estimate",
        headers=headers,
        json={
            "session_id": session_id,
            "hr_value": FEATURES["mean_hr"],
            "gsr_value": FEATURES["mean_scl"],
            "features": FEATURES,
        },
    )
    assert est.status_code == 200, est.text
    est_body = est.json()
    assert 0.0 <= est_body["estimated_stress"] <= 1.0
    assert est_body["calibrated"] is False  # calibration flag off by default

    # Chat on the same session — no ANTHROPIC_API_KEY in tests, so the grounded
    # templated fallback is used, but the stress_state must be resolved from the
    # reading we just ingested (proving the ingest grounded the chat).
    chat = await client.post(
        "/chat",
        headers=headers,
        json={"message": "How am I doing?", "session_id": session_id},
    )
    assert chat.status_code == 200, chat.text
    body = chat.json()
    assert body["flagged"] is False
    assert body["stress_state"] in {"calm", "stressed", "amused"}
    assert body["session_id"] == session_id
