"""/health and /ready response shapes."""
from __future__ import annotations


async def test_health_shape(client):
    res = await client.get("/health")
    assert res.status_code == 200
    body = res.json()
    assert set(body) == {"status", "database", "cache", "model"}
    assert body["database"] == "ok"  # SELECT 1 against the test engine
    assert body["cache"] == {"ok": True, "backend": "in-process"}
    # No ML service is loaded in tests, so the app reports degraded honestly.
    assert body["model"]["ok"] is False
    assert body["status"] == "degraded"

    # Phase 4 security headers ride on every response.
    assert res.headers["x-content-type-options"] == "nosniff"
    assert res.headers["x-frame-options"] == "DENY"
    assert res.headers["referrer-policy"] == "no-referrer"


async def test_ready_503_until_model_loaded(client):
    res = await client.get("/ready")
    assert res.status_code == 503
    assert res.json() == {"status": "loading", "model": False}


async def test_auth_responses_are_not_cached(client):
    res = await client.post(
        "/auth/login", json={"email": "nobody@example.com", "password": "Nope123"}
    )
    assert res.headers.get("cache-control") == "no-store"


async def test_oversized_body_rejected_413(client):
    res = await client.post(
        "/auth/login",
        content=b"x" * 10,
        headers={
            "Content-Type": "application/json",
            "Content-Length": "2000000",
        },
    )
    assert res.status_code == 413
