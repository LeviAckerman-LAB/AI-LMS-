# ============================================
# FILE: get_current_user.py
# FOLDER: app/authentication
#
# PURPOSE:
# Verifies the access token with Supabase and returns the current user.
#
# INPUT:
# The Bearer token from get_bearer_token.
#
# PROCESS:
# Step 1: Ask Supabase who owns the token.
# Step 2: Return HTTP 401 if the token is invalid or expired.
# Step 3: Create a Supabase client that carries the user's token.
# Step 4: Return the user details and client.
#
# OUTPUT:
# Returns a dictionary with id, email, access_token, and a user Supabase client.
# ============================================

import logging

from fastapi import Depends, HTTPException, status
from supabase_auth.errors import AuthError

from app.authentication.get_bearer_token import get_bearer_token
from app.configuration.get_supabase_client import (
    get_supabase_client,
)
from app.configuration.get_supabase_client_for_user import (
    get_supabase_client_for_user,
)

logger = logging.getLogger(__name__)


def get_current_user(access_token: str = Depends(get_bearer_token)) -> dict:
    # Step 1: Ask Supabase who owns the token.
    try:
        supabase_client = get_supabase_client()
        response = supabase_client.auth.get_user(access_token)
    except AuthError as error:
        error_code = error.code
        logger.warning("Token validation failed: %s", error_code)
        # Step 2a: Return HTTP 401 when Supabase rejects the token.
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired login token",
        )

    # Step 2b: Return HTTP 401 when Supabase does not return a user.
    if response is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired login token",
        )

    user_object = response.user
    if user_object is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired login token",
        )

    # Step 3: Create a Supabase client that carries the user's token.
    user_client = get_supabase_client_for_user(access_token)

    # Step 4: Return the user details and client.
    user_details = {
        "id": user_object.id,
        "email": user_object.email,
        "access_token": access_token,
        "client": user_client,
    }
    return user_details
