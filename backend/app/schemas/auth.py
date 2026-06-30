from __future__ import annotations

from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator


class UserCreate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    email: EmailStr
    # Password policy (flaw #10): >= 8 chars, at least one letter and one digit.
    # bcrypt's 72-byte handling is unchanged (see security.py).
    password: str = Field(min_length=8, max_length=128)
    date_of_birth: date | None = None
    gender: str | None = Field(default=None, max_length=20)

    @field_validator("password")
    @classmethod
    def _password_complexity(cls, v: str) -> str:
        if not any(c.isalpha() for c in v):
            raise ValueError("Password must contain at least one letter.")
        if not any(c.isdigit() for c in v):
            raise ValueError("Password must contain at least one digit.")
        return v


class UserLogin(BaseModel):
    email: EmailStr
    password: str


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


class GoogleAuthRequest(BaseModel):
    """Google Sign-In: the ID token obtained on the device."""

    id_token: str = Field(min_length=10)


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
