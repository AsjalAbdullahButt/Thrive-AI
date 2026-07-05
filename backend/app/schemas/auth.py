from __future__ import annotations

from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator


def validate_password_complexity(v: str) -> str:
    """Password policy (flaw #10): at least one letter and one digit.
    (min length is enforced by the field; bcrypt's 72-byte handling is in
    security.py.) Shared by registration and password reset."""
    if not any(c.isalpha() for c in v):
        raise ValueError("Password must contain at least one letter.")
    if not any(c.isdigit() for c in v):
        raise ValueError("Password must contain at least one digit.")
    return v


class UserCreate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    date_of_birth: date | None = None
    gender: str | None = Field(default=None, max_length=20)

    @field_validator("password")
    @classmethod
    def _password_complexity(cls, v: str) -> str:
        return validate_password_complexity(v)


class UserLogin(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    user_id: str
    name: str
    email: EmailStr
    date_of_birth: date | None = None
    gender: str | None = None
    created_at: datetime
    last_login: datetime | None = None


class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut
    # Optional so pre-refresh-token clients keep working (Phase 4).
    refresh_token: str | None = None


class GoogleAuthRequest(BaseModel):
    """Google Sign-In: the ID token obtained on the device."""

    id_token: str = Field(min_length=10, max_length=4096)


class GoogleUser(BaseModel):
    """The user shape returned by /auth/google (id/email/name/picture)."""

    id: str
    email: EmailStr
    name: str
    picture: str | None = None


class GoogleAuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: GoogleUser
    # Optional so pre-refresh-token clients keep working (Phase 4).
    refresh_token: str | None = None


# ── Refresh-token rotation (Phase 4) ────────────────────────────────────────
class RefreshRequest(BaseModel):
    refresh_token: str = Field(min_length=10, max_length=4096)


class RefreshResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class LogoutRequest(BaseModel):
    """Optional body for /auth/logout so the client can revoke its refresh
    token alongside the access token."""

    refresh_token: str | None = None


# ── Password reset (Phase 11) ───────────────────────────────────────────────
class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ForgotPasswordResponse(BaseModel):
    # Deliberately generic to avoid leaking whether an email is registered.
    detail: str = (
        "If an account exists for that email, a verification code has been sent."
    )


class VerifyOtpRequest(BaseModel):
    email: EmailStr
    code: str = Field(min_length=4, max_length=8)


class VerifyOtpResponse(BaseModel):
    # Short-lived signed token proving the OTP was verified; required to reset.
    reset_token: str


class ResetPasswordRequest(BaseModel):
    reset_token: str = Field(min_length=10, max_length=4096)
    new_password: str = Field(min_length=8, max_length=128)

    @field_validator("new_password")
    @classmethod
    def _password_complexity(cls, v: str) -> str:
        return validate_password_complexity(v)
