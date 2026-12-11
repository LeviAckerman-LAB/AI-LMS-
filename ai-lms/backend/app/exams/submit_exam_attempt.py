# ============================================
# FILE: submit_exam_attempt.py
# FOLDER: app/exams
#
# PURPOSE:
# Submits an attempt and scores it on the server.
#
# INPUT:
# Attempt UUID, user, and student profile.
#
# PROCESS:
# Step 1: Verify the attempt belongs to the student and is open.
# Step 2: Call the SECURITY DEFINER scoring function.
# Step 3: Return the graded attempt with a review.
#
# OUTPUT:
# AttemptResult or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.exams.attempt_expiry import is_past_hard_close
from app.exams.build_attempt_result import build_attempt_result
from app.exams.models import AttemptResult

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/attempts/{attempt_id}/submit",
    response_model=AttemptResult,
    tags=["Exams"],
)
def submit_exam_attempt(
    attempt_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_student),
):
    user_client = current_user["client"]
    attempt_id_string = str(attempt_id)

    try:
        attempt_response = (
            user_client.table("exam_attempts")
            .select("*")
            .eq("id", attempt_id_string)
            .limit(1)
            .execute()
        )
    except APIError as error:
        logger.warning("Load attempt for submit failed: %s", error.message)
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
    if attempt["student_id"] != profile["id"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This attempt belongs to another student",
        )
    if attempt["status"] != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This exam has already been submitted",
        )

    # Reject submissions made after the deadline or time limit.
    try:
        exam_response = (
            user_client.table("exams")
            .select("*")
            .eq("id", attempt["exam_id"])
            .limit(1)
            .execute()
        )
        exam_rows = exam_response.data or []

    except APIError as error:
        logger.warning("Load assessment for submit failed: %s", error.message)
        exam_rows = []

    exam = None
    if len(exam_rows) > 0:
        exam = exam_rows[0]

    if is_past_hard_close(attempt, exam):
        try:
            user_client.rpc(
                "auto_close_attempt",
                {"p_attempt_id": attempt_id_string},
            ).execute()
        except APIError as error:
            logger.warning("Auto-close attempt on submit failed: %s", error.message)

        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=(
                "Assessment closed. "
                "Deadline or time limit has expired."
            ),
        )

    try:
        score_response = user_client.rpc(
            "submit_exam_attempt",
            {"p_attempt_id": attempt_id_string},
        ).execute()
    except APIError as error:
        logger.warning("Score attempt failed: %s", error.message)
        if "attempt_already_submitted" in (error.message or ""):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This exam has already been submitted",
            )
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                "Could not submit the exam. "
                "Make sure migration 005 has been applied."
            ),
        )

    score_rows = score_response.data or []
    if len(score_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The exam was not scored",
        )

    refreshed_response = (
        user_client.table("exam_attempts")
        .select("*")
        .eq("id", attempt_id_string)
        .limit(1)
        .execute()
    )
    refreshed_rows = refreshed_response.data or []
    if len(refreshed_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The scored attempt could not be loaded",
        )

    return build_attempt_result(
        user_client,
        refreshed_rows[0],
        include_answers=True,
    )
