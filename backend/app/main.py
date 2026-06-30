"""FastAPI application entrypoint.

Startup: load the ML bundle once, connect the cache (Redis or in-process), and
build the safety guardrail — all stored on app.state. CORS is enabled for the
Flutter dev origins. /health reports DB + cache + model status.
"""
from __future__ import annotations

import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from slowapi.errors import RateLimitExceeded
from slowapi.middleware import SlowAPIMiddleware
from sqlalchemy import text

from .config import get_settings
from .database import engine
from .rate_limit import limiter, rate_limit_exceeded_handler
from .redis_client import CacheClient
from .routers import auth, chat, dashboard, physiological, sessions
from .services.ml_service import MLService
from .services.safety_guardrail import get_guardrail

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
    datefmt="%H:%M:%S",
)
logger = logging.getLogger("thrive-ai")

settings = get_settings()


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

    # Safety guardrail (heuristic by default).
    app.state.guardrail = get_guardrail(settings.SAFETY_MODE)
    logger.info("Safety guardrail: %s", type(app.state.guardrail).__name__)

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

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins_list,
    allow_origin_regex=r"http://(localhost|127\.0\.0\.1|10\.0\.2\.2)(:\d+)?",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(sessions.router)
app.include_router(physiological.router)
app.include_router(chat.router)
app.include_router(dashboard.router)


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
    return {
        "status": status,
        "database": "ok" if db_ok else "down",
        "cache": {"ok": cache_ok, "backend": cache_backend},
        "model": {
            "ok": model_ok,
            "features": ml.features if ml else None,
            "stress_class": ml.label_map[ml.stress_class] if ml else None,
        },
    }


@app.get("/", tags=["meta"])
async def root() -> dict:
    return {"name": "Thrive-AI API", "docs": "/docs", "health": "/health"}
