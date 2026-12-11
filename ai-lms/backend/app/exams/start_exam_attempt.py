# ============================================
# FILE: start_exam_attempt.py
# FOLDER: app/exams
#
# PURPOSE:
# Starts or resumes a student's single assessment attempt.
#
# INPUT:
# Exam UUID, user, and student profile.
#
# PROCESS:
# Step 1: Verify the exam is published and the student is enrolled.
# Step 2: Return an existing open attempt or create one.
# Step 3: Compute the server-side countdown deadline.
# Step 4: Reject expired attempts after grading them.
# Step 5: Return safe questions, timer, and saved answers.
#
# OUTPUT:
# ExamAttemptStart or an HTTP error.
# ============================================

import logging
from datetime import datetime, timedelta, timezone
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.exams.attempt_expiry import (
    assessment_computed_status,
    compute_effective_expires_at,
    parse_timestamp,
)
from app.exams.ensure_student_enrolled import ensure_student_enrolled
from app.exams.get_exam_or_404 import get_exam_or_404
from app.exams.models import ExamAttemptStart

logger = logging.getLogger(__name__)
router = APIRouter()


def compute_limit_minutes(exam: dict) -> int:
    raw_limit = exam.get("time_limit_minutes")
    if raw_limit is None:
        raw_limit = exam.get("duration_minutes", 0)

    try:
        limit_minutes = int(raw_limit)

    except (TypeError, ValueError):
        limit_minutes = 0

    if limit_minutes < 0:
        return 0

    return limit_minutes


@router.post(
    "/exams/{exam_id}/start",
    response_model=ExamAttemptStart,
    status_code=status.HTTP_201_CREATED,
    tags=["Exams"],
)
@router.post(
    "/assessments/{exam_id}/start",
    response_model=ExamAttemptStart,
    status_code=status.HTTP_201_CREATED,
    tags=["Exams"],
)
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
            detail="This assessment is not open for attempts",
        )

    window_status = assessment_computed_status(exam)
    if window_status == "scheduled":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Assessment is not open yet.",
        )

    if window_status == "closed":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=(
                "Assessment is already closed. "
                "Submissions are no longer accepted."
            ),
        )

    time_limit_minutes = compute_limit_minutes(exam)
    creation_mode = exam.get("creation_mode", "ai")
    is_manual_upload = creation_mode == "manual_upload"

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
            detail="Could not load your assessment attempt",
        )

    attempt_rows = attempt_response.data or []
    if len(attempt_rows) > 0:
        attempt = attempt_rows[0]
        if attempt["status"] != "in_progress":
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="You already submitted this assessment",
            )
    else:
        new_attempt = {
            "exam_id": exam_id_string,
            "student_id": student_id,
        }

        started_at = datetime.now(timezone.utc)
        if time_limit_minutes > 0:
            expires_at = started_at + timedelta(minutes=time_limit_minutes)
            new_attempt["expires_at"] = expires_at.isoformat()

        try:
            insert_response = (
                user_client.table("exam_attempts")
                .insert(new_attempt)
                .execute()
            )
        except APIError as error:
            if error.code == "23505":
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="You already submitted this assessment",
                )
            logger.warning("Create exam attempt failed: %s", error.message)
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Could not start the assessment",
            )

        inserted_rows = insert_response.data or []
        if len(inserted_rows) == 0:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="The assessment attempt was not created",
            )
        attempt = inserted_rows[0]

    # Step 3: Compute the server-side countdown deadline.
    started_at = parse_timestamp(attempt.get("started_at"))
    if started_at is None:
        started_at = datetime.now(timezone.utc)

    expires_at = compute_effective_expires_at(attempt, exam)
    if expires_at is None and time_limit_minutes > 0:
        expires_at = started_at + timedelta(minutes=time_limit_minutes)

    saved_expires_at = parse_timestamp(attempt.get("expires_at"))
    if expires_at is not None and saved_expires_at != expires_at:
        try:
            user_client.rpc(
                "set_attempt_expiry",
                {
                    "p_attempt_id": attempt["id"],
                    "p_expires_at": expires_at.isoformat(),
                },
            ).execute()

        except APIError as error:
            logger.warning("Save attempt expiry failed: %s", error.message)

    remaining_seconds = None
    if expires_at is not None:
        remaining_seconds = int(
            (expires_at - datetime.now(timezone.utc)).total_seconds()
        )

    # Step 4: Reject expired attempts and close them.
    if remaining_seconds is not None and remaining_seconds <= 0:
        try:
            user_client.rpc(
                "auto_close_attempt",
                {"p_attempt_id": attempt["id"]},
            ).execute()
        except APIError as error:
            logger.warning("Auto-close expired attempt failed: %s", error.message)

        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=(
                "Assessment closed. "
                "Deadline or time limit has expired."
            ),
        )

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
            detail="Could not load the assessment questions",
        )

    questions = question_response.data or []
    if len(questions) == 0 and not is_manual_upload:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This assessment has no questions yet",
        )

    # Step 5: Return safe questions, timer, and saved answers.
    return {
        "attempt_id": attempt["id"],
        "exam_id": exam_id_string,
        "exam_title": exam["title"],
        "course_id": exam["course_id"],
        "duration_minutes": exam.get("duration_minutes", time_limit_minutes),
        "time_limit_minutes": time_limit_minutes,
        "assessment_type": exam.get("assessment_type", "exam"),
        "creation_mode": creation_mode,
        "instructions": exam.get("instructions"),
        "attachment_url": exam.get("attachment_url"),
        "attachment_name": exam.get("attachment_name"),
        "attachment_type": exam.get("attachment_type"),
        "expires_at": expires_at,
        "remaining_seconds": remaining_seconds,
        "started_at": attempt.get("started_at"),
        "questions": questions,
        "saved_answers": answer_response.data or [],
    }
