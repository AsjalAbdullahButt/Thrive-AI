"""Dashboard: one aggregated payload computed from the user's real readings."""

from __future__ import annotations

from datetime import timedelta

from fastapi import APIRouter, Depends
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from ..database import get_db
from ..models import PhysiologicalReading, Session, User
from ..schemas.dashboard import DailyStress, DashboardOut, LatestVitals
from ..security import get_current_user
from ..services.insights import build_insight, mood_tag_for, wellness_score_for
from ..utils import utcnow

router = APIRouter(tags=["dashboard"])


@router.get("/dashboard", response_model=DashboardOut)
async def dashboard(
    current: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> DashboardOut:
    uid = current.user_id

    # --- Latest reading (drives the vitals cards + current mood) ---------------
    latest = (
        await db.execute(
            select(PhysiologicalReading)
            .join(Session, PhysiologicalReading.session_id == Session.session_id)
            .where(Session.user_id == uid)
            .order_by(PhysiologicalReading.timestamp.desc())
            .limit(1)
        )
    ).scalar_one_or_none()

    if latest is None:
        # Explicit empty state — never invent numbers.
        return DashboardOut(
            has_data=False,
            wellness_score=None,
            mood_tag=None,
            insight=build_insight([], None),
            latest_vitals=LatestVitals(),
            weekly_series=_empty_week(),
        )

    latest_vitals = LatestVitals(
        hr_value=float(latest.hr_value) if latest.hr_value is not None else None,
        hrv_rmssd=float(latest.hrv_rmssd) if latest.hrv_rmssd is not None else None,
        estimated_stress=(
            float(latest.estimated_stress)
            if latest.estimated_stress is not None
            else None
        ),
        stress_category=latest.stress_category,
        measured_at=latest.timestamp,
    )

    # --- 7-day per-day average stress (bar chart) ------------------------------
    today = utcnow().date()
    start = today - timedelta(days=6)
    day_col = func.date(PhysiologicalReading.timestamp).label("day")
    rows = (
        await db.execute(
            select(
                day_col,
                func.avg(PhysiologicalReading.estimated_stress),
                func.count(PhysiologicalReading.reading_id),
            )
            .join(Session, PhysiologicalReading.session_id == Session.session_id)
            .where(Session.user_id == uid)
            .where(func.date(PhysiologicalReading.timestamp) >= start)
            .group_by(day_col)
            .order_by(day_col)
        )
    ).all()

    by_day: dict = {}
    for day, avg, count in rows:
        # func.date may return a date or an ISO string depending on the driver.
        key = day if hasattr(day, "isoformat") else day
        by_day[str(key)] = (
            round(float(avg), 3) if avg is not None else None,
            int(count),
        )

    weekly_series: list[DailyStress] = []
    weekly_avgs_present: list[float] = []
    for i in range(7):
        d = start + timedelta(days=i)
        avg, count = by_day.get(str(d), (None, 0))
        if avg is not None:
            weekly_avgs_present.append(avg)
        weekly_series.append(DailyStress(day=d, avg_stress=avg, reading_count=count))

    # --- Wellness score + mood + insight --------------------------------------
    recent_avg = (
        sum(weekly_avgs_present) / len(weekly_avgs_present)
        if weekly_avgs_present
        else latest_vitals.estimated_stress
    )
    wellness = wellness_score_for(recent_avg)
    mood = mood_tag_for(latest_vitals.estimated_stress)
    insight = build_insight(weekly_avgs_present, latest_vitals.stress_category)

    return DashboardOut(
        has_data=True,
        wellness_score=wellness,
        mood_tag=mood,
        insight=insight,
        latest_vitals=latest_vitals,
        weekly_series=weekly_series,
    )


def _empty_week() -> list[DailyStress]:
    today = utcnow().date()
    start = today - timedelta(days=6)
    return [
        DailyStress(day=start + timedelta(days=i), avg_stress=None, reading_count=0)
        for i in range(7)
    ]
