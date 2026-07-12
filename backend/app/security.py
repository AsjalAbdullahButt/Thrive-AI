"""Auth primitives: bcrypt password hashing, JWT issue/verify, current-user dep.

Password hashing uses the `bcrypt` library directly. (passlib 1.7.4 is broken
against bcrypt 5.x on Python 3.14 — the `__about__` probe and 72-byte handling
fail — so we call bcrypt ourselves.) bcrypt only considers the first 72 bytes,
so we truncate explicitly, which is standard practice.
"""

from __future__ import annotations

import time
import uuid
from datetime import timedelta

import bcrypt
import jwt
from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jwt import InvalidTokenError
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from .config import get_settings
from .database import get_db
from .models import User
from .redis_client import CacheClient
from .utils import utcnow

settings = get_settings()
_bearer = HTTPBearer(auto_error=True)

_MAX_BCRYPT_BYTES = 72


def revoked_key(jti: str) -> str:
    return f"revoked_jti:{jti}"


def _pw_bytes(password: str) -> bytes:
    return password.encode("utf-8")[:_MAX_BCRYPT_BYTES]


def hash_password(password: str) -> str:
    return bcrypt.hashpw(_pw_bytes(password), bcrypt.gensalt()).decode("utf-8")


def verify_password(password: str, password_hash: str) -> bool:
    try:
        return bcrypt.checkpw(_pw_bytes(password), password_hash.encode("utf-8"))
    except ValueError:
        return False


def create_access_token(subject: str) -> str:
    now = utcnow()
    expire = now + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    # jti enables server-side revocation (logout denylist); iat is the issue time.
    payload = {"sub": subject, "exp": expire, "iat": now, "jti": uuid.uuid4().hex}
    return str(jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALG))


_REFRESH_TYPE = "refresh"
REFRESH_TOKEN_EXPIRE_DAYS = 30
# Family-revocation counter lives one refresh lifetime (+ slack) in the cache.
_REFRESH_GEN_TTL_SECONDS = (REFRESH_TOKEN_EXPIRE_DAYS + 1) * 24 * 60 * 60


def create_refresh_token(subject: str, generation: int = 0) -> str:
    """Long-lived token exchangeable (only) at /auth/refresh for a new pair.
    Distinguished from access tokens by the `type` claim; carries its own jti so
    it can be revoked/rotated through the existing denylist. The `gen` claim ties
    it to the user's current refresh *family* — bumping the family (on detected
    reuse) invalidates every outstanding refresh token at once."""
    now = utcnow()
    payload = {
        "sub": subject,
        "exp": now + timedelta(days=REFRESH_TOKEN_EXPIRE_DAYS),
        "iat": now,
        "type": _REFRESH_TYPE,
        "gen": int(generation),
        "jti": uuid.uuid4().hex,
    }
    return str(jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALG))


def refresh_gen_key(user_id: str) -> str:
    return f"refresh_gen:{user_id}"


async def refresh_generation(cache: CacheClient, user_id: str) -> int:
    """The user's current refresh-family generation (0 until first revoked)."""
    val = await cache.get_json(refresh_gen_key(user_id))
    try:
        return int(val or 0)
    except (TypeError, ValueError):
        return 0


async def issue_refresh_token(cache: CacheClient, user_id: str) -> str:
    """Mint a refresh token stamped with the user's current family generation."""
    gen = await refresh_generation(cache, user_id)
    return create_refresh_token(user_id, generation=gen)


async def revoke_refresh_family(cache: CacheClient, user_id: str) -> int:
    """Invalidate ALL of a user's outstanding refresh tokens by advancing their
    family generation. Called on detected refresh-token reuse (theft signal).
    Returns the new generation."""
    new_gen = await refresh_generation(cache, user_id) + 1
    await cache.set_json(refresh_gen_key(user_id), new_gen, _REFRESH_GEN_TTL_SECONDS)
    return new_gen


def decode_refresh_claims(token: str) -> dict:
    """Return the validated claims of a refresh token, else raise 401."""
    bad = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Invalid or expired refresh token. Please sign in again.",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload: dict = jwt.decode(
            token, settings.JWT_SECRET, algorithms=[settings.JWT_ALG]
        )
    except InvalidTokenError:
        raise bad from None
    if payload.get("type") != _REFRESH_TYPE or not payload.get("sub"):
        raise bad
    return payload


def _decode_claims(token: str) -> dict:
    """Return the validated claims of a token, else raise 401."""
    credentials_exc = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload: dict = jwt.decode(
            token, settings.JWT_SECRET, algorithms=[settings.JWT_ALG]
        )
    except InvalidTokenError:
        raise credentials_exc from None
    if not payload.get("sub"):
        raise credentials_exc
    # Refresh and single-purpose (reset) tokens are NOT session credentials.
    if payload.get("type") == _REFRESH_TYPE or payload.get("purpose"):
        raise credentials_exc
    return payload


def decode_token(token: str) -> str:
    """Return the subject (user_id) from a valid token, else raise 401."""
    return str(_decode_claims(token)["sub"])


def get_bearer_token(
    creds: HTTPAuthorizationCredentials = Depends(_bearer),
) -> str:
    """Dependency that yields the raw bearer token (used by /auth/logout)."""
    return str(creds.credentials)


_RESET_PURPOSE = "pwreset"


def create_reset_token(subject: str, minutes: int = 15) -> str:
    """A short-lived, single-purpose token proving an OTP was verified (Phase 11).
    Distinct from access tokens via the `purpose` claim, so it can't be used as
    a session credential."""
    now = utcnow()
    payload = {
        "sub": subject,
        "exp": now + timedelta(minutes=minutes),
        "iat": now,
        "purpose": _RESET_PURPOSE,
        "jti": uuid.uuid4().hex,
    }
    return str(jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALG))


def decode_reset_token(token: str) -> str:
    """Return the subject (email) of a valid reset token, else raise 400."""
    bad = HTTPException(
        status_code=status.HTTP_400_BAD_REQUEST,
        detail="This reset link is invalid or has expired. Please request a new code.",
    )
    try:
        payload: dict = jwt.decode(
            token, settings.JWT_SECRET, algorithms=[settings.JWT_ALG]
        )
    except InvalidTokenError:
        raise bad from None
    if payload.get("purpose") != _RESET_PURPOSE or not payload.get("sub"):
        raise bad
    return str(payload["sub"])


async def revoke_token(token: str, cache: CacheClient) -> None:
    """Add the token's jti to the denylist with TTL = remaining lifetime.

    NOTE: when the cache is the in-process fallback (Redis unreachable), the
    denylist only survives the current process — a restart clears it. With Redis
    it is durable across processes/workers. This is an accepted FYP limitation.
    """
    try:
        claims = jwt.decode(token, settings.JWT_SECRET, algorithms=[settings.JWT_ALG])
    except InvalidTokenError:
        return  # already invalid — nothing to revoke
    jti = claims.get("jti")
    if not jti:
        return
    exp = claims.get("exp")
    ttl = int(exp - time.time()) if exp else settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60
    await cache.set_json(revoked_key(jti), 1, max(ttl, 1))


async def get_current_user(
    request: Request,
    creds: HTTPAuthorizationCredentials = Depends(_bearer),
    db: AsyncSession = Depends(get_db),
) -> User:
    claims = _decode_claims(creds.credentials)

    # Reject revoked (logged-out) tokens.
    jti = claims.get("jti")
    cache = getattr(request.app.state, "cache", None)
    if jti and cache is not None and await cache.get_json(revoked_key(jti)) is not None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Session has been signed out. Please sign in again.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    user_id = claims["sub"]
    user = (
        await db.execute(select(User).where(User.user_id == user_id))
    ).scalar_one_or_none()
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User not found",
            headers={"WWW-Authenticate": "Bearer"},
        )
    # Expose the authenticated user id for structured request logging (never the
    # token itself). Read by the request_context middleware after the route runs.
    request.state.user_id = user_id
    return user
