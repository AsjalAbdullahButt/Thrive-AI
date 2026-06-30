"""Physiological: run the model + persist a reading, and list readings."""
from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from ..database import get_db
from ..deps import get_cache, get_ml, get_owned_session
from ..models import PhysiologicalReading, User
from ..rate_limit import ESTIMATE_LIMIT, limiter
from ..redis_client import STRESS_CTX_TTL_SECONDS, CacheClient, stress_ctx_key
from ..schemas.physiological import EstimateRequest, EstimateResponse, ReadingOut
from ..security import get_current_user
from ..services.ml_service import MLService
from ..utils import utcnow

router = APIRouter(prefix="/physiological", tags=["physiological"])


@router.get("/feature-contract")
async def feature_contract(ml: MLService = Depends(get_ml)) -> dict:
    """Expose the model's resolved feature order so clients/tests stay in sync."""
    return {
        "features": ml.features,
        "classes": [ml.label_map[c] for c in ml.classes_],
        "stress_class": ml.label_map[ml.stress_class],
    }


@router.post("/estimate", response_model=EstimateResponse)
@limiter.limit(ESTIMATE_LIMIT)
async def estimate(
    request: Request,
    body: EstimateRequest,
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
    ml: MLService = Depends(get_ml),
    cache: CacheClient = Depends(get_cache),
) -> EstimateResponse:
    # Ownership: the session must belong to the caller.
    await get_owned_session(db, body.session_id, current.user_id)

    # FYP-2: raw-signal ingestion would compute these features from BVP/EDA
    # windows server-side here. Working path = the provided feature vector.
    try:
        result = ml.predict(body.features)
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail=str(e)
        )

    # Derive HRV fields from the feature vector if not explicitly provided.
    hrv_rmssd = body.hrv_rmssd if body.hrv_rmssd is not None else body.features.get("rmssd")
    hrv_sdnn = body.hrv_sdnn if body.hrv_sdnn is not None else body.features.get("sdnn")

    reading = PhysiologicalReading(
        session_id=body.session_id,
        timestamp=utcnow(),
        hr_value=round(body.hr_value, 2),
        gsr_value=round(body.gsr_value, 4),
        hrv_rmssd=round(hrv_rmssd, 3) if hrv_rmssd is not None else None,
        hrv_sdnn=round(hrv_sdnn, 3) if hrv_sdnn is not None else None,
        estimated_stress=result["estimated_stress"],
        stress_category=result["stress_category"],
    )
    db.add(reading)
    await db.commit()
    await db.refresh(reading)

    # Update the session's live stress context (TTL 4h) for the chat assistant.
    await cache.set_json(
        stress_ctx_key(body.session_id),
        {
            "estimated_stress": result["estimated_stress"],
            "stress_category": result["stress_category"],
            "probabilities": result["probabilities"],
            "stress_state": result["stress_state"],
            "confidence": result["confidence"],
            "hr_value": float(reading.hr_value),
            "measured_at": reading.timestamp.isoformat(),
        },
        STRESS_CTX_TTL_SECONDS,
    )

    return EstimateResponse(reading_id=reading.reading_id, **result)


@router.get("/sessions/{session_id}/readings", response_model=list[ReadingOut])
async def session_readings(
    session_id: str,
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[PhysiologicalReading]:
    await get_owned_session(db, session_id, current.user_id)
    rows = (
        await db.execute(
            select(PhysiologicalReading)
            .where(PhysiologicalReading.session_id == session_id)
            .order_by(PhysiologicalReading.timestamp.asc())
        )
    ).scalars().all()
    return list(rows)
