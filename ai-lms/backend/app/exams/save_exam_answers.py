# ============================================
# FILE: save_exam_answers.py
# FOLDER: app/exams
#
# PURPOSE:
# Saves selected answers while an attempt is in progress.
#
# INPUT:
# Attempt UUID, answer list, user, and student profile.
#
# PROCESS:
# Step 1: Verify the attempt belongs to the student and is open.
# Step 2: Verify every question belongs to the attempt's exam.
# Step 3: Upsert the selected options.
#
# OUTPUT:
# SaveAnswersResponse or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.exams.attempt_expiry import is_attempt_expired
from app.exams.models import SaveAnswersRequest, SaveAnswersResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/attempts/{attempt_id}/answers",
    response_model=SaveAnswersResponse,
    tags=["Exams"],
)
def save_exam_answers(
    attempt_id: UUID,
    request: SaveAnswersRequest,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_student),
):
    user_client = current_user["client"]
    attempt_id_string = str(attempt_id)
    student_id = profile["id"]

    try:
        attempt_response = (
            user_client.table("exam_attempts")
            .select("*")
            .eq("id", attempt_id_string)
            .limit(1)
            .execute()
        )
    except APIError as error:
        logger.warning("Load attempt for saving failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load the exam attempt",
        )

    attempt_rows = attempt_response.data or []
    if len(attempt_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Exam attempt not found",
        )

    attempt = attempt_rows[0]
    if attempt["student_id"] != student_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This attempt belongs to another student",
        )
    if attempt["status"] != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This attempt has already been submitted",
        )

    if is_attempt_expired(attempt):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="The timer for this assessment has expired",
        )

    question_ids = []
    for answer in request.answers:
        question_ids.append(str(answer.question_id))

    try:
        question_response = (
            user_client.table("student_exam_questions")
            .select("id")
            .eq("exam_id", attempt["exam_id"])
            .in_("id", question_ids)
            .execute()
        )
    except APIError as error:
        logger.warning("Verify attempt questions failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not verify the exam questions",
        )

    valid_question_ids = set()
    for row in question_response.data or []:
        valid_question_ids.add(row["id"])

    answer_rows = []
    for answer in request.answers:
        question_id = str(answer.question_id)
        if question_id not in valid_question_ids:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="One or more answers do not belong to this exam",
            )
        answer_rows.append({
            "attempt_id": attempt_id_string,
            "question_id": question_id,
            "selected_option": answer.selected_option,
        })

    try:
        user_client.table("student_answers").upsert(
            answer_rows,
            on_conflict="attempt_id,question_id",
        ).execute()
    except APIError as error:
        logger.warning("Save exam answers failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not save your answers",
        )

    return {
        "message": "Answers saved",
        "saved_count": len(answer_rows),
    }
