"""Observability: metrics endpoint, PII-free structured logs, optional Sentry (Phase 6)."""
from __future__ import annotations

import logging

from app.observability import (
    JsonLogFormatter,
    init_sentry,
    render_prometheus,
    reset_metrics,
)

from .conftest import auth_headers


def test_json_formatter_only_emits_allowlisted_fields():
    """The structured formatter must never serialise a request/response body,
    token, or other non-allowlisted attribute — only the safe field set."""
    reset_metrics()
    record = logging.LogRecord(
        name="thrive-ai",
        level=logging.INFO,
        pathname=__file__,
        lineno=1,
        msg="POST /chat -> 200",
        args=(),
        exc_info=None,
    )
    record.request_id = "abc123"
    record.user_id = "u-1"
    record.status = 200
    # A sensitive attribute that must NOT appear in the output.
    record.body = "I want to kill myself"  # noqa: S105 — test fixture, not a secret

    out = JsonLogFormatter().format(record)
    assert "abc123" in out
    assert '"user_id": "u-1"' in out
    assert "kill myself" not in out
    assert "body" not in out


def test_init_sentry_noop_without_dsn():
    assert init_sentry("", "dev") is False
    assert init_sentry("   ", "prod") is False


async def test_metrics_endpoint_exposes_request_counter(client):
    reset_metrics()
    # Drive one request so the middleware records it.
    await client.get("/health")
    res = await client.get("/metrics")
    assert res.status_code == 200
    body = res.text
    assert "thrive_http_requests_total" in body
    assert 'method="GET"' in body


async def test_crisis_increments_metric(client, monkeypatch):
    import app.routers.chat as chat_router

    async def _no_llm(*args, **kwargs):
        raise AssertionError("LLM called on crisis")

    monkeypatch.setattr(chat_router, "generate_grounded_reply", _no_llm)
    reset_metrics()

    headers = await auth_headers(client, "obs-crisis@example.com")
    await client.post(
        "/chat", headers=headers, json={"message": "I want to kill myself"}
    )
    metrics = (await client.get("/metrics")).text
    assert "thrive_crisis_events_total" in metrics
