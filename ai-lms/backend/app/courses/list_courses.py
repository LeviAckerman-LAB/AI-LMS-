# ============================================
# FILE: list_courses.py
# FOLDER: app/courses
#
# PURPOSE:
# Lists courses visible to the current user.
#
# INPUT:
# Authenticated user dictionary.
#
# PROCESS:
# Step 1: Query courses newest first.
# Step 2: Handle database errors.
# Step 3: Return the rows.
#
# OUTPUT:
# List of CourseResponse models.
# ============================================

import logging

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.courses.models import CourseResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/courses", response_model=list[CourseResponse], tags=["Courses"])
def list_courses(current_user: dict = Depends(get_current_user)):
    # Step 1: Query courses newest first.
    user_client = current_user["client"]

    try:
        response = (
            user_client.table("courses")
            .select("*")
            .order("created_at", desc=True)
            .execute()
        )
    except APIError as error:
        error_message = error.message
        logger.warning("List courses failed: %s", error_message)
        # Step 2: Handle database errors.
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load courses",
        )

    # Step 3: Return the rows.
    course_rows = response.data
    if course_rows is None:
        return []
    else:
        return course_rows
