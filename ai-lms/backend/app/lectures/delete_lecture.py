# ============================================
# FILE: delete_lecture.py
# FOLDER: app/lectures
#
# PURPOSE:
# Deletes a lecture and attempts PDF cleanup.
#
# INPUT:
# Lecture UUID, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the lecture and verify course ownership.
# Step 2: Delete the database row.
# Step 3: Attempt to delete the stored PDF.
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
from app.lectures.delete_pdf import delete_pdf
from app.lectures.get_lecture_or_404 import get_lecture_or_404

logger = logging.getLogger(__name__)
router = APIRouter()


@router.delete(
    "/lectures/{lecture_id}", status_code=status.HTTP_204_NO_CONTENT, tags=["Lectures"],
)
def delete_lecture(
    lecture_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    # Step 1: Load the lecture and verify course ownership.
    user_client = current_user["client"]
    lecture_id_string = str(lecture_id)
    lecture = get_lecture_or_404(user_client, lecture_id_string)
    course_id = lecture["course_id"]
    course = get_course_or_404(user_client, course_id)
    check_course_owner(course, profile)

    # Step 2: Delete the database row.
    try:
        user_client.table("lectures").delete().eq("id", lecture_id_string).execute()
    except APIError as error:
        error_message = error.message
        logger.warning("Delete lecture failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not delete lecture",
        )

    # Step 3: Attempt to delete the stored PDF.
    file_path = lecture.get("file_path", "")
    delete_pdf(user_client, file_path)

    return None
