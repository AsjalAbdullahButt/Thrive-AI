"""Chat: safety-screened, CBT-inspired assistant with crisis guardrail."""
from __future__ import annotations

from decimal import Decimal

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from ..database import get_db
from ..deps import get_cache, get_guardrail, get_owned_session
from ..models import ChatInteraction, User
from ..redis_client import CacheClient, stress_ctx_key
from ..schemas.chat import ChatHistoryItem, ChatRequest, ChatResponse
from ..security import get_current_user
from ..services.llm_service import generate_reply
from ..services.safety_guardrail import CRISIS_RESPONSE, CRISIS_THRESHOLD, SafetyGuardrail
from ..utils import utcnow

router = APIRouter(prefix="/chat", tags=["chat"])


@router.post("/message", response_model=ChatResponse)
async def send_message(
    body: ChatRequest,
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
    guardrail: SafetyGuardrail = Depends(get_guardrail),
    cache: CacheClient = Depends(get_cache),
) -> ChatResponse:
    await get_owned_session(db, body.session_id, current.user_id)

    # Pull the session's live stress context (if any) for stress_at_time + prompt.
    ctx = await cache.get_json(stress_ctx_key(body.session_id))
    stress_at_time = None
    if ctx and ctx.get("estimated_stress") is not None:
        stress_at_time = Decimal(str(ctx["estimated_stress"]))

    # 1) Screen FIRST. Crisis -> never call the LLM.
    confidence = guardrail.screen(body.message)
    if confidence >= CRISIS_THRESHOLD:
        interaction = ChatInteraction(
            session_id=body.session_id,
            timestamp=utcnow(),
            user_message=body.message,
            ai_response=CRISIS_RESPONSE,
            stress_at_time=stress_at_time,
            safety_flag=True,
            technique_delivered=None,
        )
        db.add(interaction)
        await db.commit()
        await db.refresh(interaction)
        return ChatResponse(
            interaction_id=interaction.interaction_id,
            ai_response=CRISIS_RESPONSE,
            safety_flag=True,
            technique_delivered=None,
            stress_at_time=float(stress_at_time) if stress_at_time is not None else None,
        )

    # 2) Safe path: LLM with CBT fallback (never raises).
    ai_text, technique = await generate_reply(body.message, ctx)

    # 3) Persist and return.
    interaction = ChatInteraction(
        session_id=body.session_id,
        timestamp=utcnow(),
        user_message=body.message,
        ai_response=ai_text,
        stress_at_time=stress_at_time,
        safety_flag=False,
        technique_delivered=technique,
    )
    db.add(interaction)
    await db.commit()
    await db.refresh(interaction)
    return ChatResponse(
        interaction_id=interaction.interaction_id,
        ai_response=ai_text,
        safety_flag=False,
        technique_delivered=technique,
        stress_at_time=float(stress_at_time) if stress_at_time is not None else None,
    )


@router.get("/sessions/{session_id}/history", response_model=list[ChatHistoryItem])
async def chat_history(
    session_id: str,
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[ChatInteraction]:
    await get_owned_session(db, session_id, current.user_id)
    rows = (
        await db.execute(
            select(ChatInteraction)
            .where(ChatInteraction.session_id == session_id)
            .order_by(ChatInteraction.timestamp.asc())
        )
    ).scalars().all()
    return list(rows)
