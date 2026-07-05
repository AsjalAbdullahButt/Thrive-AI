"""Prod durable-state enforcement (Phase 5).

In prod the app must refuse to boot when Redis is unreachable, because the
JWT-revocation denylist and rate-limit counters would otherwise be non-durable.
In dev the same conditions are a no-op (graceful degradation).
"""
from __future__ import annotations

import pytest

from app.main import require_durable_state


def test_prod_without_redis_cache_refuses_boot():
    with pytest.raises(RuntimeError, match="requires a reachable Redis"):
        require_durable_state(
            env="prod",
            cache_backend="in-process",
            rate_limit_redis=True,
            redis_url="",
        )


def test_prod_without_redis_rate_limits_refuses_boot():
    with pytest.raises(RuntimeError, match="rate-limit counters are in-process"):
        require_durable_state(
            env="prod",
            cache_backend="redis",
            rate_limit_redis=False,
            redis_url="redis://x:6379/0",
        )


def test_prod_with_redis_boots():
    # Both durable -> no error.
    require_durable_state(
        env="prod",
        cache_backend="redis",
        rate_limit_redis=True,
        redis_url="redis://x:6379/0",
    )


def test_dev_without_redis_is_noop():
    # Dev tolerates the in-process fallback for both.
    require_durable_state(
        env="dev",
        cache_backend="in-process",
        rate_limit_redis=False,
        redis_url="",
    )
