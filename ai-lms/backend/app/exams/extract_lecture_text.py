# ============================================
# FILE: extract_lecture_text.py
# FOLDER: app/exams
#
# PURPOSE:
# Returns readable text from a lecture file to the owning teacher.
#
# INPUT:
# Lecture UUID, current user, and teacher profile.
#
# PROCESS:
# Step 1: Load the lecture.
# Step 2: Load the course and check ownership.
# Step 3: Download the private file.
# Step 4: Extract text using the file type.
# Step 5: Limit the text size.
# Step 6: Return safe text details.
#
# OUTPUT:
# LectureTextResponse or an HTTP error.
# ============================================

from uuid import UUID

from fastapi import APIRouter, Depends

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.models import LectureTextResponse
from app.exams.download_lecture_pdf import (
    download_lecture_pdf,
)
from app.exams.extract_text_from_file import (
    extract_text_from_file,
    normalize_file_type,
)
from app.exams.limit_text_size import limit_text_size
from app.lectures.get_lecture_or_404 import get_lecture_or_404

router = APIRouter()


@router.post(
    "/lectures/{lecture_id}/extract-text",
    response_model=LectureTextResponse,
    tags=["Exams"],
)
def extract_lecture_text(
    lecture_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    # Step 1: Load the lecture.
    user_client = current_user["client"]
    lecture_id_string = str(lecture_id)
    lecture = get_lecture_or_404(user_client, lecture_id_string)

    # Step 2: Load the course and check ownership.
    course_id = lecture["course_id"]
    course = get_course_or_404(user_client, course_id)
    check_course_owner(course, profile)

    # Step 3: Download the private file.
    file_path = lecture.get("file_path", "")
    file_bytes = download_lecture_pdf(user_client, file_path)

    # Step 4: Extract text using the file type.
    file_type = normalize_file_type(
        lecture.get("file_type"),
        file_path,
    )
    page_count, extracted_text = extract_text_from_file(file_bytes, file_type)

    # Step 5: Limit the text size.
    text, truncated = limit_text_size(extracted_text)

    # Step 6: Return safe text details.
    return {
        "lecture_id": lecture_id_string,
        "course_id": course_id,
        "page_count": page_count,
        "character_count": len(text),
        "truncated": truncated,
        "text": text,
    }
