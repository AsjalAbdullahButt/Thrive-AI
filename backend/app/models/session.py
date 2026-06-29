"""`sessions` table — a wellness check-in with pre/post stress + mood."""
from __future__ import annotations

from datetime import datetime
from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import CHAR, TIMESTAMP, ForeignKey, Integer, Numeric, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..utils import new_uuid, utcnow
from .base import Base

if TYPE_CHECKING:
    from .chat_interaction import ChatInteraction
    from .physiological_reading import PhysiologicalReading
    from .user import User


class Session(Base):
    __tablename__ = "sessions"

    session_id: Mapped[str] = mapped_column(
        CHAR(36), primary_key=True, default=new_uuid
    )
    user_id: Mapped[str] = mapped_column(
        CHAR(36),
        ForeignKey("users.user_id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    start_time: Mapped[datetime] = mapped_column(
        TIMESTAMP, nullable=False, default=utcnow
    )
    end_time: Mapped[datetime | None] = mapped_column(TIMESTAMP, nullable=True)
    pre_stress: Mapped[Decimal] = mapped_column(Numeric(4, 2), nullable=False)
    post_stress: Mapped[Decimal | None] = mapped_column(Numeric(4, 2), nullable=True)
    pss_pre_score: Mapped[int | None] = mapped_column(Integer, nullable=True)
    pss_post_score: Mapped[int | None] = mapped_column(Integer, nullable=True)
    mood_tag: Mapped[str | None] = mapped_column(String(30), nullable=True)

    user: Mapped["User"] = relationship(back_populates="sessions")
    readings: Mapped[list["PhysiologicalReading"]] = relationship(
        back_populates="session", cascade="all, delete-orphan", passive_deletes=True
    )
    chats: Mapped[list["ChatInteraction"]] = relationship(
        back_populates="session", cascade="all, delete-orphan", passive_deletes=True
    )
