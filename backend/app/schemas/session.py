from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class SessionCreate(BaseModel):
    # Optional pre-session PSS questionnaire score (0-40).
    pss_pre_score: int | None = Field(default=None, ge=0, le=40)
    mood_tag: str | None = Field(default=None, max_length=30)


class SessionEndRequest(BaseModel):
    pss_post_score: int | None = Field(default=None, ge=0, le=40)


class SessionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    session_id: str
    user_id: str
    start_time: datetime
    end_time: datetime | None = None
    pre_stress: float
    post_stress: float | None = None
    pss_pre_score: int | None = None
    pss_post_score: int | None = None
    mood_tag: str | None = None


class SessionDetailOut(SessionOut):
    # Aggregate stats over the session's readings.
    reading_count: int = 0
    avg_stress: float | None = None
    stress_delta: float | None = None  # pre_stress - post_stress (>0 = improved)
