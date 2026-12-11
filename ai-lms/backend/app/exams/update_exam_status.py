# ============================================
# FILE: update_exam_status.py
# FOLDER: app/exams
#
# PURPOSE:
# Publishes, closes, or reopens a teacher's exam.
#
# INPUT:
# Exam UUID, new status, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the exam and verify course ownership.
# Step 2: Refuse to publish an exam without questions.
# Step 3: Save the new status and return the exam.
#
# OUTPUT:
# Updated ExamSummary or an HTTP error.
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
from app.exams.models import ExamStatusUpdate, ExamSummary

logger = logging.getLogger(__name__)
router = APIRouter()


@router.put(
    "/exams/{exam_id}/status",
    response_model=ExamSummary,
    tags=["Exams"],
)
def update_exam_status(
    exam_id: UUID,
    request: ExamStatusUpdate,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    user_client = current_user["client"]
    exam_id_string = str(exam_id)

    exam = get_exam_or_404(user_client, exam_id_string)
    course = get_course_or_404(user_client, exam["course_id"])
    check_course_owner(course, profile)

    if request.status == "published":
        creation_mode = exam.get("creation_mode", "ai")
        if creation_mode != "manual_upload":
            try:
                question_response = (
                    user_client.table("questions")
                    .select("id", count="exact")
                    .eq("exam_id", exam_id_string)
                    .execute()
                )
            except APIError as error:
                logger.warning("Count exam questions failed: %s", error.message)
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Could not check the exam questions",
                )

            question_count = question_response.count or 0
            if question_count == 0:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="Add questions before publishing this assessment",
                )

    try:
        response = (
            user_client.table("exams")
            .update({"status": request.status})
            .eq("id", exam_id_string)
            .execute()
        )
    except APIError as error:
        logger.warning("Update exam status failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not update the exam status",
        )

    rows = response.data or []
    if len(rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The exam status was not saved",
        )

    return rows[0]
