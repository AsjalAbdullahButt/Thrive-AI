"""Password-reset email delivery: boot-time provider validation, provider
selection (get_email_service), and the Resend HTTP call — mocked throughout,
no real network in tests."""

from __future__ import annotations

import logging

import pydantic
import pytest
from cryptography.fernet import Fernet

from app.config import Settings, get_settings
from app.services.email_service import (
    ConsoleEmailService,
    ResendEmailService,
    get_email_service,
)

_VALID_FERNET_KEY = Fernet.generate_key().decode()
_JWT_SECRET = "unit-test-secret-0123456789abcdef0123456789abcdef"


def _prod_settings(**overrides):
    kwargs = {
        "DATABASE_URL": "sqlite+aiosqlite:///./x.db",
        "JWT_SECRET": _JWT_SECRET,
        "ENV": "prod",
        "CORS_ORIGINS": "https://app.example.com",
        "CHAT_ENCRYPTION_KEY": _VALID_FERNET_KEY,
        "_env_file": None,
    }
    kwargs.update(overrides)
    return Settings(**kwargs)


# ── Boot-time validation (config._validate_email_provider) ─────────────────


def test_console_provider_in_prod_refuses_boot():
    with pytest.raises(pydantic.ValidationError, match="EMAIL_PROVIDER"):
        _prod_settings(EMAIL_PROVIDER="console")


def test_resend_provider_without_credentials_refuses_boot():
    with pytest.raises(pydantic.ValidationError, match="RESEND_API_KEY"):
        _prod_settings(EMAIL_PROVIDER="resend", RESEND_API_KEY="", EMAIL_FROM="")


def test_unknown_provider_refuses_boot():
    with pytest.raises(pydantic.ValidationError):
        Settings(
            DATABASE_URL="sqlite+aiosqlite:///./x.db",
            JWT_SECRET=_JWT_SECRET,
            EMAIL_PROVIDER="sendgrid",
            _env_file=None,
        )


def test_resend_provider_with_credentials_boots_in_prod():
    settings = _prod_settings(
        EMAIL_PROVIDER="resend", RESEND_API_KEY="key123", EMAIL_FROM="a@b.com"
    )
    assert settings.EMAIL_PROVIDER == "resend"


def test_console_provider_is_fine_in_dev():
    settings = Settings(
        DATABASE_URL="sqlite+aiosqlite:///./x.db", JWT_SECRET=_JWT_SECRET, _env_file=None
    )
    assert settings.EMAIL_PROVIDER == "console"


# ── Provider selection (get_email_service) ──────────────────────────────────


def test_get_email_service_defaults_to_console(monkeypatch):
    monkeypatch.delenv("EMAIL_PROVIDER", raising=False)
    get_settings.cache_clear()
    get_email_service.cache_clear()
    try:
        assert isinstance(get_email_service(), ConsoleEmailService)
    finally:
        get_settings.cache_clear()
        get_email_service.cache_clear()


def test_get_email_service_returns_resend_when_configured(monkeypatch):
    monkeypatch.setenv("EMAIL_PROVIDER", "resend")
    monkeypatch.setenv("RESEND_API_KEY", "test-key")
    monkeypatch.setenv("EMAIL_FROM", "noreply@example.com")
    get_settings.cache_clear()
    get_email_service.cache_clear()
    try:
        assert isinstance(get_email_service(), ResendEmailService)
    finally:
        monkeypatch.delenv("EMAIL_PROVIDER", raising=False)
        monkeypatch.delenv("RESEND_API_KEY", raising=False)
        monkeypatch.delenv("EMAIL_FROM", raising=False)
        get_settings.cache_clear()
        get_email_service.cache_clear()


# ── ConsoleEmailService (dev default) ───────────────────────────────────────


async def test_console_email_service_logs_otp(caplog):
    caplog.set_level(logging.INFO, logger="thrive-ai.email")
    await ConsoleEmailService().send_otp_email("user@example.com", "123456")
    assert "user@example.com" in caplog.text
    assert "123456" in caplog.text


# ── ResendEmailService (mocked HTTP — no real network) ──────────────────────


class _FakeResponse:
    def __init__(self, status_code: int = 200) -> None:
        self.status_code = status_code

    def raise_for_status(self) -> None:
        if self.status_code >= 400:
            raise RuntimeError(f"HTTP {self.status_code}")


class _FakeAsyncClient:
    last_call: dict | None = None

    def __init__(self, *args, **kwargs) -> None:
        pass

    async def __aenter__(self):
        return self

    async def __aexit__(self, *exc):
        return False

    async def post(self, url, *, headers, json):
        _FakeAsyncClient.last_call = {"url": url, "headers": headers, "json": json}
        return _FakeResponse(200)


class _FakeAsyncClientError(_FakeAsyncClient):
    async def post(self, url, *, headers, json):
        return _FakeResponse(500)


async def test_resend_email_service_calls_provider_api(monkeypatch):
    import app.services.email_service as email_service

    monkeypatch.setattr(email_service.httpx, "AsyncClient", _FakeAsyncClient)
    service = ResendEmailService("test-key", "Thrive AI <noreply@example.com>")

    await service.send_otp_email("user@example.com", "654321")

    call = _FakeAsyncClient.last_call
    assert call is not None
    assert call["url"] == "https://api.resend.com/emails"
    assert call["headers"]["Authorization"] == "Bearer test-key"
    assert call["json"]["to"] == ["user@example.com"]
    assert call["json"]["from"] == "Thrive AI <noreply@example.com>"
    assert "654321" in call["json"]["text"]


async def test_resend_email_service_raises_on_provider_error(monkeypatch):
    import app.services.email_service as email_service

    monkeypatch.setattr(email_service.httpx, "AsyncClient", _FakeAsyncClientError)
    service = ResendEmailService("test-key", "noreply@example.com")

    with pytest.raises(RuntimeError):
        await service.send_otp_email("user@example.com", "111111")
