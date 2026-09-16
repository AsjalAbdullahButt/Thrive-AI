"""Authentication: register, login (JWT), Google Sign-In, and current-user."""

from __future__ import annotations

import logging
import secrets

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from ..config import get_settings
from ..database import get_db
from ..deps import get_cache
from ..models import User
from ..rate_limit import (
    FORGOT_LIMIT,
    GOOGLE_LIMIT,
    LOGIN_LIMIT,
    REFRESH_LIMIT,
    REGISTER_LIMIT,
    RESET_LIMIT,
    VERIFY_OTP_LIMIT,
    limiter,
)
from ..redis_client import CacheClient
from ..schemas.auth import (
    ForgotPasswordRequest,
    ForgotPasswordResponse,
    GoogleAuthRequest,
    GoogleAuthResponse,
    GoogleUser,
    LogoutRequest,
    RefreshRequest,
    RefreshResponse,
    ResetPasswordRequest,
    Token,
    UserCreate,
    UserLogin,
    UserOut,
    VerifyOtpRequest,
    VerifyOtpResponse,
)
from ..security import (
    create_access_token,
    create_reset_token,
    decode_refresh_claims,
    decode_reset_token,
    get_bearer_token,
    get_current_user,
    hash_password,
    issue_refresh_token,
    refresh_generation,
    revoke_refresh_family,
    revoke_token,
    revoked_key,
    verify_password,
)
from ..services.email_service import get_email_service
from ..utils import utcnow

# OTP cache key + TTL for the password-reset flow.
_OTP_TTL_SECONDS = 10 * 60
# Per-email attempt cap: after this many wrong codes the OTP is invalidated
# immediately, even if time remains on its TTL (brute-force lockout).
_OTP_MAX_ATTEMPTS = 5


def _otp_key(email: str) -> str:
    return f"pwreset_otp:{email}"


def _otp_attempts_key(email: str) -> str:
    return f"pwreset_attempts:{email}"


logger = logging.getLogger("thrive-ai.auth")

router = APIRouter(prefix="/auth", tags=["auth"])

# Valid `iss` claims for a Google-issued ID token.
_GOOGLE_ISSUERS = {"accounts.google.com", "https://accounts.google.com"}


@router.post("/register", response_model=UserOut, status_code=status.HTTP_201_CREATED)
@limiter.limit(REGISTER_LIMIT)
async def register(
    request: Request, body: UserCreate, db: AsyncSession = Depends(get_db)
) -> User:
    existing = (
        await db.execute(select(User).where(User.email == body.email))
    ).scalar_one_or_none()
    if existing is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT, detail="Email already registered"
        )
    user = User(
        name=body.name,
        email=body.email,
        password_hash=hash_password(body.password),
        date_of_birth=body.date_of_birth,
        gender=body.gender,
    )
    db.add(user)
    await db.commit()
    await db.refresh(user)
    return user


@router.post("/login", response_model=Token)
@limiter.limit(LOGIN_LIMIT)
async def login(
    request: Request,
    body: UserLogin,
    db: AsyncSession = Depends(get_db),
    cache: CacheClient = Depends(get_cache),
) -> Token:
    # Brute-force control: LOGIN_LIMIT (5/min per IP) is enforced by the
    # @limiter.limit decorator above (Phase 1) — no per-account lockout needed.
    user = (
        await db.execute(select(User).where(User.email == body.email))
    ).scalar_one_or_none()
    if user is None or not verify_password(body.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password",
        )
    user.last_login = utcnow()
    await db.commit()
    await db.refresh(user)
    return Token(
        access_token=create_access_token(user.user_id),
        refresh_token=await issue_refresh_token(cache, user.user_id),
        user=UserOut.model_validate(user),
    )


@router.post("/google", response_model=GoogleAuthResponse)
@limiter.limit(GOOGLE_LIMIT)
async def google_auth(
    request: Request,
    body: GoogleAuthRequest,
    db: AsyncSession = Depends(get_db),
    cache: CacheClient = Depends(get_cache),
) -> GoogleAuthResponse:
    """Verify a Google ID token, upsert the user, and issue the app JWT.

    No Firebase: the token is verified directly with Google's public keys via
    the `google-auth` library, checking signature, expiry, audience (our Web
    client id) and issuer. We then reuse the project's own JWT (do not invent a
    parallel auth system).
    """
    settings = get_settings()
    client_id = (settings.GOOGLE_WEB_CLIENT_ID or "").strip()
    if not client_id:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Google sign-in is not configured on the server.",
        )

    # Import here so the dependency is only required when the route is used.
    from google.auth.transport import requests as google_requests
    from google.oauth2 import id_token as google_id_token

    try:
        claims = google_id_token.verify_oauth2_token(
            body.id_token,
            google_requests.Request(),
            client_id,
            clock_skew_in_seconds=10,
        )
    except ValueError as e:  # bad signature / wrong audience / expired
        logger.warning("Google token verification failed: %s", str(e)[:160])
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Could not verify your Google sign-in. Please try again.",
        ) from e
    except Exception as e:  # noqa: BLE001 — cert fetch / transport failure
        logger.warning("Google verification transport error: %s", str(e)[:160])
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Couldn’t reach Google to verify sign-in. Please try again.",
        ) from e

    if claims.get("iss") not in _GOOGLE_ISSUERS:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid token issuer."
        )
    email = (claims.get("email") or "").strip().lower()
    if not email:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="That Google account has no email address.",
        )

    name = (claims.get("name") or email.split("@")[0]).strip()
    picture = claims.get("picture")

    # Upsert by verified email (the Google `sub` is also stable; email is what
    # the rest of the app keys on).
    user = (
        await db.execute(select(User).where(User.email == email))
    ).scalar_one_or_none()
    if user is None:
        # Google accounts have no local password; store an unusable random hash
        # so password login can never succeed for them.
        user = User(
            name=name,
            email=email,
            password_hash=hash_password(secrets.token_urlsafe(32)),
        )
        db.add(user)
    user.last_login = utcnow()
    await db.commit()
    await db.refresh(user)

    return GoogleAuthResponse(
        access_token=create_access_token(user.user_id),
        refresh_token=await issue_refresh_token(cache, user.user_id),
        user=GoogleUser(
            id=user.user_id, email=user.email, name=user.name, picture=picture
        ),
    )


@router.get("/me", response_model=UserOut)
async def me(current: User = Depends(get_current_user)) -> User:
    return current


@router.post("/logout")
async def logout(
    body: LogoutRequest | None = None,
    current: User = Depends(get_current_user),
    token: str = Depends(get_bearer_token),
    cache: CacheClient = Depends(get_cache),
) -> dict:
    """Revoke the caller's token by adding its jti to the denylist (TTL =
    remaining token lifetime). Subsequent requests with it return 401.
    When the optional body carries the refresh token, revoke that too."""
    await revoke_token(token, cache)
    if body is not None and body.refresh_token:
        await revoke_token(body.refresh_token, cache)
    return {"detail": "Signed out."}


@router.post("/refresh", response_model=RefreshResponse)
@limiter.limit(REFRESH_LIMIT)
async def refresh(
    request: Request,
    body: RefreshRequest,
    db: AsyncSession = Depends(get_db),
    cache: CacheClient = Depends(get_cache),
) -> RefreshResponse:
    """Rotate a valid refresh token with reuse detection (Phase 10).

    Verify type; then: (1) if the presented jti was ALREADY revoked, that's a
    reuse of a rotated token — a theft signal — so revoke the whole family and
    reject; (2) if the token's family generation is stale (an earlier family),
    reject; (3) otherwise revoke this jti (single-use) and issue a fresh pair
    stamped with the current generation.
    """
    claims = decode_refresh_claims(body.refresh_token)
    user_id = claims["sub"]

    signed_out = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="This session has been signed out. Please sign in again.",
        headers={"WWW-Authenticate": "Bearer"},
    )

    jti = claims.get("jti")
    # (1) Reuse detection: an already-revoked refresh jti being presented again
    # means it was captured after rotation -> burn the entire family.
    if jti and await cache.get_json(revoked_key(jti)) is not None:
        await revoke_refresh_family(cache, user_id)
        logger.warning(
            "Refresh-token reuse detected for user %s — family revoked.", user_id
        )
        raise signed_out

    # (2) Stale family: this token predates a family revocation.
    if int(claims.get("gen", 0)) != await refresh_generation(cache, user_id):
        raise signed_out

    user = (
        await db.execute(select(User).where(User.user_id == user_id))
    ).scalar_one_or_none()
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User not found",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # (3) Rotation: the old refresh token is single-use.
    await revoke_token(body.refresh_token, cache)
    return RefreshResponse(
        access_token=create_access_token(user.user_id),
        refresh_token=await issue_refresh_token(cache, user.user_id),
    )


# ── Password reset (Phase 11) ───────────────────────────────────────────────
@router.post("/forgot-password", response_model=ForgotPasswordResponse)
@limiter.limit(FORGOT_LIMIT)
async def forgot_password(
    request: Request,
    body: ForgotPasswordRequest,
    db: AsyncSession = Depends(get_db),
    cache: CacheClient = Depends(get_cache),
) -> ForgotPasswordResponse:
    """Issue a 6-digit OTP for a known email. The response is always generic
    (no user enumeration). Delivery goes through EmailService (console-logs in
    dev, emails via the configured provider in prod); a send failure is logged
    and swallowed — the OTP is still valid and the response stays generic."""
    email = body.email.strip().lower()
    user = (
        await db.execute(select(User).where(User.email == email))
    ).scalar_one_or_none()
    if user is not None:
        code = f"{secrets.randbelow(1000000):06d}"
        await cache.set_json(_otp_key(email), code, _OTP_TTL_SECONDS)
        await cache.set_json(_otp_attempts_key(email), 0, _OTP_TTL_SECONDS)
        try:
            await get_email_service().send_otp_email(email, code)
        except Exception as e:  # noqa: BLE001 — never break forgot-password
            logger.warning(
                "Password-reset email send failed for %s (%s: %s) — OTP remains valid.",
                email,
                type(e).__name__,
                str(e)[:120],
            )
    return ForgotPasswordResponse()


@router.post("/verify-otp", response_model=VerifyOtpResponse)
@limiter.limit(VERIFY_OTP_LIMIT)
async def verify_otp(
    request: Request,
    body: VerifyOtpRequest,
    cache: CacheClient = Depends(get_cache),
) -> VerifyOtpResponse:
    """Validate the OTP and return a short-lived signed reset token. The OTP is
    single-use (deleted on success). A per-email attempt counter locks out
    further guesses after _OTP_MAX_ATTEMPTS wrong codes, even if time remains
    on the OTP's TTL — the response is identical for locked-out, wrong-code,
    and expired cases so no case is distinguishable to the caller."""
    email = body.email.strip().lower()
    bad = HTTPException(
        status_code=status.HTTP_400_BAD_REQUEST,
        detail="That code is incorrect or has expired.",
    )

    attempts = int(await cache.get_json(_otp_attempts_key(email)) or 0)
    if attempts >= _OTP_MAX_ATTEMPTS:
        await cache.delete(_otp_key(email))
        raise bad

    stored = await cache.get_json(_otp_key(email))
    if stored is None or str(stored) != body.code.strip():
        await cache.set_json(_otp_attempts_key(email), attempts + 1, _OTP_TTL_SECONDS)
        raise bad

    await cache.delete(_otp_key(email))  # single-use
    await cache.delete(_otp_attempts_key(email))
    return VerifyOtpResponse(reset_token=create_reset_token(email))


@router.post("/reset-password")
@limiter.limit(RESET_LIMIT)
async def reset_password(
    request: Request,
    body: ResetPasswordRequest,
    db: AsyncSession = Depends(get_db),
) -> dict:
    """Set a new password using a valid reset token (from /verify-otp)."""
    email = decode_reset_token(body.reset_token)
    user = (
        await db.execute(select(User).where(User.email == email))
    ).scalar_one_or_none()
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="This reset link is invalid or has expired.",
        )
    user.password_hash = hash_password(body.new_password)
    await db.commit()
    return {"detail": "Your password has been reset. Please sign in."}
