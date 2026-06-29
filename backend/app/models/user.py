"""`users` table — accounts. Passwords stored as salted bcrypt hashes only."""
from __future__ import annotations

from datetime import date, datetime
from typing import TYPE_CHECKING

from sqlalchemy import CHAR, TIMESTAMP, Date, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..utils import new_uuid, utcnow
from .base import Base

if TYPE_CHECKING:
    from .session import Session


class User(Base):
    __tablename__ = "users"

    user_id: Mapped[str] = mapped_column(CHAR(36), primary_key=True, default=new_uuid)
    name: Mapped[str] = mapped_column(String(100), nullable=False)
    email: Mapped[str] = mapped_column(String(150), nullable=False, unique=True)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    date_of_birth: Mapped[date | None] = mapped_column(Date, nullable=True)
    gender: Mapped[str | None] = mapped_column(String(20), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        TIMESTAMP, nullable=False, default=utcnow
    )
    last_login: Mapped[datetime | None] = mapped_column(TIMESTAMP, nullable=True)

    sessions: Mapped[list["Session"]] = relationship(
        back_populates="user", cascade="all, delete-orphan", passive_deletes=True
    )
