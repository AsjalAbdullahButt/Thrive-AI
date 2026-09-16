"""Shared test fixtures (Phase 5).

Environment is forced to test-safe values BEFORE any `app.*` import so the
suite never needs MySQL, Redis, a .env file, or the ML artifact:
- DATABASE_URL -> a throwaway aiosqlite file (also used by the app's own
  engine for /health's SELECT 1),
- get_db is additionally overridden with a per-test SQLite database,
- the cache is the in-process fallback, the guardrail is the heuristic one,
- the rate limiter is disabled by default (test_rate_limit re-enables it).
"""

from __future__ import annotations

import os
import tempfile

_TMP = tempfile.mkdtemp(prefix="thrive_tests_")
os.environ["DATABASE_URL"] = f"sqlite+aiosqlite:///{_TMP}/app_engine.db"
os.environ["JWT_SECRET"] = "unit-test-secret-0123456789abcdef0123456789abcdef"
os.environ["REDIS_URL"] = ""  # skip Redis probes; in-process cache/limits
os.environ["ENV"] = "dev"
os.environ["GOOGLE_WEB_CLIENT_ID"] = ""
os.environ.pop("CHAT_ENCRYPTION_KEY", None)  # dev auto-generates one

import httpx  # noqa: E402
import pytest_asyncio  # noqa: E402
from sqlalchemy.ext.asyncio import (  # noqa: E402
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.pool import NullPool  # noqa: E402

from app.database import get_db  # noqa: E402
from app.main import app  # noqa: E402
from app.models.base import Base  # noqa: E402
from app.rate_limit import limiter  # noqa: E402
from app.redis_client import CacheClient  # noqa: E402
from app.services.safety_guardrail import get_guardrail  # noqa: E402


@pytest_asyncio.fixture()
async def client(tmp_path):
    """An httpx client against the app with a fresh SQLite DB per test."""
    engine = create_async_engine(
        f"sqlite+aiosqlite:///{tmp_path}/test.db", poolclass=NullPool
    )
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    factory = async_sessionmaker(
        bind=engine, class_=AsyncSession, expire_on_commit=False, autoflush=False
    )

    async def override_get_db():
        async with factory() as session:
            try:
                yield session
            except Exception:
                await session.rollback()
                raise

    app.dependency_overrides[get_db] = override_get_db

    # Lifespan doesn't run under ASGITransport — provide the state the routes
    # read. No ml_service: tests exercise everything except /physiological/estimate.
    app.state.cache = CacheClient("")
    await app.state.cache.connect()
    app.state.guardrail = get_guardrail("heuristic")

    limiter.enabled = False  # test_rate_limit flips this on explicitly

    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://testserver") as c:
        yield c

    app.dependency_overrides.clear()
    limiter.enabled = False
    await engine.dispose()


@pytest_asyncio.fixture()
async def db_session(client):
    """A direct DB session against the same per-test SQLite engine `client`
    just wired up — for seeding rows the API has no way to create without a
    dependency the shared client doesn't load (e.g. physiological readings,
    which normally require the real ML model via /physiological/estimate)."""
    agen = app.dependency_overrides[get_db]()
    session = await agen.__anext__()
    try:
        yield session
    finally:
        await agen.aclose()


async def register(
    client: httpx.AsyncClient,
    email: str,
    password: str = "Passw0rd123",
    name: str = "Test User",
) -> httpx.Response:
    return await client.post(
        "/auth/register",
        json={"name": name, "email": email, "password": password},
    )


async def login(
    client: httpx.AsyncClient, email: str, password: str = "Passw0rd123"
) -> dict:
    res = await client.post("/auth/login", json={"email": email, "password": password})
    assert res.status_code == 200, res.text
    return res.json()


async def auth_headers(client: httpx.AsyncClient, email: str) -> dict[str, str]:
    await register(client, email)
    body = await login(client, email)
    return {"Authorization": f"Bearer {body['access_token']}"}
