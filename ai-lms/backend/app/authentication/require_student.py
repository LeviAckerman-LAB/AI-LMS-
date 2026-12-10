# ============================================
# FILE: require_student.py
# FOLDER: app/authentication
#
# PURPOSE:
# Allows only users whose database role is student.
#
# INPUT:
# The current profile from get_current_profile.
#
# PROCESS:
# Step 1: Read the role from the profile.
# Step 2: Return HTTP 403 if the role is not student.
# Step 3: Return the profile when the role is student.
#
# OUTPUT:
# Returns the profile if the role is student, or raises HTTP 403.
# ============================================

from fastapi import Depends, HTTPException, status

from app.authentication.get_current_profile import (
    get_current_profile,
)


def require_student(profile: dict = Depends(get_current_profile)) -> dict:
    # Step 1: Read the role from the profile.
    user_role = profile.get("role")

    # Step 3: Return the profile when the role is student.
    if user_role == "student":
        return profile

    # Step 2: Return HTTP 403 if the role is not student.
    else:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Student access required",
        )
