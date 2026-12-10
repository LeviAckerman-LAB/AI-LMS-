# ============================================
# FILE: models.py
# FOLDER: app/authentication
#
# PURPOSE:
# Defines the request and response models for authentication.
#
# INPUT:
# No function input. Pydantic reads incoming JSON into these models.
#
# OUTPUT:
# Provides validation models used by the authentication route files.
#
# PROCESS:
# 1. Define the registration request model (including the role).
# 2. Define the login request model.
# 3. Define the forgot-password and reset-password request models.
# 4. Define the safe user model.
# 5. Define the registration and login response models.
# 6. Define the profile response model.
# ============================================

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, EmailStr, Field


class RegisterRequest(BaseModel):
    email: str = Field(min_length=3, max_length=255)
    password: str = Field(min_length=6, max_length=72)
    full_name: str = Field(min_length=1, max_length=120)
    role: Literal["student", "teacher"] = "student"


class LoginRequest(BaseModel):
    email: str = Field(min_length=3, max_length=255)
    password: str = Field(min_length=6, max_length=72)


class ForgotPasswordRequest(BaseModel):
    email: EmailStr
    redirect_to: str | None = None


class ResetPasswordRequest(BaseModel):
    access_token: str = Field(min_length=1)
    new_password: str = Field(min_length=6)


class UserPublic(BaseModel):
    id: str
    email: str | None = None
    full_name: str | None = None


class RegisterResponse(BaseModel):
    message: str
    user: UserPublic
    needs_email_confirmation: bool


class LoginResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str
    expires_in: int
    user: UserPublic


class ProfileResponse(BaseModel):
    id: str
    full_name: str
    email: str | None = None
    role: str
    created_at: datetime | None = None
