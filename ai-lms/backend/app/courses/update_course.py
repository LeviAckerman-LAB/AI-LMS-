# ============================================
# FILE: update_course.py
# FOLDER: app/courses
#
# PURPOSE:
# Updates a course owned by the current teacher.
#
# INPUT:
# Course UUID, CourseUpdate request, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the course and check ownership.
# Step 2: Collect supplied changes.
# Step 3: Update and return the course.
#
# OUTPUT:
# CourseResponse or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.courses.models import CourseResponse, CourseUpdate

logger = logging.getLogger(__name__)
router = APIRouter()


@router.put("/courses/{course_id}", response_model=CourseResponse, tags=["Courses"])
def update_course(
    course_id: UUID,
    request: CourseUpdate,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    # Step 1: Load the course and check ownership.
    user_client = current_user["client"]
    course_id_string = str(course_id)
    course = get_course_or_404(user_client, course_id_string)
    check_course_owner(course, profile)

    # Step 2: Collect supplied changes.
    changes = {}
    if request.title is not None:
        changes["title"] = request.title

    if request.description is not None:
        changes["description"] = request.description

    if len(changes) == 0:
        return course

    # Step 3: Update and return the course.
    try:
        response = (
            user_client.table("courses")
            .update(changes)
            .eq("id", course_id_string)
            .execute()
        )
    except APIError as error:
        error_message = error.message
        logger.warning("Update course failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not update course",
        )

    updated_rows = response.data
    if updated_rows is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Course not found",
        )

    if len(updated_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Course not found",
        )

    updated_course = updated_rows[0]
    return updated_course
