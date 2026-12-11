# ============================================
# FILE: delete_exam.py
# FOLDER: app/exams
#
# PURPOSE:
# Deletes a draft AI assessment or any manual assessment.
#
# INPUT:
# Exam UUID, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the exam and verify course ownership.
# Step 2: Allow deleting drafts and manual uploads.
# Step 3: Delete the assessment and its questions.
# Step 4: Attempt to remove the manual attachment file.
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
from app.lectures.constants import assessment_bucket
from app.lectures.delete_pdf import delete_pdf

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

    # Step 2: Allow deleting drafts and manual uploads.
    creation_mode = exam.get("creation_mode", "ai")
    if exam["status"] != "draft" and creation_mode != "manual_upload":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Close the assessment instead of deleting it after publishing",
        )

    # Step 3: Delete the assessment and its questions.
    try:
        user_client.table("exams").delete().eq(
            "id", exam_id_string
        ).execute()
    except APIError as error:
        logger.warning("Delete exam failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not delete the assessment",
        )

    # Step 4: Attempt to remove the manual attachment file.
    attachment_path = exam.get("attachment_url") or ""
    delete_pdf(user_client, attachment_path, bucket=assessment_bucket)

    return None
