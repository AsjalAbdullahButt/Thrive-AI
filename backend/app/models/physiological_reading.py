"""`physiological_readings` table — one HR/GSR sample + model stress estimate."""
from __future__ import annotations

from datetime import datetime
from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import CHAR, TIMESTAMP, ForeignKey, Numeric, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..utils import new_uuid, utcnow
from .base import Base

if TYPE_CHECKING:
    from .session import Session


class PhysiologicalReading(Base):
    __tablename__ = "physiological_readings"

    reading_id: Mapped[str] = mapped_column(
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
    hr_value: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    gsr_value: Mapped[Decimal] = mapped_column(Numeric(8, 4), nullable=False)
    hrv_rmssd: Mapped[Decimal | None] = mapped_column(Numeric(6, 3), nullable=True)
    hrv_sdnn: Mapped[Decimal | None] = mapped_column(Numeric(6, 3), nullable=True)
    estimated_stress: Mapped[Decimal | None] = mapped_column(
        Numeric(4, 3), nullable=True
    )
    stress_category: Mapped[str | None] = mapped_column(String(10), nullable=True)

    session: Mapped["Session"] = relationship(back_populates="readings")
