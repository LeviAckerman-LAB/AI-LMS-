# ============================================
# FILE: forgot_password.py
# FOLDER: app/authentication
#
# PURPOSE:
# Sends a Supabase password reset email without revealing whether the
# email address belongs to an existing account.
#
# INPUT:
# ForgotPasswordRequest with email and an optional redirect_to URL.
#
# OUTPUT:
# Always returns HTTP 200 with a generic message for normal requests.
# Returns 422 for an invalid email format and 502 for unexpected errors.
#
# PROCESS:
# 1. Validate the request body with Pydantic (EmailStr gives 422).
# 2. Build redirect options only when a URL was supplied.
# 3. Call Supabase reset_password_for_email.
# 4. Hide expected auth errors to prevent email enumeration.
# 5. Return the same generic message in every normal case.
# ============================================

import logging

from fastapi import APIRouter, HTTPException, status
from supabase_auth.errors import AuthError

from app.authentication.models import ForgotPasswordRequest
from app.configuration.get_supabase_client import (
    get_supabase_client,
)

logger = logging.getLogger(__name__)

router = APIRouter()

GENERIC_RESET_MESSAGE = (
    "If an account exists for this email, a password reset link has been sent."
)


@router.post(
    "/auth/forgot-password",
    name="forgot_password",
    tags=["Authentication"],
)
def forgot_password(request: ForgotPasswordRequest):
    # Step 1: Pydantic has already validated the email format.
    # Step 2: Only send redirect_to when it contains a real value.
    reset_options: dict[str, str] = {}
    if request.redirect_to is not None and request.redirect_to.strip() != "":
        reset_options["redirect_to"] = request.redirect_to.strip()

    try:
        # Step 3: Ask Supabase to send the recovery email.
        supabase_client = get_supabase_client()
        supabase_client.auth.reset_password_for_email(
            request.email,
            reset_options,
        )
    except AuthError as error:
        # Step 4: Hide expected auth errors so an attacker cannot tell
        # whether the email exists. The response stays generic.
        logger.warning("Password reset email was not sent: %s", error.code)
        return {"message": GENERIC_RESET_MESSAGE}
    except Exception as error:
        # Step 5: Only unexpected server errors are surfaced.
        logger.exception("Unexpected password reset error: %s", error)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="We could not send the reset email right now. Please try again later.",
        )

    return {"message": GENERIC_RESET_MESSAGE}
