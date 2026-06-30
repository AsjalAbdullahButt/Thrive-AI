"""Chat: safety-screened, model-grounded wellness assistant with crisis guardrail.

The Random Forest decides the user's stress *context*; the LLM phrases the
support. Every turn is screened for crisis content BEFORE the LLM is ever called.
"""
from __future__ import annotations

from decimal import Decimal

from fastapi import APIRouter, Depends, Request
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from ..database import get_db
from ..deps import get_cache, get_guardrail, get_owned_session
from ..models import (
    ChatInteraction,
    PhysiologicalReading,
    SafetyEvent,
    Session,
    User,
)
from ..rate_limit import CHAT_LIMIT, limiter
from ..redis_client import CacheClient, stress_ctx_key
from ..schemas.chat import (
    ChatHistoryItem,
    ChatRequest,
    ChatResponse,
    ChatTurnRequest,
    ChatTurnResponse,
)
from ..security import get_current_user
from ..services.llm_service import generate_grounded_reply, generate_reply
from ..services.safety_guardrail import CRISIS_RESPONSE, CRISIS_THRESHOLD, SafetyGuardrail
from ..utils import utcnow

router = APIRouter(prefix="/chat", tags=["chat"])

# Length of the (encrypted) message excerpt stored in the crisis audit trail.
_EXCERPT_LEN = 500


async def _resolve_chat_session(
    db: AsyncSession, user_id: str, session_id: str | None
) -> Session:
    """Return a session to attach the chat to — never blocks chat.

    Order: the caller's own session (if valid) -> their most recent open session
    -> a freshly created one (pre_stress seeded from their latest reading).
    """
    if session_id:
        owned = (
            await db.execute(select(Session).where(Session.session_id == session_id))
        ).scalar_one_or_none()
        if owned is not None and owned.user_id == user_id:
            return owned

    open_session = (
        await db.execute(
            select(Session)
            .where(Session.user_id == user_id, Session.end_time.is_(None))
            .order_by(Session.start_time.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    if open_session is not None:
        return open_session

    latest = (
        await db.execute(
            select(PhysiologicalReading.estimated_stress)
            .join(Session, PhysiologicalReading.session_id == Session.session_id)
            .where(Session.user_id == user_id)
            .where(PhysiologicalReading.estimated_stress.is_not(None))
            .order_by(PhysiologicalReading.timestamp.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    session = Session(
        user_id=user_id,
        pre_stress=round(float(latest), 2) if latest is not None else 0.0,
    )
    db.add(session)
    await db.commit()
    await db.refresh(session)
    return session


async def _resolve_stress_state(
    cache: CacheClient, db: AsyncSession, user_id: str, session_id: str
) -> tuple[str, float]:
    """Resolve the user's current stress_state + confidence from the most recent
    model inference. Cached session context first; else derive from the latest
    stored reading; else 'unknown' (chat proceeds regardless)."""
    ctx = await cache.get_json(stress_ctx_key(session_id))
    if ctx and ctx.get("stress_state"):
        return str(ctx["stress_state"]), float(ctx.get("confidence") or 0.0)

    row = (
        await db.execute(
            select(PhysiologicalReading.estimated_stress)
            .join(Session, PhysiologicalReading.session_id == Session.session_id)
            .where(Session.user_id == user_id)
            .where(PhysiologicalReading.estimated_stress.is_not(None))
            .order_by(PhysiologicalReading.timestamp.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    if row is not None:
        est = float(row)
        # Stored readings keep P(stress) only (not the 3-class argmax), so we can
        # distinguish stressed vs not, but not calm vs amused -> default to calm.
        if est >= 0.5:
            return "stressed", round(est, 3)
        return "calm", round(1.0 - est, 3)

    return "unknown", 0.0


@router.post("", response_model=ChatTurnResponse)
@limiter.limit(CHAT_LIMIT)
async def chat(
    request: Request,
    body: ChatTurnRequest,
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
    guardrail: SafetyGuardrail = Depends(get_guardrail),
    cache: CacheClient = Depends(get_cache),
) -> ChatTurnResponse:
    """Model-grounded chat turn (master spec Phase 5).

    1) resolve the session (never blocks), 2) resolve the model's stress_state,
    3) SAFETY-SCREEN FIRST (crisis bypasses the LLM), 4) call the grounded LLM
    with a graceful fallback, 5) persist the interaction.
    """
    session = await _resolve_chat_session(db, current.user_id, body.session_id)
    stress_state, confidence = await _resolve_stress_state(
        cache, db, current.user_id, session.session_id
    )
    stress_at_time = (
        Decimal(str(confidence)) if stress_state == "stressed" else None
    )

    # 1) Screen FIRST. Crisis -> never call the LLM.
    crisis_conf = guardrail.screen(body.message)
    if crisis_conf >= CRISIS_THRESHOLD:
        interaction = ChatInteraction(
            session_id=session.session_id,
            timestamp=utcnow(),
            user_message=body.message,
            ai_response=CRISIS_RESPONSE,
            stress_at_time=stress_at_time,
            safety_flag=True,
            technique_delivered=None,
        )
        db.add(interaction)
        # Crisis audit trail: write in the SAME transaction (encrypted excerpt).
        db.add(
            SafetyEvent(
                user_id=current.user_id,
                session_id=session.session_id,
                crisis_confidence=Decimal(str(round(crisis_conf, 3))),
                message_excerpt=body.message[:_EXCERPT_LEN],
            )
        )
        await db.commit()
        return ChatTurnResponse(
            reply=CRISIS_RESPONSE,
            stress_state=stress_state,
            confidence=confidence,
            flagged=True,
            session_id=session.session_id,
        )

    # 2) Safe path: model-grounded LLM with templated fallback (never raises).
    #    Pass user_id + cache so the per-user daily LLM cost guard applies.
    reply, technique = await generate_grounded_reply(
        body.message, stress_state, confidence, user_id=current.user_id, cache=cache
    )

    # 3) Persist and return.
    interaction = ChatInteraction(
        session_id=session.session_id,
        timestamp=utcnow(),
        user_message=body.message,
        ai_response=reply,
        stress_at_time=stress_at_time,
        safety_flag=False,
        technique_delivered=technique,
    )
    db.add(interaction)
    await db.commit()
    return ChatTurnResponse(
        reply=reply,
        stress_state=stress_state,
        confidence=confidence,
        flagged=False,
        session_id=session.session_id,
    )


@router.post("/message", response_model=ChatResponse)
@limiter.limit(CHAT_LIMIT)
async def send_message(
    request: Request,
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
        # Crisis audit trail: write in the SAME transaction (encrypted excerpt).
        db.add(
            SafetyEvent(
                user_id=current.user_id,
                session_id=body.session_id,
                crisis_confidence=Decimal(str(round(confidence, 3))),
                message_excerpt=body.message[:_EXCERPT_LEN],
            )
        )
        await db.commit()
        await db.refresh(interaction)
        return ChatResponse(
            interaction_id=interaction.interaction_id,
            ai_response=CRISIS_RESPONSE,
            safety_flag=True,
            technique_delivered=None,
            stress_at_time=float(stress_at_time) if stress_at_time is not None else None,
        )

    # 2) Safe path: LLM with CBT fallback (never raises). user_id + cache thread
    #    through for the per-user daily LLM cost guard.
    ai_text, technique = await generate_reply(
        body.message, ctx, user_id=current.user_id, cache=cache
    )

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
