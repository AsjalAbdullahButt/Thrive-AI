"""Session lifecycle: start, end, list, detail. All ownership-enforced."""

from __future__ import annotations

from decimal import Decimal

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from ..database import get_db
from ..deps import get_owned_session
from ..models import PhysiologicalReading, Session, User
from ..schemas.session import (
    SessionCreate,
    SessionDetailOut,
    SessionEndRequest,
    SessionOut,
)
from ..security import get_current_user
from ..services.insights import mood_tag_for
from ..utils import utcnow

router = APIRouter(prefix="/sessions", tags=["sessions"])


async def _latest_user_stress(db: AsyncSession, user_id: str) -> float | None:
    val = (
        await db.execute(
            select(PhysiologicalReading.estimated_stress)
            .join(Session, PhysiologicalReading.session_id == Session.session_id)
            .where(Session.user_id == user_id)
            .where(PhysiologicalReading.estimated_stress.is_not(None))
            .order_by(PhysiologicalReading.timestamp.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    return float(val) if val is not None else None


async def _session_aggregates(
    db: AsyncSession, session_id: str
) -> tuple[int, float | None]:
    row = (
        await db.execute(
            select(
                func.count(PhysiologicalReading.reading_id),
                func.avg(PhysiologicalReading.estimated_stress),
            ).where(PhysiologicalReading.session_id == session_id)
        )
    ).one()
    count, avg = row
    return int(count), (float(avg) if avg is not None else None)


@router.post("", response_model=SessionOut, status_code=201)
async def start_session(
    body: SessionCreate | None = None,
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Session:
    # pre_stress from the most recent estimate available; 0.0 if the user has none.
    pre = await _latest_user_stress(db, current.user_id)
    session = Session(
        user_id=current.user_id,
        pre_stress=round(pre, 2) if pre is not None else 0.0,
        pss_pre_score=body.pss_pre_score if body else None,
        mood_tag=(body.mood_tag if body and body.mood_tag else mood_tag_for(pre)),
    )
    db.add(session)
    await db.commit()
    await db.refresh(session)
    return session


@router.get("", response_model=list[SessionOut])
async def list_sessions(
    limit: int = Query(20, ge=1, le=100),
    offset: int = Query(0, ge=0),
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[Session]:
    rows = (
        (
            await db.execute(
                select(Session)
                .where(Session.user_id == current.user_id)
                .order_by(Session.start_time.desc())
                .limit(limit)
                .offset(offset)
            )
        )
        .scalars()
        .all()
    )
    return list(rows)


@router.get("/{session_id}", response_model=SessionDetailOut)
async def get_session(
    session_id: str,
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SessionDetailOut:
    session = await get_owned_session(db, session_id, current.user_id)
    count, avg = await _session_aggregates(db, session_id)
    delta = None
    if session.post_stress is not None:
        delta = round(float(session.pre_stress) - float(session.post_stress), 3)
    out = SessionDetailOut.model_validate(session)
    out.reading_count = count
    out.avg_stress = round(avg, 3) if avg is not None else None
    out.stress_delta = delta
    return out


@router.patch("/{session_id}/end", response_model=SessionDetailOut)
async def end_session(
    session_id: str,
    body: SessionEndRequest | None = None,
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> SessionDetailOut:
    session = await get_owned_session(db, session_id, current.user_id)

    count, avg = await _session_aggregates(db, session_id)
    # post_stress from this session's latest reading; fall back to its average,
    # then to pre_stress if the session had no readings at all.
    latest_in_session = (
        await db.execute(
            select(PhysiologicalReading.estimated_stress)
            .where(PhysiologicalReading.session_id == session_id)
            .where(PhysiologicalReading.estimated_stress.is_not(None))
            .order_by(PhysiologicalReading.timestamp.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    if latest_in_session is not None:
        post = float(latest_in_session)
    elif avg is not None:
        post = avg
    else:
        post = float(session.pre_stress)

    session.end_time = utcnow()
    session.post_stress = Decimal(str(round(post, 2)))
    session.mood_tag = mood_tag_for(post)
    if body and body.pss_post_score is not None:
        session.pss_post_score = body.pss_post_score
    await db.commit()
    await db.refresh(session)

    out = SessionDetailOut.model_validate(session)
    out.reading_count = count
    out.avg_stress = round(avg, 3) if avg is not None else None
    out.stress_delta = round(float(session.pre_stress) - post, 3)
    return out
