"""Auth flow: register, login, JWT round-trip, refresh rotation, boot safety."""

from __future__ import annotations

import pydantic
import pytest
from sqlalchemy import delete

from app.config import Settings
from app.main import app
from app.models import User
from app.routers.auth import _otp_key

from .conftest import login, register


async def test_register_ok(client):
    res = await register(client, "a@example.com")
    assert res.status_code == 201
    body = res.json()
    assert body["email"] == "a@example.com"
    assert "password" not in body and "password_hash" not in body


async def test_duplicate_register_409(client):
    assert (await register(client, "dup@example.com")).status_code == 201
    res = await register(client, "dup@example.com")
    assert res.status_code == 409


async def test_login_ok_and_bad(client):
    await register(client, "b@example.com")
    body = await login(client, "b@example.com")
    assert body["access_token"] and body["refresh_token"]
    assert body["user"]["email"] == "b@example.com"

    res = await client.post(
        "/auth/login", json={"email": "b@example.com", "password": "WrongPw1"}
    )
    assert res.status_code == 401


async def test_jwt_round_trip(client):
    await register(client, "c@example.com")
    body = await login(client, "c@example.com")
    res = await client.get(
        "/auth/me", headers={"Authorization": f"Bearer {body['access_token']}"}
    )
    assert res.status_code == 200
    assert res.json()["email"] == "c@example.com"


async def test_refresh_rotation(client):
    await register(client, "d@example.com")
    body = await login(client, "d@example.com")
    old_refresh = body["refresh_token"]

    res = await client.post("/auth/refresh", json={"refresh_token": old_refresh})
    assert res.status_code == 200
    pair = res.json()
    assert pair["access_token"] != body["access_token"]
    assert pair["refresh_token"] != old_refresh

    # The new access token works.
    res = await client.get(
        "/auth/me", headers={"Authorization": f"Bearer {pair['access_token']}"}
    )
    assert res.status_code == 200

    # Rotation: the OLD refresh token is single-use.
    res = await client.post("/auth/refresh", json={"refresh_token": old_refresh})
    assert res.status_code == 401


async def test_refresh_reuse_detection_revokes_family(client):
    """Reusing an already-rotated refresh token (theft signal) burns the whole
    family: the reused token AND the freshly-issued one both stop working."""
    await register(client, "reuse@example.com")
    body = await login(client, "reuse@example.com")
    old_refresh = body["refresh_token"]

    # Legit rotation -> a new pair; old token is now revoked.
    rotated = (
        await client.post("/auth/refresh", json={"refresh_token": old_refresh})
    ).json()
    new_refresh = rotated["refresh_token"]

    # Attacker replays the OLD (already-rotated) refresh token.
    reuse = await client.post("/auth/refresh", json={"refresh_token": old_refresh})
    assert reuse.status_code == 401

    # Family revoked: even the legitimately-rotated token is now rejected.
    after = await client.post("/auth/refresh", json={"refresh_token": new_refresh})
    assert after.status_code == 401

    # Recovery: a fresh login issues a token in the new family that works.
    body2 = await login(client, "reuse@example.com")
    ok = await client.post(
        "/auth/refresh", json={"refresh_token": body2["refresh_token"]}
    )
    assert ok.status_code == 200


async def test_refresh_token_is_not_an_access_token(client):
    await register(client, "e@example.com")
    body = await login(client, "e@example.com")
    res = await client.get(
        "/auth/me", headers={"Authorization": f"Bearer {body['refresh_token']}"}
    )
    assert res.status_code == 401


async def test_revoked_refresh_rejected_after_logout(client):
    await register(client, "f@example.com")
    body = await login(client, "f@example.com")
    res = await client.post(
        "/auth/logout",
        headers={"Authorization": f"Bearer {body['access_token']}"},
        json={"refresh_token": body["refresh_token"]},
    )
    assert res.status_code == 200

    # Both tokens are now revoked.
    res = await client.get(
        "/auth/me", headers={"Authorization": f"Bearer {body['access_token']}"}
    )
    assert res.status_code == 401
    res = await client.post(
        "/auth/refresh", json={"refresh_token": body["refresh_token"]}
    )
    assert res.status_code == 401


async def test_otp_lockout_after_max_attempts(client):
    """After 5 wrong codes, the OTP is invalidated even for the correct code —
    a per-email brute-force lockout independent of the OTP's own TTL."""
    email = "otp-lockout@example.com"
    await register(client, email)
    res = await client.post("/auth/forgot-password", json={"email": email})
    assert res.status_code == 200

    real_code = await app.state.cache.get_json(_otp_key(email))
    assert real_code is not None

    for _ in range(5):
        res = await client.post(
            "/auth/verify-otp", json={"email": email, "code": "000000"}
        )
        assert res.status_code == 400

    # Locked out now — even the real code is rejected with the same message.
    res = await client.post("/auth/verify-otp", json={"email": email, "code": real_code})
    assert res.status_code == 400
    assert res.json()["detail"] == "That code is incorrect or has expired."


@pytest.mark.parametrize("secret", ["", "CHANGE_ME", "too-short"])
def test_weak_jwt_secret_refuses_boot(secret):
    with pytest.raises(pydantic.ValidationError):
        Settings(
            DATABASE_URL="sqlite+aiosqlite:///./x.db",
            JWT_SECRET=secret,
            _env_file=None,
        )


async def test_refresh_rejects_a_valid_token_for_a_deleted_user(client, db_session):
    """The refresh token itself is still valid (unrevoked, current family gen),
    but the user it names no longer exists in the DB — the 401 branch at
    auth.py's `if user is None` inside /auth/refresh."""
    email = "ghost@example.com"
    await register(client, email)
    body = await login(client, email)

    await db_session.execute(delete(User).where(User.email == email))
    await db_session.commit()

    res = await client.post(
        "/auth/refresh", json={"refresh_token": body["refresh_token"]}
    )
    assert res.status_code == 401
    assert res.json()["detail"] == "User not found"


async def test_forgot_password_email_send_failure_is_logged_and_swallowed(
    client, monkeypatch
):
    """A provider error must never break forgot-password's generic response,
    and the OTP it already cached stays valid (Policy: never break this
    endpoint on a delivery failure)."""
    import app.routers.auth as auth_module

    class _FailingEmailService:
        async def send_otp_email(self, to, code):
            raise RuntimeError("provider unreachable")

    monkeypatch.setattr(auth_module, "get_email_service", lambda: _FailingEmailService())

    email = "email-fail@example.com"
    await register(client, email)
    res = await client.post("/auth/forgot-password", json={"email": email})
    assert res.status_code == 200

    real_code = await app.state.cache.get_json(_otp_key(email))
    assert real_code is not None

    res = await client.post("/auth/verify-otp", json={"email": email, "code": real_code})
    assert res.status_code == 200


async def test_reset_password_full_flow_then_login_with_new_password(client):
    email = "reset-flow@example.com"
    await register(client, email, password="OldPassw0rd1")
    res = await client.post("/auth/forgot-password", json={"email": email})
    assert res.status_code == 200

    real_code = await app.state.cache.get_json(_otp_key(email))
    assert real_code is not None

    verify = await client.post(
        "/auth/verify-otp", json={"email": email, "code": real_code}
    )
    assert verify.status_code == 200
    reset_token = verify.json()["reset_token"]

    reset = await client.post(
        "/auth/reset-password",
        json={"reset_token": reset_token, "new_password": "NewPassw0rd1"},
    )
    assert reset.status_code == 200
    assert reset.json()["detail"] == "Your password has been reset. Please sign in."

    # Old password no longer works; the new one does.
    bad = await client.post(
        "/auth/login", json={"email": email, "password": "OldPassw0rd1"}
    )
    assert bad.status_code == 401
    ok = await client.post(
        "/auth/login", json={"email": email, "password": "NewPassw0rd1"}
    )
    assert ok.status_code == 200


async def test_reset_password_rejects_an_invalid_token(client):
    res = await client.post(
        "/auth/reset-password",
        json={"reset_token": "not-a-real-reset-token", "new_password": "NewPassw0rd1"},
    )
    assert res.status_code == 400
