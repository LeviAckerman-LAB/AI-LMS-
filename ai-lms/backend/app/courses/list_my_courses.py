# ============================================
# FILE: list_my_courses.py
# FOLDER: app/courses
#
# PURPOSE:
# Lists the courses that belong to the current user.
#
# INPUT:
# Authenticated user and current profile.
#
# PROCESS:
# Step 1: Teachers receive courses they own.
# Step 2: Students receive courses they are enrolled in.
# Step 3: Return the matching course rows.
#
# OUTPUT:
# List of CourseResponse models.
# ============================================

import logging

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_profile import get_current_profile
from app.authentication.get_current_user import get_current_user
from app.courses.models import CourseResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/my-courses",
    response_model=list[CourseResponse],
    tags=["Courses"],
)
def list_my_courses(
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(get_current_profile),
):
    user_client = current_user["client"]
    user_id = profile["id"]
    role = profile.get("role")

    try:
        if role == "teacher":
            response = (
                user_client.table("courses")
                .select("*")
                .eq("teacher_id", user_id)
                .order("created_at", desc=True)
                .execute()
            )
            return response.data or []

        if role != "student":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Student or teacher access required",
            )

        enrollment_response = (
            user_client.table("enrollments")
            .select("course_id")
            .eq("student_id", user_id)
            .execute()
        )
        enrollment_rows = enrollment_response.data or []

        course_ids = []
        for row in enrollment_rows:
            course_ids.append(row["course_id"])

        if len(course_ids) == 0:
            return []

        course_response = (
            user_client.table("courses")
            .select("*")
            .in_("id", course_ids)
            .order("created_at", desc=True)
            .execute()
        )
        return course_response.data or []

    except APIError as error:
        logger.warning("List my courses failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load your courses",
        )
