"""Cache client with graceful degradation.

Tries to connect to Redis on startup. If Redis is unreachable, it transparently
falls back to an in-process TTL dict so the app keeps working (Policy 4). The
public interface (`get_json` / `set_json` / `ping`) is identical either way.
"""

from __future__ import annotations

import json
import logging
import time
from typing import Any

from .observability import inc

logger = logging.getLogger("thrive-ai.cache")


class CacheClient:
    def __init__(self, redis_url: str):
        self._redis_url = redis_url
        self._redis: Any = None  # redis.asyncio client when connected
        self._memory: dict[str, tuple[float, str]] = {}  # key -> (expiry_ts, json)
        self.backend = "uninitialized"

    async def connect(self) -> None:
        """Attempt Redis; on any failure, use the in-process fallback."""
        try:
            import redis.asyncio as aioredis

            client = aioredis.from_url(
                self._redis_url,
                socket_connect_timeout=2,
                socket_timeout=2,
                decode_responses=True,
            )
            await client.ping()
            self._redis = client
            self.backend = "redis"
            logger.info("Cache backend: Redis (%s)", self._redis_url)
        except Exception as e:  # noqa: BLE001 — any failure → fallback
            self._redis = None
            self.backend = "in-process"
            logger.warning(
                "Redis unavailable (%s: %s) — using in-process TTL cache.",
                type(e).__name__,
                str(e)[:80],
            )

    async def set_json(self, key: str, value: Any, ttl_seconds: int) -> None:
        payload = json.dumps(value)
        if self._redis is not None:
            try:
                await self._redis.set(key, payload, ex=ttl_seconds)
                return
            except Exception as e:  # noqa: BLE001
                logger.warning("Redis SET failed (%s); falling back this call.", e)
        self._memory[key] = (time.time() + ttl_seconds, payload)

    async def get_json(self, key: str) -> Any | None:
        if self._redis is not None:
            try:
                raw = await self._redis.get(key)
                inc("thrive_cache_ops_total", op="hit" if raw is not None else "miss")
                return json.loads(raw) if raw is not None else None
            except Exception as e:  # noqa: BLE001
                logger.warning("Redis GET failed (%s); falling back this call.", e)
        item = self._memory.get(key)
        if item is None:
            inc("thrive_cache_ops_total", op="miss")
            return None
        expiry, payload = item
        if time.time() > expiry:
            self._memory.pop(key, None)
            inc("thrive_cache_ops_total", op="miss")
            return None
        inc("thrive_cache_ops_total", op="hit")
        return json.loads(payload)

    async def delete(self, key: str) -> None:
        if self._redis is not None:
            try:
                await self._redis.delete(key)
                return
            except Exception as e:  # noqa: BLE001
                logger.warning("Redis DEL failed (%s); falling back this call.", e)
        self._memory.pop(key, None)

    async def ping(self) -> bool:
        if self._redis is not None:
            try:
                return bool(await self._redis.ping())
            except Exception:  # noqa: BLE001
                return False
        return True  # in-process cache is always "up"

    async def close(self) -> None:
        if self._redis is not None:
            try:
                await self._redis.aclose()
            except Exception:  # noqa: BLE001
                pass


# Session stress-context cache key + TTL (4h per the privacy policy).
STRESS_CTX_TTL_SECONDS = 4 * 60 * 60


def stress_ctx_key(session_id: str) -> str:
    return f"stress_ctx:{session_id}"


# Per-user rolling feature-window buffer for calibration (Phase 2). 30-day TTL
# so a user's baseline persists across sessions but ages out if they go dormant.
CALIB_BUFFER_TTL_SECONDS = 30 * 24 * 60 * 60


def calib_buffer_key(user_id: str) -> str:
    return f"calib_buf:{user_id}"
