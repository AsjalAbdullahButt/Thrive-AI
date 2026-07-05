"""Declarative base for all ORM models. InnoDB + utf8mb4 by default."""

from __future__ import annotations

from sqlalchemy.orm import DeclarativeBase


class Base(DeclarativeBase):
    # Applied to every table created from this Base.
    __table_args__ = {"mysql_engine": "InnoDB", "mysql_charset": "utf8mb4"}
