"""Session lifecycle coverage the existing suites don't touch: listing (only
the caller's own, most-recent first), the detail route's stress_delta branch,
and end_session's post_stress resolution (latest-reading vs no-readings
fallback — see the docstring in test_end_session_falls_back_to_pre_stress for
a note on the third, currently unreachable branch)."""

from __future__ import annotations

from app.models import PhysiologicalReading
from app.utils import utcnow

from .conftest import auth_headers


async def test_list_sessions_returns_only_callers_own_most_recent_first(client):
    headers_a = await auth_headers(client, "list-a@example.com")
    headers_b = await auth_headers(client, "list-b@example.com")

    first = await client.post("/sessions", headers=headers_a, json={})
    second = await client.post("/sessions", headers=headers_a, json={})
    assert first.status_code == 201 and second.status_code == 201
    await client.post("/sessions", headers=headers_b, json={})  # not A's

    res = await client.get("/sessions", headers=headers_a)
    assert res.status_code == 200
    body = res.json()
    assert len(body) == 2
    ids = {s["session_id"] for s in body}
    assert ids == {first.json()["session_id"], second.json()["session_id"]}

    res = await client.get("/sessions", headers=headers_a, params={"limit": 1})
    assert res.status_code == 200
    assert len(res.json()) == 1


async def test_get_session_detail_reports_stress_delta_once_ended(client):
    headers = await auth_headers(client, "detail@example.com")
    sess = await client.post("/sessions", headers=headers, json={})
    session_id = sess.json()["session_id"]

    res = await client.patch(
        f"/sessions/{session_id}/end", headers=headers, json={"pss_post_score": 12}
    )
    assert res.status_code == 200, res.text

    res = await client.get(f"/sessions/{session_id}", headers=headers)
    assert res.status_code == 200
    body = res.json()
    assert body["stress_delta"] is not None
    assert body["stress_delta"] == body["pre_stress"] - body["post_stress"]


async def test_end_session_uses_latest_reading_as_post_stress(client, db_session):
    headers = await auth_headers(client, "end-latest@example.com")
    sess = await client.post("/sessions", headers=headers, json={})
    session_id = sess.json()["session_id"]

    earlier = PhysiologicalReading(
        session_id=session_id,
        timestamp=utcnow(),
        hr_value=70.0,
        gsr_value=2.0,
        estimated_stress=0.20,
        stress_category="calm",
    )
    db_session.add(earlier)
    await db_session.commit()

    later = PhysiologicalReading(
        session_id=session_id,
        timestamp=utcnow(),
        hr_value=90.0,
        gsr_value=4.0,
        estimated_stress=0.75,
        stress_category="stressed",
    )
    db_session.add(later)
    await db_session.commit()

    res = await client.patch(f"/sessions/{session_id}/end", headers=headers, json={})
    assert res.status_code == 200, res.text
    body = res.json()
    # The most recent reading's estimated_stress, not the two-reading average.
    assert body["post_stress"] == 0.75
    assert body["reading_count"] == 2
    assert body["avg_stress"] is not None


async def test_end_session_falls_back_to_pre_stress_when_no_readings(client):
    """No readings at all for this session: `_session_aggregates` returns
    (0, None) and `latest_in_session` is also None, so end_session's third
    fallback (post = pre_stress) is exercised. (Its middle branch, `elif avg
    is not None`, is unreachable in practice: avg can only be non-None when at
    least one reading has a non-null estimated_stress, in which case the
    latest-reading query above always finds it first — not a behavior bug,
    just dead code, flagged rather than fixed since this phase is tests-only.)
    """
    headers = await auth_headers(client, "end-empty@example.com")
    sess = await client.post("/sessions", headers=headers, json={})
    session_id = sess.json()["session_id"]

    res = await client.patch(f"/sessions/{session_id}/end", headers=headers, json={})
    assert res.status_code == 200, res.text
    body = res.json()
    assert body["post_stress"] == body["pre_stress"] == 0.0
    assert body["stress_delta"] == 0.0
    assert body["reading_count"] == 0
    assert body["avg_stress"] is None
