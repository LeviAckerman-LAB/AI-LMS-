# ============================================
# FILE: submit_attempt_file.py
# FOLDER: app/exams
#
# PURPOSE:
# Accepts a student response file and submits the assessment attempt.
#
# INPUT:
# Attempt UUID, uploaded file, user, and student profile.
#
# PROCESS:
# Step 1: Verify the attempt belongs to the student and is open.
# Step 2: Validate and upload the response file.
# Step 3: Attach the file path to the attempt.
# Step 4: Call the SECURITY DEFINER scoring function.
# Step 5: Return the graded attempt.
#
# OUTPUT:
# AttemptResult or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.exams.attempt_expiry import is_past_hard_close
from app.exams.build_attempt_result import build_attempt_result
from app.exams.models import AttemptResult
from app.lectures.build_storage_path import build_storage_path
from app.lectures.constants import submission_bucket
from app.lectures.delete_pdf import delete_pdf
from app.lectures.upload_pdf import upload_pdf
from app.lectures.validate_upload import validate_upload

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/attempts/{attempt_id}/submit-file",
    response_model=AttemptResult,
    tags=["Exams"],
)
def submit_attempt_file(
    attempt_id: UUID,
    file: UploadFile = File(...),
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
        logger.warning("Load attempt for file submit failed: %s", error.message)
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

    # Step 1: Verify the attempt belongs to the student and is open.
    attempt = attempt_rows[0]
    if attempt["student_id"] != profile["id"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This attempt belongs to another student",
        )

    if attempt["status"] != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This assessment has already been submitted",
        )

    # Reject uploads made after the deadline or time limit.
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
        logger.warning("Load assessment for file submit failed: %s", error.message)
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
            logger.warning("Auto-close attempt on file submit failed: %s", error.message)

        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=(
                "Assessment closed. "
                "Deadline or time limit has expired."
            ),
        )

    # Step 2: Validate and upload the response file.
    file_bytes, file_type, mime_type = validate_upload(file)
    original_name = file.filename or "submission." + file_type
    storage_path = build_storage_path(attempt_id_string, original_name)
    upload_pdf(
        user_client,
        storage_path,
        file_bytes,
        content_type=mime_type,
        bucket=submission_bucket,
    )

    # Step 3: Attach the file path to the attempt.
    try:
        user_client.rpc(
            "set_attempt_submission_file",
            {
                "p_attempt_id": attempt_id_string,
                "p_file_url": storage_path,
                "p_file_name": original_name,
            },
        ).execute()

    except APIError as error:
        delete_pdf(user_client, storage_path, bucket=submission_bucket)
        logger.warning("Save submission file failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                "Could not attach the response file. "
                "Make sure migration 007 has been applied."
            ),
        )

    # Step 4: Call the SECURITY DEFINER scoring function.
    try:
        score_response = user_client.rpc(
            "submit_exam_attempt",
            {"p_attempt_id": attempt_id_string},
        ).execute()

    except APIError as error:
        logger.warning("Score attempt with file failed: %s", error.message)
        if "attempt_already_submitted" in (error.message or ""):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This assessment has already been submitted",
            )
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                "Could not submit the assessment. "
                "Make sure migration 005 has been applied."
            ),
        )

    score_rows = score_response.data or []
    if len(score_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The assessment was not scored",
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

    # Step 5: Return the graded attempt.
    return build_attempt_result(
        user_client,
        refreshed_rows[0],
        include_answers=True,
    )
