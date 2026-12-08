"""FastAPI application entrypoint.

Startup: load the ML bundle once, connect the cache (Redis or in-process), and
build the safety guardrail — all stored on app.state. CORS is enabled for the
Flutter dev origins. /health reports DB + cache + model status.
"""

from __future__ import annotations

import logging
import time
import uuid
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from slowapi.errors import RateLimitExceeded
from slowapi.middleware import SlowAPIMiddleware
from sqlalchemy import text
from starlette.middleware.gzip import GZipMiddleware

from .config import get_settings
from .database import engine
from .observability import (
    configure_logging,
    inc,
    init_sentry,
    render_prometheus,
)
from .rate_limit import is_redis_backed, limiter, rate_limit_exceeded_handler
from .redis_client import CacheClient
from .routers import admin, auth, chat, dashboard, physiological, sessions
from .services.ml_service import MLService
from .services.safety_guardrail import get_guardrail

settings = get_settings()

# Structured JSON logs in prod, human-readable in dev; Sentry when configured.
configure_logging(settings.ENV)
init_sentry(settings.SENTRY_DSN, settings.ENV)
logger = logging.getLogger("thrive-ai")


def require_durable_state(
    *, env: str, cache_backend: str, rate_limit_redis: bool, redis_url: str
) -> None:
    """Fail startup (in prod) when durable shared state isn't available.

    The JWT-revocation denylist lives in the cache and the rate-limit counters
    live in the limiter's storage. An in-process fallback is NOT durable across
    workers or restarts — that would silently break token revocation and let
    rate limits reset. So in prod we refuse to boot rather than degrade
    insecurely (mirrors the config startup validators). No-op in dev.
    """
    if env != "prod":
        return
    problems: list[str] = []
    if cache_backend != "redis":
        problems.append("the cache/denylist fell back to in-process (Redis unreachable)")
    if not rate_limit_redis:
        problems.append("rate-limit counters are in-process (Redis unreachable)")
    if problems:
        raise RuntimeError(
            "ENV=prod requires a reachable Redis for durable state, but "
            + "; ".join(problems)
            + f". Set REDIS_URL to a reachable instance (current: {redis_url!r})."
        )


@asynccontextmanager
async def lifespan(app: FastAPI):
    # ML model — loaded once; feature order read from the artifact. The semantic
    # stress_state map (label -> calm/stressed/amused) is config-driven.
    app.state.ml_service = MLService(
        settings.model_path_resolved, settings.stress_state_map
    )

    # Cache — Redis if reachable, else in-process TTL fallback.
    app.state.cache = CacheClient(settings.REDIS_URL)
    await app.state.cache.connect()

    # In prod, durable shared state is mandatory (see require_durable_state).
    require_durable_state(
        env=settings.ENV,
        cache_backend=app.state.cache.backend,
        rate_limit_redis=is_redis_backed(),
        redis_url=settings.REDIS_URL,
    )

    # Safety guardrail (heuristic by default).
    app.state.guardrail = get_guardrail(settings.SAFETY_MODE)
    logger.info("Safety guardrail: %s", type(app.state.guardrail).__name__)

    logger.info(
        "LLM config: GROQ_API_KEY set=%s len=%d, LLM_MODEL=%s",
        bool(settings.GROQ_API_KEY),
        len(settings.GROQ_API_KEY),
        settings.LLM_MODEL,
    )

    logger.info("Thrive-AI backend ready.")
    yield

    await app.state.cache.close()
    await engine.dispose()


app = FastAPI(title="Thrive-AI API", version="1.0.0", lifespan=lifespan)

# Rate limiting (Phase 1). The exception handler returns HTTP 429 with the exact
# message the Flutter ApiClient renders; SlowAPIMiddleware injects rate-limit
# headers. CORS is added last so it stays outermost and decorates 429s too.
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, rate_limit_exceeded_handler)
app.add_middleware(SlowAPIMiddleware)

# Compress larger JSON payloads (dashboard/readings lists) — Phase 4.
app.add_middleware(GZipMiddleware, minimum_size=1024)

# CORS is driven entirely by CORS_ORIGINS. The localhost/emulator regex is
# enabled ONLY in dev; in prod we require explicit origins (no regex).
_cors_kwargs: dict = {
    "allow_origins": settings.cors_origins_list,
    "allow_credentials": True,
    "allow_methods": ["*"],
    "allow_headers": ["*"],
}
if settings.ENV == "dev":
    _cors_kwargs["allow_origin_regex"] = (
        r"http://(localhost|127\.0\.0\.1|10\.0\.2\.2)(:\d+)?"
    )
app.add_middleware(CORSMiddleware, **_cors_kwargs)


@app.middleware("http")
async def request_context(request: Request, call_next):
    """Assign an X-Request-ID, log method/path/status/latency, echo the id.

    NEVER logs request/response bodies — chat content is sensitive (flaw #15)."""
    request_id = uuid.uuid4().hex
    request.state.request_id = request_id
    start = time.perf_counter()
    response = await call_next(request)
    elapsed_ms = round((time.perf_counter() - start) * 1000, 1)
    response.headers["X-Request-ID"] = request_id

    status_class = f"{response.status_code // 100}xx"
    inc(
        "thrive_http_requests_total",
        method=request.method,
        status_class=status_class,
    )
    # user_id is set by get_current_user for authenticated routes (never a token).
    user_id = getattr(request.state, "user_id", None)
    logger.info(
        "%s %s -> %s (%.1fms)",
        request.method,
        request.url.path,
        response.status_code,
        elapsed_ms,
        extra={
            "request_id": request_id,
            "user_id": user_id,
            "method": request.method,
            "path": request.url.path,
            "status": response.status_code,
            "latency_ms": elapsed_ms,
        },
    )
    return response


# Largest legitimate request body is a chat turn (~2k chars); 1 MB is generous
# headroom while still bounding memory abuse (Phase 4).
_MAX_BODY_BYTES = 1_000_000


@app.middleware("http")
async def body_size_limit(request: Request, call_next):
    """Reject oversized request bodies with 413 before they are read."""
    content_length = request.headers.get("content-length")
    if content_length is not None:
        try:
            if int(content_length) > _MAX_BODY_BYTES:
                return JSONResponse(
                    status_code=413,
                    content={"detail": "Request body too large."},
                )
        except ValueError:
            return JSONResponse(
                status_code=400,
                content={"detail": "Invalid Content-Length header."},
            )
    return await call_next(request)


@app.middleware("http")
async def security_headers(request: Request, call_next):
    """Baseline security headers on every response (Phase 4). HSTS only in
    prod, where TLS terminates at the proxy; auth responses are never cached."""
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "no-referrer"
    if request.url.path.startswith("/auth/"):
        response.headers["Cache-Control"] = "no-store"
    if settings.ENV == "prod":
        response.headers["Strict-Transport-Security"] = (
            "max-age=63072000; includeSubDomains"
        )
    return response


app.include_router(auth.router)
app.include_router(sessions.router)
app.include_router(physiological.router)
app.include_router(chat.router)
app.include_router(dashboard.router)
app.include_router(admin.router)


@app.get("/health", tags=["meta"])
async def health() -> dict:
    # Database
    db_ok = False
    try:
        async with engine.connect() as conn:
            await conn.execute(text("SELECT 1"))
        db_ok = True
    except Exception as e:  # noqa: BLE001
        logger.warning("Health DB check failed: %s", e)

    # Cache
    cache = getattr(app.state, "cache", None)
    cache_ok = await cache.ping() if cache else False
    cache_backend = cache.backend if cache else "none"

    # Model
    ml = getattr(app.state, "ml_service", None)
    model_ok = ml is not None

    status = "ok" if (db_ok and model_ok) else "degraded"

    # Real, honest model metrics — read from the artifact bundle, never invented.
    # LOSO (Leave-One-Subject-Out) is the headline; cold-start = a brand-new user
    # with no calibration baseline yet.
    model_block: dict = {
        "ok": model_ok,
        "features": ml.features if ml else None,
        "stress_class": ml.label_map[ml.stress_class] if ml else None,
    }
    if ml is not None:
        m = ml.metrics
        model_block["metrics"] = {
            "loso_3class_acc": m.get("loso_3class_personalized", {}).get("acc"),
            "loso_3class_macro_f1": m.get("loso_3class_personalized", {}).get("macro_f1"),
            "loso_binary_acc": m.get("loso_binary_personalized", {}).get("acc"),
            "coldstart_3class_acc": m.get("loso_3class_coldstart_raw", {}).get("acc"),
            "coldstart_binary_acc": m.get("loso_binary_coldstart_raw", {}).get("acc"),
            "majority_baseline": m.get("majority_baseline"),
        }
        model_block["calibration"] = {
            "per_user_calibration": settings.PER_USER_CALIBRATION,
            "min_readings": settings.MIN_CALIBRATION_READINGS,
        }
        model_block["disclaimer"] = (
            "Directional wellness estimate, not a medical diagnosis."
        )

    return {
        "status": status,
        "database": "ok" if db_ok else "down",
        "cache": {"ok": cache_ok, "backend": cache_backend},
        "model": model_block,
    }


@app.get("/ready", tags=["meta"])
async def ready():
    """Readiness probe: 503 until the ML model is loaded, then 200. We gate
    traffic on model readiness (vs /health, which is a liveness/status report)."""
    ml = getattr(app.state, "ml_service", None)
    if ml is None:
        return JSONResponse(
            status_code=503, content={"status": "loading", "model": False}
        )
    return {"status": "ready", "model": True}


@app.get("/metrics", tags=["meta"])
async def metrics() -> Response:
    """Prometheus text-format counters: requests, 4xx/5xx (status_class),
    crisis events, LLM calls vs CBT fallbacks, and cache hits/misses."""
    return Response(content=render_prometheus(), media_type="text/plain; version=0.0.4")


@app.get("/", tags=["meta"])
async def root() -> dict:
    return {"name": "Thrive-AI API", "docs": "/docs", "health": "/health"}
