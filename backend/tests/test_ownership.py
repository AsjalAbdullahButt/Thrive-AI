"""Ownership isolation: user A's sessions/readings are invisible to user B (404)."""
from __future__ import annotations

from .conftest import auth_headers


async def test_user_cannot_read_others_session_or_readings(client):
    headers_a = await auth_headers(client, "owner@example.com")
    headers_b = await auth_headers(client, "intruder@example.com")

    res = await client.post("/sessions", headers=headers_a, json={})
    assert res.status_code == 201, res.text
    session_id = res.json()["session_id"]

    # Owner sees it.
    res = await client.get(f"/sessions/{session_id}", headers=headers_a)
    assert res.status_code == 200

    # Intruder gets 404 (get_owned_session leaks no existence info).
    res = await client.get(f"/sessions/{session_id}", headers=headers_b)
    assert res.status_code == 404

    res = await client.get(
        f"/physiological/sessions/{session_id}/readings", headers=headers_b
    )
    assert res.status_code == 404

    # And cannot end someone else's session either.
    res = await client.patch(
        f"/sessions/{session_id}/end", headers=headers_b, json={}
    )
    assert res.status_code == 404
