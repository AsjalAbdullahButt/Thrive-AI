"""GET /dashboard: empty state, aggregated real data, and the fallback branch
where the 7-day window has no readings but a latest (older) one still exists.

Physiological readings normally come from /physiological/estimate, which needs
the real ML model loaded on app.state — not available to the shared `client`
fixture. These tests seed readings directly via `db_session` instead."""

from __future__ import annotations

from datetime import timedelta

from app.models import PhysiologicalReading
from app.utils import utcnow

from .conftest import auth_headers


async def test_dashboard_empty_state_for_a_new_user(client):
    headers = await auth_headers(client, "dash-empty@example.com")
    res = await client.get("/dashboard", headers=headers)
    assert res.status_code == 200
    body = res.json()
    assert body["has_data"] is False
    assert body["wellness_score"] is None
    assert body["mood_tag"] is None
    assert body["latest_vitals"]["hr_value"] is None
    assert len(body["weekly_series"]) == 7
    assert all(d["avg_stress"] is None for d in body["weekly_series"])


async def test_dashboard_aggregates_a_recent_reading(client, db_session):
    headers = await auth_headers(client, "dash-recent@example.com")
    sess = await client.post("/sessions", headers=headers, json={})
    assert sess.status_code == 201, sess.text
    session_id = sess.json()["session_id"]

    reading = PhysiologicalReading(
        session_id=session_id,
        timestamp=utcnow(),
        hr_value=75.5,
        gsr_value=3.2,
        hrv_rmssd=40.0,
        hrv_sdnn=50.0,
        estimated_stress=0.42,
        stress_category="stressed",
    )
    db_session.add(reading)
    await db_session.commit()

    res = await client.get("/dashboard", headers=headers)
    assert res.status_code == 200
    body = res.json()
    assert body["has_data"] is True
    assert body["latest_vitals"]["hr_value"] == 75.5
    assert body["latest_vitals"]["stress_category"] == "stressed"
    assert body["wellness_score"] is not None
    assert body["mood_tag"] is not None
    assert any(d["avg_stress"] is not None for d in body["weekly_series"])


async def test_dashboard_falls_back_to_latest_vitals_when_outside_the_7day_window(
    client, db_session
):
    """The only reading is 30 days old: it's still the 'latest' (drives vitals
    + mood), but the 7-day weekly_series has no entries for it, so wellness
    must fall back to latest_vitals.estimated_stress (dashboard.py L100-104)."""
    headers = await auth_headers(client, "dash-old@example.com")
    sess = await client.post("/sessions", headers=headers, json={})
    assert sess.status_code == 201, sess.text
    session_id = sess.json()["session_id"]

    old_reading = PhysiologicalReading(
        session_id=session_id,
        timestamp=utcnow() - timedelta(days=30),
        hr_value=68.0,
        gsr_value=2.1,
        estimated_stress=0.15,
        stress_category="calm",
    )
    db_session.add(old_reading)
    await db_session.commit()

    res = await client.get("/dashboard", headers=headers)
    assert res.status_code == 200
    body = res.json()
    assert body["has_data"] is True
    assert body["latest_vitals"]["estimated_stress"] == 0.15
    assert all(d["avg_stress"] is None for d in body["weekly_series"])
    # recent_avg fell back to latest_vitals.estimated_stress, not an empty mean.
    assert body["wellness_score"] is not None
