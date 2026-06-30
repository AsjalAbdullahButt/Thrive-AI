# Database schema management

## Current approach: `create_all` (deliberate, FYP-scoped)

Thrive-AI provisions its MySQL schema with SQLAlchemy's
`Base.metadata.create_all`, driven by [`scripts/init_db.py`](scripts/init_db.py).
Importing `app.models` registers every table on `Base.metadata`, so running the
script ensures all tables exist:

```bash
python backend/scripts/init_db.py
```

`create_all` is **idempotent**: it issues `CREATE TABLE IF NOT EXISTS` per table,
creating only what's missing and leaving existing tables (and their data) intact.
Adding a new model (e.g. the Phase-5 `safety_events` table) and re-running the
script provisions it without touching the rest.

This is a **conscious decision for the project's scope**, not an oversight:

- The schema is small and stable, and the app is single-deployment.
- There is no need to coordinate destructive, ordered migrations across a team
  or multiple environments.
- It keeps the toolchain minimal (no migration runner, no version table),
  matching the project's minimal-dependency ethos.

### Known limitation

`create_all` only **creates missing tables**. It does **not** alter existing
tables — it will not add/drop columns, change types, or add constraints to a
table that already exists. For the FYP that's acceptable: schema changes during
development are applied to a fresh database (drop + re-create locally).

## How Alembic would slot in later

For a production, multi-environment deployment the natural upgrade is
[Alembic](https://alembic.sqlalchemy.org/) (SQLAlchemy's migration tool):

1. `pip install alembic` and `alembic init migrations`.
2. Point `target_metadata = app.models.Base.metadata` in `migrations/env.py` and
   set the URL from `settings.DATABASE_URL`.
3. Autogenerate the baseline from the current models:
   `alembic revision --autogenerate -m "baseline"`, then `alembic upgrade head`.
4. Replace the `init_db.py` call in deployment with `alembic upgrade head`.

Because the ORM models are already the single source of truth, this is a drop-in
later step — no model changes required.
