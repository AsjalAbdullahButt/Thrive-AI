"""Rate limiting & abuse protection (master spec Phase 1; flaws #5, #10, #11).

A single slowapi ``Limiter`` throttles abuse-prone endpoints. The ``key_func``
keys limits by the authenticated user (JWT subject) when an ``Authorization``
header is present, else by client IP — so one signed-in user is never throttled
by a shared NAT, and anonymous floods are still capped per-IP.

Storage is slowapi's default in-memory backend (per-process). That is adequate
for the FYP's single-worker deployment; a multi-worker prod rollout would point
slowapi at Redis via ``storage_uri``. Limiter availability is intentionally
decoupled from Redis health, preserving graceful degradation (Policy 6).
"""
from __future__ import annotations

import logging

from jose import JWTError, jwt
from slowapi import Limiter
from slowapi.errors import RateLimitExceeded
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


def _safe_subject(token: str) -> str | None:
    """Best-effort decode of the JWT subject. Never raises — a malformed or
    expired token simply falls through to IP-based keying."""
    settings = get_settings()
    try:
        payload = jwt.decode(
            token, settings.JWT_SECRET, algorithms=[settings.JWT_ALG]
        )
    except JWTError:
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


limiter = Limiter(key_func=rate_limit_key)


def rate_limit_exceeded_handler(
    request: Request, exc: RateLimitExceeded
) -> JSONResponse:
    """Return HTTP 429 with the exact message the Flutter ApiClient renders."""
    logger.info(
        "Rate limit hit on %s by %s", request.url.path, rate_limit_key(request)
    )
    return JSONResponse(
        status_code=429,
        content={"detail": "Too many requests. Please slow down and try again."},
    )
