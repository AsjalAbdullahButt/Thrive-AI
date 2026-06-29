"""Small shared helpers used across the app."""
from __future__ import annotations

import uuid
from datetime import datetime, timezone


def utcnow() -> datetime:
    """Return the current UTC time as a naive datetime.

    MySQL TIMESTAMP/DATETIME columns store naive values; we standardise on UTC
    everywhere so all timestamps are comparable regardless of server timezone.
    """
    return datetime.now(timezone.utc).replace(tzinfo=None)


def new_uuid() -> str:
    """Application-generated UUID4 string for CHAR(36) primary keys."""
    return str(uuid.uuid4())
