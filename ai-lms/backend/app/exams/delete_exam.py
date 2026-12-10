# ============================================
# FILE: delete_exam.py
# FOLDER: app/exams
#
# PURPOSE:
# Deletes a draft exam only.
#
# INPUT:
# Exam UUID, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the exam and verify course ownership.
# Step 2: Refuse to delete published or closed exams.
# Step 3: Delete the draft and its questions.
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
from app.exams.get_exam_or_404 import get_exam_or_404

logger = logging.getLogger(__name__)
router = APIRouter()


@router.delete(
    "/exams/{exam_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["Exams"],
)
def delete_exam(
    exam_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    user_client = current_user["client"]
    exam_id_string = str(exam_id)

    exam = get_exam_or_404(user_client, exam_id_string)
    course = get_course_or_404(user_client, exam["course_id"])
    check_course_owner(course, profile)

    if exam["status"] != "draft":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Close the exam instead of deleting it after publishing",
        )

    try:
        user_client.table("exams").delete().eq(
            "id", exam_id_string
        ).execute()
    except APIError as error:
        logger.warning("Delete exam failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not delete the exam",
        )

    return None
