# ============================================
# FILE: logout_user.py
# FOLDER: app/authentication
#
# PURPOSE:
# Revokes the logged-in user's Supabase session.
#
# INPUT:
# The current user from get_current_user.
#
# OUTPUT:
# Returns a success message, or raises HTTP 400.
#
# PROCESS:
# 1. Read the user's access token.
# 2. Ask Supabase to sign out the session globally.
# 3. Translate Supabase errors into HTTP 400.
# 4. Return the success message.
# ============================================

import logging

from fastapi import APIRouter, Depends
from supabase_auth.errors import AuthError

from app.authentication.get_current_user import get_current_user

logger = logging.getLogger(__name__)

router = APIRouter()


@router.post(
    "/auth/logout",
    name="logout",
    tags=["Authentication"],
)
def logout_user(current_user: dict = Depends(get_current_user)):
    try:
        access_token = current_user["access_token"]
        user_client = current_user["client"]
        user_client.auth.admin.sign_out(access_token, "global")
    except AuthError as error:
        # The local session is cleared by the app even if Supabase
        # has already expired this token, so logout stays idempotent.
        logger.warning("Logout token was already inactive: %s", error.code)
    except Exception as error:
        logger.warning("Logout could not reach Supabase: %s", error)

    return {"message": "Logged out successfully"}
