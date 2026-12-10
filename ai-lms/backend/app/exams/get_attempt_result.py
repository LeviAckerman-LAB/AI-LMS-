# ============================================
# FILE: get_attempt_result.py
# FOLDER: app/exams
#
# PURPOSE:
# Returns one attempt to its student or the course teacher.
#
# INPUT:
# Attempt UUID, user, and current profile.
#
# PROCESS:
# Step 1: Load the attempt visible through RLS.
# Step 2: Include the review only after submission.
# Step 3: Return the attempt with exam and course details.
#
# OUTPUT:
# AttemptResult or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_profile import get_current_profile
from app.authentication.get_current_user import get_current_user
from app.exams.build_attempt_result import build_attempt_result
from app.exams.models import AttemptResult

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/attempts/{attempt_id}",
    response_model=AttemptResult,
    tags=["Exams"],
)
def get_attempt_result(
    attempt_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(get_current_profile),
):
    user_client = current_user["client"]
    attempt_id_string = str(attempt_id)

    role = profile.get("role")
    if role != "student" and role != "teacher":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Student or teacher access required",
        )

    try:
        attempt_response = (
            user_client.table("exam_attempts")
            .select("*")
            .eq("id", attempt_id_string)
            .limit(1)
            .execute()
        )
    except APIError as error:
        logger.warning("Load attempt result failed: %s", error.message)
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
    include_answers = attempt["status"] in ("submitted", "graded")
    return build_attempt_result(
        user_client,
        attempt,
        include_answers=include_answers,
    )
