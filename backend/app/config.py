"""Application settings, read from environment / .env via pydantic-settings."""
from __future__ import annotations

from functools import lru_cache
from pathlib import Path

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

    # Database (MySQL, async)
    DATABASE_URL: str

    # Redis (optional — app degrades to in-process cache if unreachable)
    REDIS_URL: str = "redis://localhost:6379/0"

    # JWT auth
    JWT_SECRET: str
    JWT_ALG: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60

    # Google Sign-In (no Firebase). This is the **Web** OAuth client ID; the
    # Flutter app requests an ID token whose audience is this id, and we verify
    # the token against it server-side. Empty => /auth/google returns 503.
    GOOGLE_WEB_CLIENT_ID: str = ""

    # LLM provider (optional — chat falls back to local CBT scripts)
    LLM_PROVIDER: str = "anthropic"
    ANTHROPIC_API_KEY: str = ""
    LLM_MODEL: str = "claude-haiku-4-5-20251001"

    # Safety guardrail: "heuristic" (default) or "distilbert" (future slot)
    SAFETY_MODE: str = "heuristic"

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


@lru_cache
def get_settings() -> Settings:
    return Settings()
