"""`safety_events` table — crisis audit trail (master spec Phase 5, flaw #6).

One row per chat turn that trips the guardrail (safety_flag=True), written in the
SAME transaction as the ChatInteraction. The message excerpt is encrypted at rest
(reuses the Phase 4 EncryptedText type); confidence/timestamps stay queryable.
This is the escalation/audit hook surfaced by GET /admin/safety-events.
"""
from __future__ import annotations

from datetime import datetime
from decimal import Decimal

from sqlalchemy import CHAR, TIMESTAMP, ForeignKey, Numeric
from sqlalchemy.orm import Mapped, mapped_column

from ..services.crypto import EncryptedText
from ..utils import new_uuid, utcnow
from .base import Base


class SafetyEvent(Base):
    __tablename__ = "safety_events"

    event_id: Mapped[str] = mapped_column(
        CHAR(36), primary_key=True, default=new_uuid
    )
    user_id: Mapped[str] = mapped_column(
        CHAR(36),
        ForeignKey("users.user_id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    session_id: Mapped[str] = mapped_column(
        CHAR(36),
        ForeignKey("sessions.session_id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    timestamp: Mapped[datetime] = mapped_column(
        TIMESTAMP, nullable=False, default=utcnow
    )
    crisis_confidence: Mapped[Decimal] = mapped_column(Numeric(4, 3), nullable=False)
    # Encrypted at rest — same key/type as chat content.
    message_excerpt: Mapped[str] = mapped_column(EncryptedText, nullable=False)
