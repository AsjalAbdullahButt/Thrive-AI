from __future__ import annotations

from datetime import date, datetime

from pydantic import BaseModel


class LatestVitals(BaseModel):
    hr_value: float | None = None
    hrv_rmssd: float | None = None
    estimated_stress: float | None = None
    stress_category: str | None = None
    measured_at: datetime | None = None


class DailyStress(BaseModel):
    day: date
    avg_stress: float | None = None
    reading_count: int = 0


class DashboardOut(BaseModel):
    has_data: bool
    wellness_score: int | None = None  # 0-100; None when no data
    mood_tag: str | None = None
    insight: str
    latest_vitals: LatestVitals
    weekly_series: list[DailyStress]
