"""Create all database tables. Idempotent: create_all skips existing tables.

Run from anywhere:  python backend/scripts/init_db.py
"""
from __future__ import annotations

import asyncio
import sys
from pathlib import Path

# Make the backend/ root importable regardless of the current directory.
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.database import engine  # noqa: E402
from app.models import Base  # noqa: E402  (importing registers all tables)


async def main() -> None:
    # Importing app.models above registers EVERY table on Base.metadata —
    # including the Phase-5 `safety_events` crisis-audit table — so create_all
    # provisions it automatically. Idempotent: existing tables are left intact.
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    print("Tables ensured:", ", ".join(sorted(Base.metadata.tables.keys())))
    await engine.dispose()


if __name__ == "__main__":
    asyncio.run(main())
