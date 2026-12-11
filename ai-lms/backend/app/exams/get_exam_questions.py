# ============================================
# FILE: get_exam_questions.py
# FOLDER: app/exams
#
# PURPOSE:
# Returns exam questions safely for the current role.
#
# INPUT:
# Exam UUID, user, and current profile.
#
# PROCESS:
# Step 1: Load the exam and verify course access.
# Step 2: Teachers read the full question table.
# Step 3: Students read the safe view without answers.
#
# OUTPUT:
# List of ExamQuestionResponse models.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_profile import get_current_profile
from app.authentication.get_current_user import get_current_user
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.attempt_expiry import assessment_computed_status
from app.exams.ensure_student_enrolled import ensure_student_enrolled
from app.exams.get_exam_or_404 import get_exam_or_404
from app.exams.models import ExamQuestionResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/exams/{exam_id}/questions",
    response_model=list[ExamQuestionResponse],
    tags=["Exams"],
)
def get_exam_questions(
    exam_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(get_current_profile),
):
    user_client = current_user["client"]
    exam_id_string = str(exam_id)
    exam = get_exam_or_404(user_client, exam_id_string)
    course = get_course_or_404(user_client, exam["course_id"])

    role = profile.get("role")
    table_name = ""

    if role == "teacher":
        check_course_owner(course, profile)
        table_name = "questions"
    elif role == "student":
        ensure_student_enrolled(user_client, profile["id"], exam["course_id"])
        if exam["status"] == "draft":
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Exam not found",
            )

        computed_status = assessment_computed_status(exam)
        if computed_status == "scheduled":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Assessment is not open yet.",
            )

        if computed_status == "closed":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Assessment is already closed.",
            )

        table_name = "student_exam_questions"
    else:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Student or teacher access required",
        )

    try:
        response = (
            user_client.table(table_name)
            .select("*")
            .eq("exam_id", exam_id_string)
            .order("order_number")
            .execute()
        )
        return response.data or []
    except APIError as error:
        logger.warning("Load exam questions failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load exam questions",
        )
