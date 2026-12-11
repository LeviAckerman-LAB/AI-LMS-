# ============================================
# FILE: upload_assessment.py
# FOLDER: app/exams
#
# PURPOSE:
# Creates a manually uploaded assessment with an optional attachment.
#
# INPUT:
# Course UUID, form metadata, uploaded file, user, and teacher profile.
#
# PROCESS:
# Step 1: Verify course ownership.
# Step 2: Validate the assessment metadata and upload.
# Step 3: Store the file in the private assessment bucket.
# Step 4: Insert the assessment row.
# Step 5: Remove the file if saving the row fails.
#
# OUTPUT:
# ExamSummary with HTTP 201, or an HTTP error.
# ============================================

import logging
from datetime import datetime, timezone
from uuid import UUID

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.attempt_expiry import normalize_iso_timestamp, parse_timestamp
from app.exams.models import ExamSummary
from app.lectures.build_storage_path import build_storage_path
from app.lectures.constants import assessment_bucket
from app.lectures.delete_pdf import delete_pdf
from app.lectures.upload_pdf import upload_pdf
from app.lectures.validate_upload import validate_upload

logger = logging.getLogger(__name__)
router = APIRouter()

allowed_assessment_types = ["exam", "quiz", "activity"]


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


@router.post(
    "/courses/{course_id}/assessments/upload",
    response_model=ExamSummary,
    status_code=status.HTTP_201_CREATED,
    tags=["Exams"],
)
def upload_assessment(
    course_id: UUID,
    title: str = Form(..., min_length=1, max_length=200),
    assessment_type: str = Form(default="exam"),
    time_limit_minutes: int = Form(default=30, ge=0, le=1440),
    available_from: str | None = Form(default=None),
    due_at: str | None = Form(default=None),
    instructions: str = Form(default="", max_length=5000),
    is_published: bool = Form(default=True),
    file: UploadFile = File(...),
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    # Step 1: Verify course ownership.
    user_client = current_user["client"]
    course_id_string = str(course_id)
    course = get_course_or_404(user_client, course_id_string)
    check_course_owner(course, profile)

    # Step 2: Validate the assessment metadata and upload.
    normalized_type = assessment_type.strip().lower()
    if normalized_type not in allowed_assessment_types:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="assessment_type must be exam, quiz, or activity",
        )

    normalized_available_from = normalize_schedule_timestamp(
        available_from,
        "available_from",
    )
    normalized_due_at = normalize_schedule_timestamp(due_at, "due_at")

    if normalized_available_from is None:
        normalized_available_from = datetime.now(timezone.utc).isoformat()

    if normalized_due_at is not None:
        available_from_value = parse_timestamp(normalized_available_from)
        due_at_value = parse_timestamp(normalized_due_at)
        if (
            available_from_value is not None
            and due_at_value is not None
            and due_at_value <= available_from_value
        ):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
                detail="due_at must be after available_from",
            )

    file_bytes, file_type, mime_type = validate_upload(file)
    if len(file_type) == 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="The uploaded file needs a supported extension",
        )

    # Step 3: Store the file in the private assessment bucket.
    original_name = file.filename or ("assessment." + file_type)
    attachment_path = build_storage_path(course_id_string, original_name)
    upload_pdf(
        user_client,
        attachment_path,
        file_bytes,
        content_type=mime_type,
        bucket=assessment_bucket,
    )

    published_status = "draft"
    if is_published:
        published_status = "published"

    duration_minutes = time_limit_minutes
    if duration_minutes <= 0:
        duration_minutes = 60

    new_assessment = {
        "course_id": course_id_string,
        "title": title,
        "description": "",
        "status": published_status,
        "duration_minutes": duration_minutes,
        "assessment_type": normalized_type,
        "creation_mode": "manual_upload",
        "attachment_url": attachment_path,
        "attachment_name": original_name,
        "attachment_type": mime_type,
        "time_limit_minutes": time_limit_minutes,
        "available_from": normalized_available_from,
        "due_at": normalized_due_at,
        "instructions": instructions,
    }

    # Step 4: Insert the assessment row.
    try:
        response = user_client.table("exams").insert(new_assessment).execute()

    except APIError as error:
        # Step 5: Remove the file if saving the row fails.
        delete_pdf(user_client, attachment_path, bucket=assessment_bucket)
        logger.warning("Upload assessment failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not save the assessment",
        )

    rows = response.data or []
    if len(rows) == 0:
        delete_pdf(user_client, attachment_path, bucket=assessment_bucket)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The assessment was not created",
        )

    return rows[0]
