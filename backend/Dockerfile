# syntax=docker/dockerfile:1
# Multi-stage build for the Thrive-AI backend (Phase 9).
# Build context is the REPO ROOT (the app needs ../ml/models/model.joblib).
#
#   docker build -f backend/Dockerfile -t thrive-backend .

# ── Stage 1: build a clean virtualenv with only runtime deps ──────────────────
FROM python:3.12-slim AS builder

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

COPY backend/requirements.txt /tmp/requirements.txt
RUN pip install -r /tmp/requirements.txt

# ── Stage 2: slim runtime image, non-root ─────────────────────────────────────
FROM python:3.12-slim AS runtime

# curl is used by the container HEALTHCHECK only.
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*

# Non-root user.
RUN useradd --create-home --uid 10001 appuser

COPY --from=builder /opt/venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    MODEL_PATH=/ml/models/model.joblib

WORKDIR /app
# App code + the read-only model artifact (resolved via the absolute MODEL_PATH).
COPY backend/ /app/
COPY ml/models/ /ml/models/
COPY backend/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh && chown -R appuser:appuser /app /ml

USER appuser
EXPOSE 8000

# Readiness = the ML model is loaded (matches /ready's semantics).
HEALTHCHECK --interval=15s --timeout=3s --start-period=30s --retries=5 \
    CMD curl -fsS http://localhost:8000/ready || exit 1

ENTRYPOINT ["/entrypoint.sh"]
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
