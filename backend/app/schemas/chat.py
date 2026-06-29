from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class ChatRequest(BaseModel):
    session_id: str
    message: str = Field(min_length=1)


class ChatResponse(BaseModel):
    interaction_id: str
    ai_response: str
    safety_flag: bool
    technique_delivered: str | None = None
    stress_at_time: float | None = None


class ChatHistoryItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    interaction_id: str
    timestamp: datetime
    user_message: str
    ai_response: str
    stress_at_time: float | None = None
    safety_flag: bool
    technique_delivered: str | None = None
