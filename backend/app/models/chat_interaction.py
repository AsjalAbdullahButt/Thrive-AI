"""`chat_interactions` table — one user/AI exchange with safety metadata."""
from __future__ import annotations

from datetime import datetime
from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import CHAR, TIMESTAMP, Boolean, ForeignKey, Numeric, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..services.crypto import EncryptedText
from ..utils import new_uuid, utcnow
from .base import Base

if TYPE_CHECKING:
    from .session import Session


class ChatInteraction(Base):
    __tablename__ = "chat_interactions"

    interaction_id: Mapped[str] = mapped_column(
        CHAR(36), primary_key=True, default=new_uuid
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
    # Encrypted at rest (flaw #8); columns remain TEXT, ciphertext on disk,
    # plaintext to the authenticated owner via the EncryptedText type decorator.
    user_message: Mapped[str] = mapped_column(EncryptedText, nullable=False)
    ai_response: Mapped[str] = mapped_column(EncryptedText, nullable=False)
    stress_at_time: Mapped[Decimal | None] = mapped_column(Numeric(4, 3), nullable=True)
    safety_flag: Mapped[bool] = mapped_column(
        Boolean, nullable=False, default=False, server_default="0"
    )
    technique_delivered: Mapped[str | None] = mapped_column(String(50), nullable=True)

    session: Mapped["Session"] = relationship(back_populates="chats")
