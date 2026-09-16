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
from ..observability import inc
from ..rate_limit import CHAT_LIMIT, limiter
from ..redis_client import CacheClient, stress_ctx_key
from ..schemas.chat import (
    ChatHistoryItem,
    ChatTurnRequest,
    ChatTurnResponse,
)
from ..security import get_current_user
from ..services.llm_service import generate_grounded_reply
from ..services.safety_guardrail import CRISIS_RESPONSE, CRISIS_THRESHOLD, SafetyGuardrail
from ..utils import utcnow

router = APIRouter(prefix="/chat", tags=["chat"])

# Length of the (encrypted) message excerpt stored in the crisis audit trail.
_EXCERPT_LEN = 500

# How many prior turns (user+assistant pairs) to include as LLM context, so a
# conversation stays coherent instead of being single-shot. Kept small to bound
# prompt size/cost on Groq's free tier.
_HISTORY_TURNS = 6


async def _fetch_recent_history(
    db: AsyncSession, session_id: str
) -> list[dict[str, str]]:
    """Return the last `_HISTORY_TURNS` non-crisis turns for `session_id` as
    chronological {"role", "content"} messages, ready to prepend to the LLM
    call. Crisis turns are excluded — that reply is a fixed safety script, not
    something the model should imitate or build on."""
    rows = (
        (
            await db.execute(
                select(ChatInteraction)
                .where(ChatInteraction.session_id == session_id)
                .where(ChatInteraction.safety_flag.is_(False))
                .order_by(ChatInteraction.timestamp.desc())
                .limit(_HISTORY_TURNS)
            )
        )
        .scalars()
        .all()
    )
    messages: list[dict[str, str]] = []
    for row in reversed(rows):
        messages.append({"role": "user", "content": row.user_message})
        messages.append({"role": "assistant", "content": row.ai_response})
    return messages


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


async def _process_turn(
    *,
    db: AsyncSession,
    guardrail: SafetyGuardrail,
    cache: CacheClient,
    user_id: str,
    session: Session,
    message: str,
    stress_state: str,
    confidence: float,
) -> tuple[str, bool]:
    """The ONE chat pipeline — the single place crisis handling lives.

    Screen FIRST (crisis bypasses the LLM). On crisis, persist the interaction
    AND a SafetyEvent audit row in the SAME transaction (encrypted excerpt via
    the model's TypeDecorator). Otherwise call the grounded LLM (graceful
    fallback, never raises) and persist. Returns (reply, flagged).
    """
    stress_at_time = Decimal(str(confidence)) if stress_state == "stressed" else None

    crisis_conf = guardrail.screen(message)
    if crisis_conf >= CRISIS_THRESHOLD:
        db.add(
            ChatInteraction(
                session_id=session.session_id,
                timestamp=utcnow(),
                user_message=message,
                ai_response=CRISIS_RESPONSE,
                stress_at_time=stress_at_time,
                safety_flag=True,
                technique_delivered=None,
            )
        )
        db.add(
            SafetyEvent(
                user_id=user_id,
                session_id=session.session_id,
                crisis_confidence=Decimal(str(round(crisis_conf, 3))),
                message_excerpt=message[:_EXCERPT_LEN],
            )
        )
        await db.commit()
        inc("thrive_crisis_events_total")
        return CRISIS_RESPONSE, True

    # Safe path: model-grounded LLM with templated fallback (never raises).
    # user_id + cache thread through for the per-user daily LLM cost guard;
    # history gives the provider prior turns so replies stay coherent.
    history = await _fetch_recent_history(db, session.session_id)
    reply, technique = await generate_grounded_reply(
        message, stress_state, confidence, user_id=user_id, cache=cache, history=history
    )
    db.add(
        ChatInteraction(
            session_id=session.session_id,
            timestamp=utcnow(),
            user_message=message,
            ai_response=reply,
            stress_at_time=stress_at_time,
            safety_flag=False,
            technique_delivered=technique,
        )
    )
    await db.commit()
    return reply, False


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
    """Model-grounded chat turn (master spec Phase 5), the single chat contract.

    1) resolve the session (never blocks), 2) resolve the model's stress_state,
    3) run the shared pipeline (`_process_turn`): safety-screen FIRST, grounded
    LLM with graceful fallback, persist.
    """
    session = await _resolve_chat_session(db, current.user_id, body.session_id)
    stress_state, confidence = await _resolve_stress_state(
        cache, db, current.user_id, session.session_id
    )
    reply, flagged = await _process_turn(
        db=db,
        guardrail=guardrail,
        cache=cache,
        user_id=current.user_id,
        session=session,
        message=body.message,
        stress_state=stress_state,
        confidence=confidence,
    )
    return ChatTurnResponse(
        reply=reply,
        stress_state=stress_state,
        confidence=confidence,
        flagged=flagged,
        session_id=session.session_id,
    )


@router.get("/sessions/{session_id}/history", response_model=list[ChatHistoryItem])
async def chat_history(
    session_id: str,
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[ChatInteraction]:
    await get_owned_session(db, session_id, current.user_id)
    rows = (
        (
            await db.execute(
                select(ChatInteraction)
                .where(ChatInteraction.session_id == session_id)
                .order_by(ChatInteraction.timestamp.asc())
            )
        )
        .scalars()
        .all()
    )
    return list(rows)
