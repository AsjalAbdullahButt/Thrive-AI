"""Observability: structured logging, dependency-free metrics, optional Sentry.

Three concerns, one module (Phase 6):

* Logging — JSON lines in prod (machine-parseable), human-readable in dev. The
  request middleware logs method/path/status/latency/request_id/user_id via
  `extra=`; the JSON formatter serialises those fields. NEVER logs request or
  response bodies, tokens, or chat content (flaw #15 stays fixed).

* Metrics — a tiny in-process counter registry rendered in Prometheus text
  format at GET /metrics. No external dependency (prometheus_client is optional
  and not required to run). Counters: requests, 4xx/5xx, crisis events, LLM
  calls vs CBT fallbacks, cache hits/misses.

* Error tracking — Sentry, initialised ONLY when SENTRY_DSN is set AND the SDK
  is installed. A no-op otherwise, so the app runs fine without it.
"""

from __future__ import annotations

import json
import logging
import threading
from collections import defaultdict

logger = logging.getLogger("thrive-ai.obs")

# Fields we deliberately surface in structured logs. Anything not here (e.g. a
# request body) is never emitted — keeps PII/secret leakage impossible by design.
_LOG_EXTRA_FIELDS = ("request_id", "user_id", "method", "path", "status", "latency_ms")


class JsonLogFormatter(logging.Formatter):
    """Render a log record as a single JSON line with allow-listed extras."""

    def format(self, record: logging.LogRecord) -> str:
        payload: dict = {
            "ts": self.formatTime(record, "%Y-%m-%dT%H:%M:%S%z"),
            "level": record.levelname,
            "logger": record.name,
            "msg": record.getMessage(),
        }
        for field in _LOG_EXTRA_FIELDS:
            val = getattr(record, field, None)
            if val is not None:
                payload[field] = val
        if record.exc_info:
            payload["exc"] = self.formatException(record.exc_info)
        return json.dumps(payload, default=str)


def configure_logging(env: str) -> None:
    """JSON logs in prod, human-readable in dev. Idempotent."""
    root = logging.getLogger()
    root.setLevel(logging.INFO)
    for h in list(root.handlers):
        root.removeHandler(h)
    handler = logging.StreamHandler()
    if env == "prod":
        handler.setFormatter(JsonLogFormatter())
    else:
        handler.setFormatter(
            logging.Formatter(
                "%(asctime)s | %(levelname)s | %(name)s | %(message)s",
                datefmt="%H:%M:%S",
            )
        )
    root.addHandler(handler)


# ── Metrics registry ────────────────────────────────────────────────────────

_lock = threading.Lock()
# (metric_name, sorted label tuple) -> count
_counters: dict[tuple[str, tuple[tuple[str, str], ...]], float] = defaultdict(float)
_HELP: dict[str, str] = {
    "thrive_http_requests_total": "HTTP requests by method and status class.",
    "thrive_crisis_events_total": "Chat turns flagged as a crisis by the guardrail.",
    "thrive_llm_calls_total": "Grounded chat replies by result (provider call vs fallback).",
    "thrive_cache_ops_total": "Cache reads by outcome (hit vs miss).",
    "thrive_chat_decrypt_failures_total": (
        "Chat rows that failed to decrypt and were returned as-is (Policy 6)."
    ),
}


def inc(name: str, value: float = 1.0, **labels: str) -> None:
    """Increment a counter. Labels are optional and low-cardinality only."""
    key = (name, tuple(sorted(labels.items())))
    with _lock:
        _counters[key] += value


def render_prometheus() -> str:
    """Serialise the registry in Prometheus text exposition format."""
    lines: list[str] = []
    emitted_help: set[str] = set()
    with _lock:
        snapshot = dict(_counters)
    for (name, labels), value in sorted(snapshot.items()):
        if name not in emitted_help:
            if name in _HELP:
                lines.append(f"# HELP {name} {_HELP[name]}")
            lines.append(f"# TYPE {name} counter")
            emitted_help.add(name)
        label_str = (
            "{" + ",".join(f'{k}="{v}"' for k, v in labels) + "}" if labels else ""
        )
        lines.append(f"{name}{label_str} {value}")
    return "\n".join(lines) + "\n"


def reset_metrics() -> None:
    """Test helper — clear all counters."""
    with _lock:
        _counters.clear()


# ── Sentry (optional) ─────────────────────────────────────────────────────────


def init_sentry(dsn: str, env: str) -> bool:
    """Initialise Sentry iff a DSN is provided and the SDK is importable.

    Returns True when active. No-ops (returns False) otherwise so the app runs
    without the dependency.
    """
    dsn = (dsn or "").strip()
    if not dsn:
        return False
    try:
        import sentry_sdk
    except ModuleNotFoundError:
        logger.warning("SENTRY_DSN set but sentry-sdk is not installed — skipping.")
        return False
    sentry_sdk.init(dsn=dsn, environment=env, traces_sample_rate=0.0)
    logger.info("Sentry error tracking initialised (env=%s).", env)
    return True
