"""Symmetric encryption for sensitive chat content at rest (flaw #8).

Chat ``user_message`` / ``ai_response`` are encrypted with Fernet (AES-128-CBC +
HMAC, from the ``cryptography`` package) before they touch the database, and
decrypted transparently on read via the ``EncryptedText`` SQLAlchemy type — so
no router logic changes and authenticated owners still receive plaintext.

The key comes from ``settings.CHAT_ENCRYPTION_KEY`` (validated/auto-generated in
config). Decryption is fault-tolerant: a row that fails to decrypt (legacy
plaintext written before encryption existed, or a rotated/ephemeral key) is
returned as-is rather than raising, so the chat-history endpoint never 500s
(Policy 6).
"""

from __future__ import annotations

import logging
from functools import lru_cache

from cryptography.fernet import Fernet, InvalidToken
from sqlalchemy import Text
from sqlalchemy.types import TypeDecorator

from ..config import get_settings
from ..observability import inc

logger = logging.getLogger("thrive-ai.crypto")


@lru_cache
def _fernet() -> Fernet:
    return Fernet(get_settings().CHAT_ENCRYPTION_KEY.encode())


def encrypt_text(plaintext: str) -> str:
    """Encrypt a UTF-8 string to a Fernet token (urlsafe base64, ASCII)."""
    return _fernet().encrypt(plaintext.encode("utf-8")).decode("ascii")


def decrypt_text(ciphertext: str) -> str:
    """Decrypt a Fernet token back to plaintext.

    On failure (legacy plaintext or key mismatch) return the stored value as-is
    and log — readers never crash on an undecryptable row.
    """
    try:
        return _fernet().decrypt(ciphertext.encode("ascii")).decode("utf-8")
    except (InvalidToken, ValueError):
        logger.warning("decrypt_text: undecryptable value returned as-is.")
        inc("thrive_chat_decrypt_failures_total")
        return ciphertext


class EncryptedText(TypeDecorator):
    """Transparently encrypt on write / decrypt on read. Stored as TEXT."""

    impl = Text
    cache_ok = True

    def process_bind_param(self, value: str | None, dialect: object) -> str | None:
        if value is None:
            return None
        return encrypt_text(value)

    def process_result_value(self, value: str | None, dialect: object) -> str | None:
        if value is None:
            return None
        return decrypt_text(value)
