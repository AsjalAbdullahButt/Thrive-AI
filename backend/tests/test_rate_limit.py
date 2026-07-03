"""LOGIN_LIMIT enforcement and the exact 429 body shape."""
from __future__ import annotations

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
