# ============================================
# FILE: start_exam_attempt.py
# FOLDER: app/exams
#
# PURPOSE:
# Starts or resumes a student's single exam attempt.
#
# INPUT:
# Exam UUID, user, and student profile.
#
# PROCESS:
# Step 1: Verify the exam is published and the student is enrolled.
# Step 2: Return an existing open attempt or create one.
# Step 3: Return only safe questions and saved answers.
#
# OUTPUT:
# ExamAttemptStart or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.exams.ensure_student_enrolled import ensure_student_enrolled
from app.exams.get_exam_or_404 import get_exam_or_404
from app.exams.models import ExamAttemptStart

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/exams/{exam_id}/attempts",
    response_model=ExamAttemptStart,
    status_code=status.HTTP_201_CREATED,
    tags=["Exams"],
)
def start_exam_attempt(
    exam_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_student),
):
    user_client = current_user["client"]
    exam_id_string = str(exam_id)
    student_id = profile["id"]

    exam = get_exam_or_404(user_client, exam_id_string)
    ensure_student_enrolled(user_client, student_id, exam["course_id"])

    if exam["status"] != "published":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This exam is not open for attempts",
        )

    try:
        attempt_response = (
            user_client.table("exam_attempts")
            .select("*")
            .eq("exam_id", exam_id_string)
            .eq("student_id", student_id)
            .limit(1)
            .execute()
        )
    except APIError as error:
        logger.warning("Load exam attempt failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load your exam attempt",
        )

    attempt_rows = attempt_response.data or []
    if len(attempt_rows) > 0:
        attempt = attempt_rows[0]
        if attempt["status"] != "in_progress":
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="You already submitted this exam",
            )
    else:
        try:
            insert_response = (
                user_client.table("exam_attempts")
                .insert({
                    "exam_id": exam_id_string,
                    "student_id": student_id,
                })
                .execute()
            )
        except APIError as error:
            if error.code == "23505":
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="You already submitted this exam",
                )
            logger.warning("Create exam attempt failed: %s", error.message)
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Could not start the exam",
            )

        inserted_rows = insert_response.data or []
        if len(inserted_rows) == 0:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="The exam attempt was not created",
            )
        attempt = inserted_rows[0]

    try:
        question_response = (
            user_client.table("student_exam_questions")
            .select("*")
            .eq("exam_id", exam_id_string)
            .order("order_number")
            .execute()
        )
        answer_response = (
            user_client.table("student_answers")
            .select("question_id, selected_option")
            .eq("attempt_id", attempt["id"])
            .execute()
        )
    except APIError as error:
        logger.warning("Load attempt questions failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load the exam questions",
        )

    questions = question_response.data or []
    if len(questions) == 0:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This exam has no questions yet",
        )

    return {
        "attempt_id": attempt["id"],
        "exam_id": exam_id_string,
        "exam_title": exam["title"],
        "course_id": exam["course_id"],
        "duration_minutes": exam["duration_minutes"],
        "started_at": attempt.get("started_at"),
        "questions": questions,
        "saved_answers": answer_response.data or [],
    }
