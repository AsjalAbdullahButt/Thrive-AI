"""Rate limiting & abuse protection (master spec Phase 1; flaws #5, #10, #11).

A single slowapi ``Limiter`` throttles abuse-prone endpoints. The ``key_func``
keys limits by the authenticated user (JWT subject) when an ``Authorization``
header is present, else by client IP — so one signed-in user is never throttled
by a shared NAT, and anonymous floods are still capped per-IP.

Storage is Redis-backed via ``storage_uri`` when ``REDIS_URL`` is reachable at
import (so limits hold across workers/restarts), else slowapi's default
in-memory backend (per-process). In DEV the in-memory fallback preserves
graceful degradation (Policy 6); in PROD a reachable Redis is REQUIRED and
enforced at startup (``main.require_durable_state``) — the app refuses to boot
if the limiter is not Redis-backed.
"""

from __future__ import annotations

import logging

import jwt
from jwt import InvalidTokenError
from slowapi import Limiter
from slowapi.util import get_remote_address
from starlette.requests import Request
from starlette.responses import JSONResponse

from .config import get_settings

logger = logging.getLogger("thrive-ai.ratelimit")

# Per-route limits. Tuned generously so a normal user never hits them; they only
# bite scripted abuse (credential stuffing, registration spam, LLM cost floods).
LOGIN_LIMIT = "5/minute"
REGISTER_LIMIT = "3/minute"
GOOGLE_LIMIT = "10/minute"
CHAT_LIMIT = "20/minute"
ESTIMATE_LIMIT = "60/minute"
# Password-reset flow (Phase 11): throttle request + brute-force of the OTP.
FORGOT_LIMIT = "3/minute"
VERIFY_OTP_LIMIT = "10/minute"
RESET_LIMIT = "5/minute"
# Refresh-token rotation (Phase 4).
REFRESH_LIMIT = "10/minute"
# Admin key-guarded routes: caps how fast a key-guessing script can hit the
# endpoint even before slowapi's per-IP window resets (the route itself stays
# 404-invisible on a wrong/missing key regardless of this limit).
ADMIN_LIMIT = "20/minute"


def _safe_subject(token: str) -> str | None:
    """Best-effort decode of the JWT subject. Never raises — a malformed or
    expired token simply falls through to IP-based keying."""
    settings = get_settings()
    try:
        payload = jwt.decode(token, settings.JWT_SECRET, algorithms=[settings.JWT_ALG])
    except InvalidTokenError:
        return None
    sub = payload.get("sub")
    return str(sub) if sub else None


def rate_limit_key(request: Request) -> str:
    """Prefer the JWT subject for authenticated routes; else the client IP."""
    auth = request.headers.get("authorization")
    if auth and auth.lower().startswith("bearer "):
        sub = _safe_subject(auth.split(" ", 1)[1].strip())
        if sub:
            return f"user:{sub}"
    return get_remote_address(request)


def _limiter_storage_uri() -> str | None:
    """Use Redis-backed limit storage when REDIS_URL is reachable at import,
    so limits hold across workers. Otherwise stay in-memory (per-process) and
    warn — graceful degradation, limit values unchanged (Phase 4)."""
    url = (get_settings().REDIS_URL or "").strip()
    if url:
        try:
            import redis

            client = redis.Redis.from_url(url, socket_connect_timeout=1, socket_timeout=1)
            client.ping()
            client.close()
            logger.info("Rate limiting backed by Redis at %s", url)
            return url
        except Exception as e:  # noqa: BLE001 — any failure => in-memory
            logger.warning(
                "Redis unreachable for rate limiting (%s) — limits are "
                "per-process (in-memory).",
                str(e)[:120],
            )
    else:
        logger.warning("REDIS_URL not set — rate limits are per-process (in-memory).")
    return None


_storage_uri = _limiter_storage_uri()
limiter = (
    Limiter(key_func=rate_limit_key, storage_uri=_storage_uri)
    if _storage_uri
    else Limiter(key_func=rate_limit_key)
)


def is_redis_backed() -> bool:
    """True when rate-limit counters are stored in Redis (durable across workers
    and restarts). False = per-process in-memory. Prod startup asserts this."""
    return _storage_uri is not None


def rate_limit_exceeded_handler(request: Request, exc: Exception) -> JSONResponse:
    """Return HTTP 429 with the exact message the Flutter ApiClient renders.

    `exc` is typed as the base `Exception` (not `RateLimitExceeded`) to match
    Starlette's `add_exception_handler` signature exactly — this handler is
    only ever registered for `RateLimitExceeded` and never reads `exc`."""
    logger.info("Rate limit hit on %s by %s", request.url.path, rate_limit_key(request))
    return JSONResponse(
        status_code=429,
        content={"detail": "Too many requests. Please slow down and try again."},
    )
