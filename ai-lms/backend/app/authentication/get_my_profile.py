# ============================================
# FILE: get_my_profile.py
# FOLDER: app/authentication
#
# PURPOSE:
# Returns the logged-in user's profile and database role.
#
# INPUT:
# The current profile from get_current_profile.
#
# OUTPUT:
# Returns ProfileResponse.
#
# PROCESS:
# 1. FastAPI validates the JWT and loads the profile.
# 2. Return the profile data.
# ============================================

from fastapi import APIRouter, Depends

from app.authentication.get_current_profile import (
    get_current_profile,
)
from app.authentication.models import ProfileResponse

router = APIRouter()


@router.get(
    "/auth/me",
    name="get_me",
    response_model=ProfileResponse,
    tags=["Authentication"],
)
def get_my_profile(profile: dict = Depends(get_current_profile)):
    return profile
