# ============================================
# FILE: reset_password.py
# FOLDER: app/authentication
#
# PURPOSE:
# Sets a new password for a user who arrived from a Supabase recovery link.
#
# INPUT:
# ResetPasswordRequest with the recovery access_token and new_password.
#
# OUTPUT:
# Returns HTTP 200 on success, 401 for an invalid/expired link, and 502
# when Supabase cannot complete an unexpected server operation.
#
# NOTE:
# The Auth Admin API needs a service-role key. Set SUPABASE_SERVICE_KEY in
# backend/.env. If it is missing, the shared client is used as a fallback.
#
# PROCESS:
# 1. Validate the request body with Pydantic (new_password needs 6+ chars).
# 2. Verify the recovery access token with Supabase get_user.
# 3. Read the user id from the verified token.
# 4. Update the password with the Supabase Admin API.
# 5. Return a clear success message.
# ============================================

import logging

from fastapi import APIRouter, HTTPException, status
from supabase_auth.errors import AuthError

from app.authentication.models import ResetPasswordRequest
from app.configuration.get_supabase_admin_client import (
    get_supabase_admin_client,
)

logger = logging.getLogger(__name__)

router = APIRouter()

INVALID_LINK_MESSAGE = (
    "This password reset link is invalid or has expired. "
    "Please request a new one."
)


@router.post(
    "/auth/reset-password",
    name="reset_password",
    tags=["Authentication"],
)
def reset_password(request: ResetPasswordRequest):
    try:
        # Step 1: Verify the recovery token with Supabase Auth.
        supabase_client = get_supabase_admin_client()
        user_response = supabase_client.auth.get_user(request.access_token)
    except AuthError as error:
        # Step 2: A rejected token means the link is invalid or expired.
        logger.warning("Password reset token was rejected: %s", error.code)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=INVALID_LINK_MESSAGE,
        )
    except Exception as error:
        logger.exception("Unexpected password reset verification error: %s", error)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="We could not verify your reset link right now. Please try again.",
        )

    # Step 3: Read the user id from the verified token.
    user = None
    if user_response is not None:
        user = user_response.user

    user_id = None
    if user is not None:
        user_id = getattr(user, "id", None)

    if user_id is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=INVALID_LINK_MESSAGE,
        )

    try:
        # Step 4: Update the password with the server-only Admin API.
        supabase_client.auth.admin.update_user_by_id(
            user_id,
            {"password": request.new_password},
        )
    except AuthError as error:
        logger.warning("Password update failed: %s", error.code)
        if error.code == "weak_password":
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Password is too weak. Please choose a stronger password.",
            )
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="We could not update your password right now. Please try again.",
        )
    except Exception as error:
        logger.exception("Unexpected password update error: %s", error)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="We could not update your password right now. Please try again.",
        )

    # Step 5: Return a clear success message.
    return {"message": "Your password has been updated. You can now sign in."}
