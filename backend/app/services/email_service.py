"""Password-reset OTP email delivery.

`forgot_password` (auth.py) needs to actually deliver the OTP in production.
This mirrors the LLM_PROVIDER graceful-degradation pattern in llm_service.py:
`EMAIL_PROVIDER` selects the implementation, and a delivery failure is caught
and logged by the caller — it never breaks the (deliberately generic,
no-enumeration) forgot-password response.

- "console" (default, dev): logs the OTP instead of sending mail — the
  original dev-only behavior, unchanged.
- "resend": sends via the Resend HTTP API. `config._validate_email_provider`
  refuses to boot with "console" in prod, so a real deployment can never
  silently fall back to the no-op.
"""

from __future__ import annotations

import logging
from abc import ABC, abstractmethod
from functools import lru_cache

import httpx

from ..config import get_settings

logger = logging.getLogger("thrive-ai.email")

_RESEND_API_URL = "https://api.resend.com/emails"


class EmailService(ABC):
    """Minimal send interface so the provider behind it can be swapped."""

    @abstractmethod
    async def send_otp_email(self, to: str, code: str) -> None:
        """Deliver the password-reset OTP to `to`. Raises on failure —
        callers are responsible for catching and degrading."""


class ConsoleEmailService(EmailService):
    """Dev default: logs the OTP instead of sending mail."""

    async def send_otp_email(self, to: str, code: str) -> None:
        logger.info("DEV password-reset OTP for %s: %s (emailed in prod)", to, code)


class ResendEmailService(EmailService):
    """Sends via the Resend HTTP API (https://resend.com) using httpx
    directly — already a project dependency — rather than the `resend` SDK,
    which is a thin synchronous wrapper around the same REST call."""

    def __init__(self, api_key: str, from_address: str) -> None:
        self._api_key = api_key
        self._from = from_address

    async def send_otp_email(self, to: str, code: str) -> None:
        async with httpx.AsyncClient(timeout=10.0) as client:
            resp = await client.post(
                _RESEND_API_URL,
                headers={"Authorization": f"Bearer {self._api_key}"},
                json={
                    "from": self._from,
                    "to": [to],
                    "subject": "Your Thrive-AI password reset code",
                    "text": (
                        f"Your password reset code is {code}. It expires in "
                        "10 minutes. If you didn't request this, you can "
                        "safely ignore this email."
                    ),
                },
            )
            resp.raise_for_status()


@lru_cache
def get_email_service() -> EmailService:
    settings = get_settings()
    if settings.EMAIL_PROVIDER == "resend":
        return ResendEmailService(settings.RESEND_API_KEY, settings.EMAIL_FROM)
    return ConsoleEmailService()
