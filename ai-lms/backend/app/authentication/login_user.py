# ============================================
# FILE: login_user.py
# FOLDER: app/authentication
#
# PURPOSE:
# Checks the email and password with Supabase Auth and returns tokens.
#
# INPUT:
# LoginRequest with email and password.
#
# OUTPUT:
# Returns LoginResponse with access and refresh tokens.
#
# PROCESS:
# 1. Validate the request body with Pydantic.
# 2. Call Supabase sign_in_with_password.
# 3. Translate Supabase errors into clear HTTP errors.
# 4. Return the session tokens and safe user details.
# ============================================

import logging

from fastapi import APIRouter, HTTPException, status
from supabase_auth.errors import AuthError

from app.authentication.models import LoginRequest, LoginResponse, UserPublic
from app.configuration.get_supabase_client import (
    get_supabase_client,
)

logger = logging.getLogger(__name__)

router = APIRouter()


@router.post(
    "/auth/login",
    name="login",
    response_model=LoginResponse,
    tags=["Authentication"],
)
def login_user(request: LoginRequest):
    try:
        supabase_client = get_supabase_client()
        response = supabase_client.auth.sign_in_with_password(
            {"email": request.email, "password": request.password}
        )
    except AuthError as error:
        logger.warning("Login failed: %s", error.code)
        if error.code == "email_not_confirmed":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Please confirm your email before logging in",
            )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password",
        )

    if response.session is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password",
        )

    if response.user is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password",
        )

    session = response.session
    return LoginResponse(
        access_token=session.access_token,
        refresh_token=session.refresh_token,
        token_type="bearer",
        expires_in=session.expires_in,
        user=UserPublic(
            id=response.user.id,
            email=response.user.email,
        ),
    )
