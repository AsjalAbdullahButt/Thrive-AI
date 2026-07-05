"""Physiological: run the model + persist a reading, and list readings."""

from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from ..config import get_settings
from ..database import get_db
from ..deps import get_cache, get_ml, get_owned_session
from ..models import PhysiologicalReading, User
from ..rate_limit import ESTIMATE_LIMIT, limiter
from ..redis_client import (
    CALIB_BUFFER_TTL_SECONDS,
    STRESS_CTX_TTL_SECONDS,
    CacheClient,
    calib_buffer_key,
    stress_ctx_key,
)
from ..schemas.physiological import EstimateRequest, EstimateResponse, ReadingOut
from ..security import get_current_user
from ..services.ml_service import MLService, compute_baseline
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

    settings = get_settings()

    # Per-user calibration (Phase 2, off by default): z-score the incoming
    # features against the user's own rolling baseline before scaling. The
    # baseline is the mean/std of their last CALIBRATION_WINDOW feature windows,
    # kept in the cache. Below MIN_CALIBRATION_READINGS we fall back to the
    # honest cold-start estimate.
    baseline = None
    buf_key = calib_buffer_key(current.user_id)
    buffer: list[dict] = []
    if settings.PER_USER_CALIBRATION:
        buffer = (await cache.get_json(buf_key)) or []
        baseline = compute_baseline(
            buffer, ml.features, settings.MIN_CALIBRATION_READINGS
        )

    # FYP-2: raw-signal ingestion would compute these features from BVP/EDA
    # windows server-side here. Working path = the provided feature vector.
    try:
        result = ml.predict(body.features, baseline=baseline)
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail=str(e)
        ) from e

    # Append this window to the rolling baseline buffer (only the contract
    # features; never HR/GSR raw or PII), capped to CALIBRATION_WINDOW.
    if settings.PER_USER_CALIBRATION:
        buffer.append({f: float(body.features[f]) for f in ml.features})
        buffer = buffer[-settings.CALIBRATION_WINDOW :]
        await cache.set_json(buf_key, buffer, CALIB_BUFFER_TTL_SECONDS)

    # Derive HRV fields from the feature vector if not explicitly provided.
    hrv_rmssd = (
        body.hrv_rmssd if body.hrv_rmssd is not None else body.features.get("rmssd")
    )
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
        (
            await db.execute(
                select(PhysiologicalReading)
                .where(PhysiologicalReading.session_id == session_id)
                .order_by(PhysiologicalReading.timestamp.asc())
            )
        )
        .scalars()
        .all()
    )
    return list(rows)
