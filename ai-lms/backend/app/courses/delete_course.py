# ============================================
# FILE: delete_course.py
# FOLDER: app/courses
#
# PURPOSE:
# Deletes a teacher's empty course.
#
# INPUT:
# Course UUID, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the course and verify ownership.
# Step 2: Refuse to delete when students are enrolled.
# Step 3: Delete the course and its dependent records.
#
# OUTPUT:
# Empty HTTP 204 response or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.enrollment.count_enrolled_students import count_enrolled_students

logger = logging.getLogger(__name__)
router = APIRouter()


@router.delete(
    "/courses/{course_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["Courses"],
)
def delete_course(
    course_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    user_client = current_user["client"]
    course_id_string = str(course_id)

    course = get_course_or_404(user_client, course_id_string)
    check_course_owner(course, profile)

    enrolled_count = count_enrolled_students(user_client, course_id_string)
    if enrolled_count > 0:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Remove enrolled students before deleting this course",
        )

    try:
        user_client.table("courses").delete().eq(
            "id", course_id_string
        ).execute()
    except APIError as error:
        logger.warning("Delete course failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not delete the course",
        )

    return None
