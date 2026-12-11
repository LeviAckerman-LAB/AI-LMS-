# ============================================
# FILE: update_assessment_schedule.py
# FOLDER: app/exams
#
# PURPOSE:
# Lets a teacher edit an assessment schedule and metadata.
#
# INPUT:
# Assessment UUID, update payload, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the assessment and verify course ownership.
# Step 2: Validate the type, timer, and schedule window.
# Step 3: Update only the fields that were provided.
# Step 4: Return the updated assessment summary.
#
# OUTPUT:
# ExamSummary or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.attempt_expiry import normalize_iso_timestamp, parse_timestamp
from app.exams.get_exam_or_404 import get_exam_or_404
from app.exams.models import ExamSummary

logger = logging.getLogger(__name__)
router = APIRouter()

allowed_assessment_types = ["exam", "quiz", "activity"]


class AssessmentScheduleUpdate(BaseModel):

    title: str | None = Field(default=None, min_length=1, max_length=200)
    assessment_type: str | None = None
    time_limit_minutes: int | None = Field(default=None, ge=0, le=1440)
    available_from: str | None = None
    due_at: str | None = None
    instructions: str | None = Field(default=None, max_length=5000)


def normalize_schedule_timestamp(
    value: str | None,
    field_name: str,
) -> str | None:
    try:
        return normalize_iso_timestamp(value)

    except ValueError:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail=f"{field_name} must be an ISO date-time value",
        )


@router.put(
    "/assessments/{assessment_id}/schedule",
    response_model=ExamSummary,
    tags=["Exams"],
)
@router.put(
    "/exams/{assessment_id}/schedule",
    response_model=ExamSummary,
    tags=["Exams"],
)
def update_assessment_schedule(
    assessment_id: UUID,
    payload: AssessmentScheduleUpdate,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    user_client = current_user["client"]
    assessment_id_string = str(assessment_id)

    # Step 1: Load the assessment and verify course ownership.
    exam = get_exam_or_404(user_client, assessment_id_string)
    course = get_course_or_404(user_client, exam["course_id"])
    check_course_owner(course, profile)

    provided_fields = payload.model_dump(exclude_unset=True)
    updates = {}

    title = provided_fields.get("title")
    if title is not None:
        updates["title"] = title.strip()

    assessment_type = provided_fields.get("assessment_type")
    if assessment_type is not None:
        normalized_type = assessment_type.strip().lower()
        if normalized_type not in allowed_assessment_types:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
                detail="assessment_type must be exam, quiz, or activity",
            )
        updates["assessment_type"] = normalized_type

    time_limit_minutes = provided_fields.get("time_limit_minutes")
    if time_limit_minutes is not None:
        updates["time_limit_minutes"] = time_limit_minutes
        if time_limit_minutes <= 0:
            updates["duration_minutes"] = 60
        else:
            updates["duration_minutes"] = time_limit_minutes

    instructions = provided_fields.get("instructions")
    if instructions is not None:
        updates["instructions"] = instructions

    available_from_provided = "available_from" in provided_fields
    due_at_provided = "due_at" in provided_fields

    available_from_value = parse_timestamp(exam.get("available_from"))
    due_at_value = parse_timestamp(exam.get("due_at"))

    if available_from_provided:
        normalized_available_from = normalize_schedule_timestamp(
            provided_fields.get("available_from"),
            "available_from",
        )
        updates["available_from"] = normalized_available_from
        if normalized_available_from is None:
            available_from_value = None
        else:
            available_from_value = parse_timestamp(normalized_available_from)

    if due_at_provided:
        normalized_due_at = normalize_schedule_timestamp(
            provided_fields.get("due_at"),
            "due_at",
        )
        updates["due_at"] = normalized_due_at
        if normalized_due_at is None:
            due_at_value = None
        else:
            due_at_value = parse_timestamp(normalized_due_at)

    # Step 2: Validate the resulting schedule window.
    if (
        available_from_value is not None
        and due_at_value is not None
        and due_at_value <= available_from_value
    ):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="due_at must be after available_from",
        )

    if len(updates) == 0:
        return exam

    # Step 3: Update only the provided fields.
    try:
        update_response = (
            user_client.table("exams")
            .update(updates)
            .eq("id", assessment_id_string)
            .execute()
        )

    except APIError as error:
        logger.warning("Update assessment schedule failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not update the assessment schedule",
        )

    updated_rows = update_response.data or []
    if len(updated_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The assessment schedule was not updated",
        )

    # Step 4: Return the updated assessment summary.
    return updated_rows[0]
