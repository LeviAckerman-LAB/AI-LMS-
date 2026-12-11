# ============================================
# FILE: create_lecture.py
# FOLDER: app/lectures
#
# PURPOSE:
# Coordinates multi-file upload and lecture creation.
#
# INPUT:
# Course UUID, form fields, lecture upload, user, and teacher profile.
#
# PROCESS:
# Step 1: Verify course ownership.
# Step 2: Validate the file, build its path, and upload it.
# Step 3: Insert the lecture row with file metadata.
# Step 4: Remove the uploaded file if saving the row fails.
#
# OUTPUT:
# LectureResponse with HTTP 201.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.lectures.delete_pdf import delete_pdf
from app.lectures.models import LectureResponse
from app.lectures.validate_upload import validate_upload
from app.lectures.build_storage_path import build_storage_path
from app.lectures.upload_pdf import upload_pdf

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/courses/{course_id}/lectures",
    response_model=LectureResponse,
    status_code=status.HTTP_201_CREATED,
    tags=["Lectures"],
)
def create_lecture(
    course_id: UUID,
    title: str = Form(..., min_length=1, max_length=200),
    description: str = Form(default="", max_length=2000),
    file: UploadFile = File(...),
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    # Step 1: Verify course ownership.
    user_client = current_user["client"]
    course_id_string = str(course_id)
    course = get_course_or_404(user_client, course_id_string)
    check_course_owner(course, profile)

    # Step 2: Validate the file, build its path, and upload it.
    file_bytes, file_type, mime_type = validate_upload(file)
    file_path = build_storage_path(course_id_string, file.filename)
    upload_pdf(
        user_client,
        file_path,
        file_bytes,
        content_type=mime_type,
    )

    new_lecture = {
        "course_id": course_id_string,
        "title": title,
        "description": description,
        "file_path": file_path,
        "file_type": file_type,
        "mime_type": mime_type,
    }

    # Step 3: Insert the lecture row.
    try:
        response = user_client.table("lectures").insert(new_lecture).execute()
    except APIError as error:
        # Step 4: Remove the uploaded file if saving the row fails.
        delete_pdf(user_client, file_path)
        error_message = error.message
        logger.warning("Create lecture failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not save lecture",
        )

    lecture_rows = response.data
    if lecture_rows is None:
        # Step 4: Remove the uploaded file if saving the row fails.
        delete_pdf(user_client, file_path)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Lecture was not created",
        )

    if len(lecture_rows) == 0:
        # Step 4: Remove the uploaded file if saving the row fails.
        delete_pdf(user_client, file_path)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Lecture was not created",
        )

    created_lecture = lecture_rows[0]
    return created_lecture
