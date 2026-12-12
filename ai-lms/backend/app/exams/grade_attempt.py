# ============================================
# FILE: grade_attempt.py
# FOLDER: app/exams
#
# PURPOSE:
# Lets the course teacher manually grade a student attempt.
#
# INPUT:
# Attempt UUID, grade payload, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the attempt and verify the teacher owns the course.
# Step 2: Validate the score boundaries.
# Step 3: Save the grade through the SECURITY DEFINER helper.
# Step 4: Return the updated attempt summary with a percentage.
#
# OUTPUT:
# AttemptResult or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.build_attempt_result import build_attempt_result
from app.exams.get_exam_or_404 import get_exam_or_404
from app.exams.models import AttemptResult, GradeAttemptRequest

logger = logging.getLogger(__name__)
router = APIRouter()


@router.put(
    "/attempts/{attempt_id}/grade",
    response_model=AttemptResult,
    tags=["Exams"],
)
def grade_attempt(
    attempt_id: UUID,
    payload: GradeAttemptRequest,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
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
        logger.warning("Load attempt for grading failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load the assessment attempt",
        )

    attempt_rows = attempt_response.data or []
    if len(attempt_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Assessment attempt not found",
        )

    attempt = attempt_rows[0]

    # Step 1: The teacher must own the course for this assessment.
    exam = get_exam_or_404(user_client, attempt["exam_id"])
    course = get_course_or_404(user_client, exam["course_id"])
    check_course_owner(course, profile)

    # Step 2: Validate the score boundaries.
    if payload.max_score <= 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="max_score must be greater than 0",
        )

    if payload.score < 0 or payload.score > payload.max_score:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="score must be between 0 and max_score",
        )

    # Step 3: Save the grade through the SECURITY DEFINER helper.
    try:
        user_client.rpc(
            "grade_attempt",
            {
                "p_attempt_id": attempt_id_string,
                "p_score": payload.score,
                "p_max_score": payload.max_score,
                "p_feedback": payload.feedback,
            },
        ).execute()

    except APIError as error:
        logger.warning("Grade attempt failed: %s", error.message)
        message = error.message or ""
        if "not_course_teacher" in message:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You can only grade assessments in your own courses",
            )
        if "attempt_not_found" in message:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Assessment attempt not found",
            )
        if "invalid_max_score" in message or "invalid_score" in message:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Please check the score and maximum score",
            )
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                "Could not grade the assessment. "
                "Make sure migration 008 has been applied."
            ),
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
            detail="The graded attempt could not be loaded",
        )

    # Step 4: Return the updated attempt summary with a percentage.
    return build_attempt_result(
        user_client,
        refreshed_rows[0],
        include_answers=True,
    )
