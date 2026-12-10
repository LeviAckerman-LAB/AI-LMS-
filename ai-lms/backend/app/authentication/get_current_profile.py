# ============================================
# FILE: get_current_profile.py
# FOLDER: app/authentication
#
# PURPOSE:
# Loads the logged-in user's profile and database role.
#
# INPUT:
# The current user dictionary from get_current_user.
#
# PROCESS:
# Step 1: Query the profiles table using the user's Supabase client.
# Step 2: Return HTTP 500 if the query fails.
# Step 3: Return HTTP 404 if the profile does not exist.
# Step 4: Return the profile row.
#
# OUTPUT:
# Returns the profile row as a dictionary, or raises HTTP 404/500.
# ============================================

import logging

from fastapi import Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user

logger = logging.getLogger(__name__)


def get_current_profile(current_user: dict = Depends(get_current_user)) -> dict:
    # Step 1: Query the profiles table using the user's Supabase client.
    user_client = current_user["client"]
    user_id = current_user["id"]

    try:
        response = (
            user_client.table("profiles")
            .select("id, full_name, email, role, created_at")
            .eq("id", user_id)
            .limit(1)
            .execute()
        )
    except APIError as error:
        error_message = error.message
        logger.warning("Profile lookup failed: %s", error_message)
        # Step 2: Return HTTP 500 if the query fails.
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load user profile",
        )

    profile_rows = response.data

    # Step 3: Return HTTP 404 if the profile does not exist.
    if profile_rows is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="User profile not found. Please contact the administrator.",
        )

    if len(profile_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="User profile not found. Please contact the administrator.",
        )

    # Step 4: Return the profile row.
    profile_row = profile_rows[0]
    return profile_row
