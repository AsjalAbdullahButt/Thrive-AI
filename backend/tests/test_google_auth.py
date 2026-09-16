"""POST /auth/google: not-configured 503, token-verification error paths, and
the upsert-by-email flow (new user vs. existing user), with Google's own
verifier mocked — no real network call to Google."""

from __future__ import annotations

from app.config import get_settings

FAKE_ID_TOKEN = "fake-google-id-token-0123456789"


def _claims(**overrides) -> dict:
    base = {
        "iss": "accounts.google.com",
        "email": "gina@example.com",
        "name": "Gina Example",
        "picture": "https://example.com/pic.jpg",
    }
    base.update(overrides)
    return base


def _mock_verify(monkeypatch, *, claims=None, raise_error: Exception | None = None):
    from google.oauth2 import id_token as google_id_token

    def fake_verify(*args, **kwargs):
        if raise_error is not None:
            raise raise_error
        return claims

    monkeypatch.setattr(google_id_token, "verify_oauth2_token", fake_verify)


async def test_google_auth_503_when_not_configured(client):
    # GOOGLE_WEB_CLIENT_ID="" is the conftest default.
    res = await client.post("/auth/google", json={"id_token": FAKE_ID_TOKEN})
    assert res.status_code == 503


async def test_google_auth_creates_and_then_reuses_the_same_user(client, monkeypatch):
    monkeypatch.setenv("GOOGLE_WEB_CLIENT_ID", "test-client-id")
    get_settings.cache_clear()
    _mock_verify(monkeypatch, claims=_claims())
    try:
        res1 = await client.post("/auth/google", json={"id_token": FAKE_ID_TOKEN})
        assert res1.status_code == 200, res1.text
        body1 = res1.json()
        assert body1["user"]["email"] == "gina@example.com"
        assert body1["user"]["name"] == "Gina Example"
        assert body1["refresh_token"]

        # Second sign-in with the same verified email: same user, not a
        # duplicate (upsert-by-email), and it still gets a fresh token pair.
        res2 = await client.post("/auth/google", json={"id_token": FAKE_ID_TOKEN})
        assert res2.status_code == 200, res2.text
        assert res2.json()["user"]["id"] == body1["user"]["id"]
    finally:
        get_settings.cache_clear()


async def test_google_auth_defaults_name_from_email_local_part(client, monkeypatch):
    monkeypatch.setenv("GOOGLE_WEB_CLIENT_ID", "test-client-id")
    get_settings.cache_clear()
    _mock_verify(monkeypatch, claims=_claims(name=None, email="nameless@example.com"))
    try:
        res = await client.post("/auth/google", json={"id_token": FAKE_ID_TOKEN})
        assert res.status_code == 200, res.text
        assert res.json()["user"]["name"] == "nameless"
    finally:
        get_settings.cache_clear()


async def test_google_auth_401_on_invalid_issuer(client, monkeypatch):
    monkeypatch.setenv("GOOGLE_WEB_CLIENT_ID", "test-client-id")
    get_settings.cache_clear()
    _mock_verify(monkeypatch, claims=_claims(iss="https://evil.example.com"))
    try:
        res = await client.post("/auth/google", json={"id_token": FAKE_ID_TOKEN})
        assert res.status_code == 401
        assert "issuer" in res.json()["detail"].lower()
    finally:
        get_settings.cache_clear()


async def test_google_auth_401_when_claims_have_no_email(client, monkeypatch):
    monkeypatch.setenv("GOOGLE_WEB_CLIENT_ID", "test-client-id")
    get_settings.cache_clear()
    _mock_verify(monkeypatch, claims=_claims(email=""))
    try:
        res = await client.post("/auth/google", json={"id_token": FAKE_ID_TOKEN})
        assert res.status_code == 401
    finally:
        get_settings.cache_clear()


async def test_google_auth_401_on_bad_token(client, monkeypatch):
    monkeypatch.setenv("GOOGLE_WEB_CLIENT_ID", "test-client-id")
    get_settings.cache_clear()
    _mock_verify(monkeypatch, raise_error=ValueError("Token used too early"))
    try:
        res = await client.post("/auth/google", json={"id_token": FAKE_ID_TOKEN})
        assert res.status_code == 401
    finally:
        get_settings.cache_clear()


async def test_google_auth_503_on_transport_error(client, monkeypatch):
    monkeypatch.setenv("GOOGLE_WEB_CLIENT_ID", "test-client-id")
    get_settings.cache_clear()
    _mock_verify(monkeypatch, raise_error=ConnectionError("network unreachable"))
    try:
        res = await client.post("/auth/google", json={"id_token": FAKE_ID_TOKEN})
        assert res.status_code == 503
    finally:
        get_settings.cache_clear()
