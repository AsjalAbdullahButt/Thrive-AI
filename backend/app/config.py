"""Application settings, read from environment / .env via pydantic-settings."""

from __future__ import annotations

from functools import lru_cache
from pathlib import Path

from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

# backend/ root (parent of the app/ package). Used to resolve the .env file and
# the relative MODEL_PATH so the app runs regardless of the current directory.
BACKEND_DIR = Path(__file__).resolve().parents[1]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=str(BACKEND_DIR / ".env"),
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    # Error tracking (optional). When set AND sentry-sdk is installed, unhandled
    # exceptions are reported to Sentry. Empty => no-op (the app runs fine).
    SENTRY_DSN: str = ""

    # Deployment environment: "dev" (default) or "prod". In prod the app refuses
    # to boot with dev-only CORS origins; transport is assumed HTTPS (terminate
    # TLS at the proxy — documented, not enforced here).
    ENV: str = "dev"

    # Database (MySQL, async)
    DATABASE_URL: str

    # Redis. In DEV it's optional — the app degrades to an in-process cache and
    # per-process rate limits if it's unreachable. In PROD it is REQUIRED and a
    # reachable instance is enforced at startup (see main.require_durable_state):
    # the JWT-revocation denylist and rate-limit counters must be durable across
    # workers and restarts, so the app refuses to boot if Redis is down.
    REDIS_URL: str = "redis://localhost:6379/0"

    # JWT auth. JWT_SECRET is validated below: it must be set, not the placeholder,
    # and at least 32 chars — the app refuses to boot insecurely (flaw #7).
    JWT_SECRET: str
    JWT_ALG: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60

    # Google Sign-In (no Firebase). This is the **Web** OAuth client ID; the
    # Flutter app requests an ID token whose audience is this id, and we verify
    # the token against it server-side. Empty => /auth/google returns 503.
    GOOGLE_WEB_CLIENT_ID: str = ""

    # LLM provider (optional — chat falls back to local CBT scripts)
    LLM_PROVIDER: str = "groq"
    GROQ_API_KEY: str = ""
    # openai/gpt-oss-120b: Groq's current flagship general-purpose model
    # (llama-3.3-70b-versatile was retired from Groq's lineup). It's a
    # reasoning model — llm_service.py passes reasoning_effort="low" so its
    # hidden reasoning tokens don't crowd out the actual reply.
    LLM_MODEL: str = "openai/gpt-oss-120b"
    # Per-user daily cap on LLM provider calls (flaw #11). Beyond this the chat
    # returns the CBT fallback instead of calling the provider — bounds cost.
    # Counter lives in the existing CacheClient (Redis or in-process). <=0
    # disables. Verified against the live API: Groq's free tier caps
    # openai/gpt-oss-120b at 1,000 requests/day and 8,000 tokens/minute per
    # API key (shared across ALL users of this deployment, not per-user) —
    # 100/user/day is still a sane per-user ceiling to keep a
    # single heavy user from exhausting the shared daily budget.
    LLM_DAILY_CAP: int = 100

    # Safety guardrail: "heuristic" (default) or "distilbert" (future slot)
    SAFETY_MODE: str = "heuristic"

    # Per-user calibration (Phase 2). When ON, /physiological/estimate z-scores
    # incoming features against the user's own rolling baseline (mean/std of
    # their last readings) before scaling — the personalization the model was
    # trained with. OFF by default (dev): every estimate uses the cold-start
    # StandardScaler path. Needs >= MIN_CALIBRATION_READINGS windows before it
    # engages; below that a user still gets the honest cold-start estimate.
    PER_USER_CALIBRATION: bool = False
    MIN_CALIBRATION_READINGS: int = 20
    # How many recent feature windows to keep per user for the rolling baseline.
    CALIBRATION_WINDOW: int = 50

    # Symmetric key (base64 Fernet) used to encrypt chat content at rest (flaw
    # #8). Validated below: a provided key must be a valid Fernet key; if absent
    # we auto-generate an EPHEMERAL one in dev (and warn) but REQUIRE it in prod.
    CHAT_ENCRYPTION_KEY: str = ""

    # Admin API key guarding the crisis-audit route (GET /admin/safety-events).
    # Empty by default => the route returns 404 and is invisible (flaw #6).
    ADMIN_API_KEY: str = ""

    # Password-reset email delivery. "console" (default, dev) logs the OTP
    # instead of sending mail — the app refuses to boot with this in prod
    # (validated below), since a real user could never retrieve their code.
    # "resend" sends via the Resend HTTP API.
    EMAIL_PROVIDER: str = "console"
    RESEND_API_KEY: str = ""
    # Verified sender, e.g. "Thrive AI <noreply@yourdomain.com>".
    EMAIL_FROM: str = ""

    # Map the model's raw class labels -> the semantic stress_state the chat
    # layer consumes. The label semantics {0: baseline, 1: stress, 2: amusement}
    # are validated against the trained artifact by backend/tests/
    # test_model_contract.py (not confirmed by hand). Exposed as config so the
    # semantic mapping can be corrected without code changes (master spec 7.1).
    STRESS_STATE_MAP: str = (
        '{"baseline": "calm", "stress": "stressed", "amusement": "amused"}'
    )

    @property
    def stress_state_map(self) -> dict[str, str]:
        import json

        try:
            raw = json.loads(self.STRESS_STATE_MAP)
            return {str(k).lower(): str(v) for k, v in raw.items()}
        except (ValueError, TypeError):
            return {"baseline": "calm", "stress": "stressed", "amusement": "amused"}

    # CORS (comma-separated origins for the Flutter dev app)
    CORS_ORIGINS: str = "http://localhost,http://127.0.0.1,http://10.0.2.2"

    # Path to the canonical, self-describing ML bundle (model + scaler + features)
    MODEL_PATH: str = "../ml/models/model.joblib"

    @property
    def cors_origins_list(self) -> list[str]:
        return [o.strip() for o in self.CORS_ORIGINS.split(",") if o.strip()]

    @property
    def model_path_resolved(self) -> Path:
        p = Path(self.MODEL_PATH)
        return p if p.is_absolute() else (BACKEND_DIR / p).resolve()

    # ── Startup-safety validators (flaw #7) ────────────────────────────────
    @field_validator("ENV")
    @classmethod
    def _validate_env(cls, v: str) -> str:
        val = (v or "dev").strip().lower()
        if val not in {"dev", "prod"}:
            raise ValueError("ENV must be 'dev' or 'prod'.")
        return val

    @field_validator("JWT_SECRET")
    @classmethod
    def _validate_jwt_secret(cls, v: str) -> str:
        """Refuse to boot with a missing, placeholder, or weak signing key."""
        secret = (v or "").strip()
        if not secret:
            raise ValueError(
                "JWT_SECRET must be set. Generate one with: "
                'python -c "import secrets; print(secrets.token_hex(32))"'
            )
        if secret.upper() == "CHANGE_ME":
            raise ValueError(
                "JWT_SECRET is still the placeholder 'CHANGE_ME'. Generate one with: "
                'python -c "import secrets; print(secrets.token_hex(32))"'
            )
        if len(secret) < 32:
            raise ValueError(
                f"JWT_SECRET must be at least 32 characters (got {len(secret)})."
            )
        return v

    @model_validator(mode="after")
    def _validate_prod(self) -> Settings:
        """In prod, reject dev-only CORS origins. JWT_SECRET strength is already
        enforced above; HTTPS transport is assumed (documented, not enforced)."""
        if self.ENV == "prod":
            dev_markers = ("localhost", "127.0.0.1", "10.0.2.2")
            insecure = [
                o for o in self.cors_origins_list if any(m in o for m in dev_markers)
            ]
            if insecure:
                raise ValueError(
                    "In prod, CORS_ORIGINS must not include dev origins "
                    f"{insecure}. Set explicit production origins."
                )
        return self

    @model_validator(mode="after")
    def _validate_chat_encryption_key(self) -> Settings:
        """Validate (or, in dev, auto-generate) the chat-at-rest Fernet key."""
        import logging

        from cryptography.fernet import Fernet

        key = (self.CHAT_ENCRYPTION_KEY or "").strip()
        if not key:
            if self.ENV == "prod":
                raise ValueError(
                    "CHAT_ENCRYPTION_KEY is required in prod. Generate one with: "
                    'python -c "from cryptography.fernet import Fernet; '
                    'print(Fernet.generate_key().decode())"'
                )
            # Dev: don't block local work — generate an ephemeral key + warn.
            self.CHAT_ENCRYPTION_KEY = Fernet.generate_key().decode()
            logging.getLogger("thrive-ai.config").warning(
                "CHAT_ENCRYPTION_KEY not set — generated an EPHEMERAL dev key. "
                "Chat rows encrypted now will NOT decrypt after a restart. Set "
                "CHAT_ENCRYPTION_KEY in .env to persist them."
            )
        else:
            try:
                Fernet(key.encode())
            except Exception as e:  # noqa: BLE001
                raise ValueError(
                    f"CHAT_ENCRYPTION_KEY is not a valid Fernet key: {e}"
                ) from e
        return self

    @model_validator(mode="after")
    def _validate_email_provider(self) -> Settings:
        """Refuse to boot in prod with the no-op console email provider (a
        real user could never retrieve a password-reset OTP), and require the
        provider's credentials whenever it's actually selected."""
        provider = (self.EMAIL_PROVIDER or "console").strip().lower()
        if provider not in {"console", "resend"}:
            raise ValueError("EMAIL_PROVIDER must be 'console' or 'resend'.")
        self.EMAIL_PROVIDER = provider
        if provider == "console" and self.ENV == "prod":
            raise ValueError(
                "EMAIL_PROVIDER is 'console' in prod — password-reset OTPs "
                "would only be logged, never delivered. Set "
                "EMAIL_PROVIDER=resend with RESEND_API_KEY and EMAIL_FROM."
            )
        if provider == "resend" and not (
            self.RESEND_API_KEY.strip() and self.EMAIL_FROM.strip()
        ):
            raise ValueError(
                "EMAIL_PROVIDER=resend requires RESEND_API_KEY and EMAIL_FROM."
            )
        return self


@lru_cache
def get_settings() -> Settings:
    # Required fields (DATABASE_URL, JWT_SECRET) are supplied from the
    # environment / .env by pydantic-settings, which mypy can't see.
    return Settings()  # type: ignore[call-arg]
