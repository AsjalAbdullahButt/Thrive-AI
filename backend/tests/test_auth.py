"""Auth flow: register, login, JWT round-trip, refresh rotation, boot safety."""
from __future__ import annotations

import pydantic
import pytest

from app.config import Settings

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


@pytest.mark.parametrize("secret", ["", "CHANGE_ME", "too-short"])
def test_weak_jwt_secret_refuses_boot(secret):
    with pytest.raises(pydantic.ValidationError):
        Settings(
            DATABASE_URL="sqlite+aiosqlite:///./x.db",
            JWT_SECRET=secret,
            _env_file=None,
        )
