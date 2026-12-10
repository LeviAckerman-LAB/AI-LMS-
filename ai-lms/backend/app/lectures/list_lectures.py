# ============================================
# FILE: list_lectures.py
# FOLDER: app/lectures
#
# PURPOSE:
# Lists visible lectures in a course.
#
# INPUT:
# Course UUID and authenticated user.
#
# PROCESS:
# Step 1: Check that the course is visible.
# Step 2: Query lectures newest first.
# Step 3: Handle errors and return rows.
#
# OUTPUT:
# List of LectureResponse models.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.courses.get_course_or_404 import get_course_or_404
from app.lectures.models import LectureResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/courses/{course_id}/lectures",
    response_model=list[LectureResponse], tags=["Lectures"],
)
def list_lectures(
    course_id: UUID,
    current_user: dict = Depends(get_current_user),
):
    # Step 1: Check that the course is visible.
    user_client = current_user["client"]
    course_id_string = str(course_id)
    get_course_or_404(user_client, course_id_string)

    # Step 2: Query lectures newest first.
    try:
        response = (
            user_client.table("lectures")
            .select("*")
            .eq("course_id", course_id_string)
            .order("created_at", desc=True)
            .execute()
        )
    except APIError as error:
        error_message = error.message
        logger.warning("List lectures failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load lectures",
        )

    # Step 3: Handle errors and return rows.
    lecture_rows = response.data
    if lecture_rows is None:
        return []
    else:
        return lecture_rows
