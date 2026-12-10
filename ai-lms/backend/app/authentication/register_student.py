# ============================================
# FILE: register_student.py
# FOLDER: app/authentication
#
# PURPOSE:
# Creates a new Supabase Auth account for a student or teacher.
#
# INPUT:
# RegisterRequest with email, password, full_name, and role.
#
# OUTPUT:
# Returns RegisterResponse with status code 201.
#
# PROCESS:
# 1. Validate the request body with Pydantic.
# 2. Call Supabase sign_up and pass the role in user_metadata.
# 3. Translate Supabase errors into clear HTTP errors.
# 4. Return the created user and confirmation message.
# ============================================

import logging

from fastapi import APIRouter, HTTPException, status
from supabase_auth.errors import AuthError

from app.authentication.models import (
    RegisterRequest,
    RegisterResponse,
    UserPublic,
)
from app.configuration.get_supabase_client import (
    get_supabase_client,
)

logger = logging.getLogger(__name__)

router = APIRouter()


@router.post(
    "/auth/register",
    name="register",
    response_model=RegisterResponse,
    status_code=status.HTTP_201_CREATED,
    tags=["Authentication"],
)
def register_student(request: RegisterRequest):
    try:
        supabase_client = get_supabase_client()
        signup_payload = {
            "email": request.email,
            "password": request.password,
            "options": {
                "data": {
                    "full_name": request.full_name,
                    "role": request.role,
                },
            },
        }
        response = supabase_client.auth.sign_up(signup_payload)
    except AuthError as error:
        logger.warning("Registration failed: %s", error.code)
        if error.code == "user_already_exists":
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="An account with this email already exists",
            )
        if error.code == "weak_password":
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Password is too weak",
            )
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not create account",
        )

    if response.user is None:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Supabase did not return a user",
        )

    needs_confirmation = response.session is None
    if needs_confirmation:
        message = "Registration successful. Check your email to confirm your account."
    else:
        message = "Registration successful. You can now log in."

    return RegisterResponse(
        message=message,
        user=UserPublic(
            id=response.user.id,
            email=response.user.email,
            full_name=request.full_name,
        ),
        needs_email_confirmation=needs_confirmation,
    )
