"""Chat content encryption at rest (services/crypto.py)."""

from __future__ import annotations

from app.observability import render_prometheus, reset_metrics
from app.services.crypto import decrypt_text, encrypt_text


def test_encrypt_decrypt_round_trip():
    plaintext = "I feel a bit anxious today — let's breathe. 😌"
    token = encrypt_text(plaintext)
    assert token != plaintext
    assert token.startswith("gAAAA")  # Fernet token marker
    assert decrypt_text(token) == plaintext


def test_decrypt_tolerates_legacy_plaintext():
    # Rows written before encryption existed must be returned as-is, not raise.
    assert decrypt_text("plain old row") == "plain old row"


def test_decrypt_failure_increments_metric():
    reset_metrics()
    assert decrypt_text("plain old row") == "plain old row"
    assert "thrive_chat_decrypt_failures_total 1.0" in render_prometheus()
