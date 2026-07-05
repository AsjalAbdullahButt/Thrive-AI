#!/usr/bin/env bash
# Container entrypoint (Phase 9): apply DB migrations, then start the app.
# Alembic reads DATABASE_URL from settings (same as the app), so a fresh DB is
# brought fully up to head before uvicorn serves traffic.
set -euo pipefail

echo "[entrypoint] applying database migrations (alembic upgrade head)…"
# The DB may accept connections slightly after the app container starts even
# with compose healthchecks, so retry a few times before giving up.
attempts=0
until alembic upgrade head; do
  attempts=$((attempts + 1))
  if [ "$attempts" -ge 10 ]; then
    echo "[entrypoint] migrations failed after $attempts attempts — aborting." >&2
    exit 1
  fi
  echo "[entrypoint] migration attempt $attempts failed; retrying in 3s…"
  sleep 3
done

echo "[entrypoint] migrations applied. Starting: $*"
exec "$@"
