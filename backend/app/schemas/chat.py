from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


# ── Model-grounded chat (master spec Phase 5) — the single chat contract ────
class ChatTurnRequest(BaseModel):
    """A chat turn. session_id is optional — the server resolves/creates one so
    chat is never blocked (the project uses UUID string session ids)."""

    # ~2k chars: enough for a long chat turn, bounded at the schema level (in
    # addition to the 1 MB body-size middleware) to cap LLM cost + abuse.
    message: str = Field(min_length=1, max_length=2000)
    session_id: str | None = Field(default=None, max_length=64)


class ChatTurnResponse(BaseModel):
    reply: str
    stress_state: str
    confidence: float
    flagged: bool
    # Returned so the client can keep the conversation on one session.
    session_id: str


class ChatHistoryItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    interaction_id: str
    timestamp: datetime
    user_message: str
    ai_response: str
    stress_at_time: float | None = None
    safety_flag: bool
    technique_delivered: str | None = None
