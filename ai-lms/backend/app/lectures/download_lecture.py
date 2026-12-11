# ============================================
# FILE: download_lecture.py
# FOLDER: app/lectures
#
# PURPOSE:
# Returns a temporary lecture file download link.
#
# INPUT:
# Lecture UUID and authenticated user.
#
# PROCESS:
# Step 1: Load the visible lecture.
# Step 2: Check that a file path exists.
# Step 3: Create and return the signed URL and expiry.
#
# OUTPUT:
# LectureDownload response or an HTTP error.
# ============================================

from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status

from app.authentication.get_current_user import get_current_user
from app.lectures.constants import signed_url_seconds
from app.lectures.create_signed_url import create_signed_url
from app.lectures.get_lecture_or_404 import get_lecture_or_404
from app.lectures.models import LectureDownload

router = APIRouter()


@router.get(
    "/lectures/{lecture_id}/download", response_model=LectureDownload, tags=["Lectures"],
)
def download_lecture(
    lecture_id: UUID,
    current_user: dict = Depends(get_current_user),
):
    # Step 1: Load the visible lecture.
    user_client = current_user["client"]
    lecture_id_string = str(lecture_id)
    lecture = get_lecture_or_404(user_client, lecture_id_string)

    # Step 2: Check that a file path exists.
    file_path = lecture.get("file_path", "")
    if len(file_path) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="This lecture has no file",
        )

    # Step 3: Create and return the signed URL and expiry.
    signed_url = create_signed_url(user_client, file_path)

    return {
        "lecture_id": lecture["id"],
        "file_path": file_path,
        "signed_url": signed_url,
        "expires_in": signed_url_seconds,
    }
