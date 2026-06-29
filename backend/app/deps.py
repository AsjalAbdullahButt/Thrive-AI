"""Shared FastAPI dependencies and small ownership helpers."""
from __future__ import annotations

from fastapi import HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from .models import Session
from .redis_client import CacheClient
from .services.ml_service import MLService
from .services.safety_guardrail import SafetyGuardrail


def get_ml(request: Request) -> MLService:
    return request.app.state.ml_service


def get_cache(request: Request) -> CacheClient:
    return request.app.state.cache


def get_guardrail(request: Request) -> SafetyGuardrail:
    return request.app.state.guardrail


async def get_owned_session(
    db: AsyncSession, session_id: str, user_id: str
) -> Session:
    """Return the session if it belongs to user_id, else 404 (no leak of others')."""
    session = (
        await db.execute(select(Session).where(Session.session_id == session_id))
    ).scalar_one_or_none()
    if session is None or session.user_id != user_id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Session not found"
        )
    return session
