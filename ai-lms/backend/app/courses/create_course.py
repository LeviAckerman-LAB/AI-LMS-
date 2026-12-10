# ============================================
# FILE: create_course.py
# FOLDER: app/courses
#
# PURPOSE:
# Creates a course owned by the current teacher.
#
# INPUT:
# CourseCreate request, current user, and teacher profile.
#
# PROCESS:
# Step 1: Build the course row with the teacher ID.
# Step 2: Insert the row using the user's client.
# Step 3: Handle errors and return the created course.
#
# OUTPUT:
# CourseResponse with HTTP 201.
# ============================================

import logging

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.models import CourseCreate, CourseResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/courses", response_model=CourseResponse,
    status_code=status.HTTP_201_CREATED, tags=["Courses"],
)
def create_course(
    request: CourseCreate,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    # Step 1: Build the course row with the teacher ID.
    new_course = {
        "teacher_id": profile["id"],
        "title": request.title,
        "description": request.description,
    }

    # Step 2: Insert the row using the user's client.
    user_client = current_user["client"]
    try:
        response = user_client.table("courses").insert(new_course).execute()
    except APIError as error:
        error_message = error.message
        logger.warning("Create course failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not create course",
        )

    # Step 3: Handle errors and return the created course.
    course_rows = response.data
    if course_rows is None:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Course was not created",
        )

    if len(course_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Course was not created",
        )

    created_course = course_rows[0]
    return created_course
