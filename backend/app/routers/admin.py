"""Admin / escalation hooks (master spec Phase 5, flaw #6).

A minimal, header-key-guarded read of the crisis audit trail — NOT a full admin
UI. When ADMIN_API_KEY is unset (the default) the route returns 404 and is
invisible; a missing or wrong key also returns 404 so the endpoint's existence
is never revealed. The key is compared with secrets.compare_digest (constant
time). message_excerpt is decrypted transparently on read for the operator.
"""

from __future__ import annotations

import secrets

from fastapi import APIRouter, Depends, Header, HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from ..config import get_settings
from ..database import get_db
from ..models import SafetyEvent
from ..rate_limit import ADMIN_LIMIT, limiter

router = APIRouter(prefix="/admin", tags=["admin"])

_NOT_FOUND = HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Not Found")


@limiter.limit(ADMIN_LIMIT)
async def require_admin(
    request: Request,
    x_admin_api_key: str | None = Header(default=None, alias="X-Admin-Api-Key"),
) -> None:
    """Gate: invisible (404) unless a configured key matches the header exactly.

    Rate-limited (ADMIN_LIMIT) here, in the dependency, rather than on the
    route function: a 404 raised by this dependency short-circuits FastAPI's
    dependency resolution before the route body (and any decorator on it)
    ever runs, so a decorator on `safety_events` would never see wrong-key
    requests. Limiting here means even a key-guessing script is capped —
    the endpoint stays 404-invisible either way.
    """
    configured = (get_settings().ADMIN_API_KEY or "").strip()
    if not configured:
        raise _NOT_FOUND  # feature disabled => invisible
    provided = (x_admin_api_key or "").strip()
    if not provided or not secrets.compare_digest(provided, configured):
        raise _NOT_FOUND  # wrong/missing key => still invisible


@router.get("/safety-events")
async def safety_events(
    _: None = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
    limit: int = 200,
) -> list[dict]:
    """Most-recent crisis events (decrypted excerpts) for escalation/audit."""
    rows = (
        (
            await db.execute(
                select(SafetyEvent)
                .order_by(SafetyEvent.timestamp.desc())
                .limit(max(1, min(limit, 1000)))
            )
        )
        .scalars()
        .all()
    )
    return [
        {
            "event_id": e.event_id,
            "user_id": e.user_id,
            "session_id": e.session_id,
            "timestamp": e.timestamp.isoformat(),
            "crisis_confidence": float(e.crisis_confidence),
            "message_excerpt": e.message_excerpt,
        }
        for e in rows
    ]
