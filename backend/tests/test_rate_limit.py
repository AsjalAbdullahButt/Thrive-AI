"""LOGIN_LIMIT enforcement and the exact 429 body shape."""

from __future__ import annotations

from app.config import get_settings
from app.rate_limit import limiter

from .conftest import register


async def test_login_limit_429(client):
    await register(client, "rl@example.com")

    limiter.reset()
    limiter.enabled = True
    try:
        # LOGIN_LIMIT is 5/minute (rate_limit.py) — the 6th attempt must 429.
        last = None
        for _ in range(6):
            last = await client.post(
                "/auth/login",
                json={"email": "rl@example.com", "password": "WrongPw1"},
            )
        assert last.status_code == 429
        # Exact JSON shape returned by rate_limit_exceeded_handler.
        assert last.json() == {
            "detail": "Too many requests. Please slow down and try again."
        }
    finally:
        limiter.enabled = False
        limiter.reset()


async def test_admin_route_rate_limits_wrong_key_spam(client, monkeypatch):
    """A key-guessing script gets 429'd (ADMIN_LIMIT = 20/minute) even though
    every wrong-key request is a 404 — the limit is enforced inside the
    require_admin dependency itself, not on the route function, because a 404
    raised by a dependency short-circuits before a route-level decorator would
    ever see the request."""
    monkeypatch.setenv("ADMIN_API_KEY", "secret-key")
    get_settings.cache_clear()

    limiter.reset()
    limiter.enabled = True
    try:
        statuses = []
        for _ in range(21):
            res = await client.get(
                "/admin/safety-events", headers={"X-Admin-Api-Key": "wrong-key"}
            )
            statuses.append(res.status_code)
        assert statuses[:20] == [404] * 20
        assert statuses[20] == 429
    finally:
        limiter.enabled = False
        limiter.reset()
        get_settings.cache_clear()
