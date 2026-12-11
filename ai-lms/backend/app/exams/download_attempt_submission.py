# ============================================
# FILE: download_attempt_submission.py
# FOLDER: app/exams
#
# PURPOSE:
# Returns a temporary download link for a student's uploaded response file.
#
# INPUT:
# Attempt UUID, user, and current profile.
#
# PROCESS:
# Step 1: Load the attempt and its assessment.
# Step 2: Allow the owning student or the course teacher.
# Step 3: Check that a submission file exists.
# Step 4: Create and return the signed URL.
#
# OUTPUT:
# AttemptSubmissionDownload or an HTTP error.
# ============================================

import logging
import os
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_profile import get_current_profile
from app.authentication.get_current_user import get_current_user
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.get_exam_or_404 import get_exam_or_404
from app.exams.models import AttemptSubmissionDownload
from app.lectures.constants import signed_url_seconds, submission_bucket
from app.lectures.create_signed_url import create_signed_url

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/attempts/{attempt_id}/submission",
    response_model=AttemptSubmissionDownload,
    tags=["Exams"],
)
def download_attempt_submission(
    attempt_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(get_current_profile),
):
    user_client = current_user["client"]
    attempt_id_string = str(attempt_id)

    # Step 1: Load the attempt and its assessment.
    try:
        attempt_response = (
            user_client.table("exam_attempts")
            .select("*")
            .eq("id", attempt_id_string)
            .limit(1)
            .execute()
        )
    except APIError as error:
        logger.warning("Load attempt submission failed: %s", error.message)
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
    exam = get_exam_or_404(user_client, attempt["exam_id"])
    course = get_course_or_404(user_client, exam["course_id"])

    # Step 2: Allow the owning student or the course teacher.
    role = profile.get("role")
    if role == "teacher":
        check_course_owner(course, profile)
    elif role == "student":
        if attempt["student_id"] != profile["id"]:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="This attempt belongs to another student",
            )
    else:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Student or teacher access required",
        )

    # Step 3: Check that a submission file exists.
    submission_path = attempt.get("submission_file_url") or ""
    if len(submission_path) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="This attempt has no submission file",
        )

    display_name = attempt.get("submission_file_name")
    if not display_name:
        display_name = os.path.basename(submission_path)

    # Step 4: Create and return the signed URL.
    signed_url = create_signed_url(
        user_client,
        submission_path,
        bucket=submission_bucket,
        expires_in=signed_url_seconds,
    )

    return {
        "attempt_id": attempt_id_string,
        "file_name": display_name,
        "signed_url": signed_url,
        "expires_in": signed_url_seconds,
    }
