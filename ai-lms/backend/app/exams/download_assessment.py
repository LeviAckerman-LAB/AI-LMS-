# ============================================
# FILE: download_assessment.py
# FOLDER: app/exams
#
# PURPOSE:
# Returns a temporary download link for a manual assessment attachment.
#
# INPUT:
# Exam UUID, user, and current profile.
#
# PROCESS:
# Step 1: Load the assessment and verify course access.
# Step 2: Hide draft assessments from students.
# Step 3: Check that an attachment exists.
# Step 4: Create and return the signed URL.
#
# OUTPUT:
# AssessmentAttachmentDownload or an HTTP error.
# ============================================

import os
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status

from app.authentication.get_current_profile import get_current_profile
from app.authentication.get_current_user import get_current_user
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.attempt_expiry import assessment_computed_status
from app.exams.ensure_student_enrolled import ensure_student_enrolled
from app.exams.get_exam_or_404 import get_exam_or_404
from app.exams.models import AssessmentAttachmentDownload
from app.lectures.constants import assessment_bucket, signed_url_seconds
from app.lectures.create_signed_url import create_signed_url

router = APIRouter()


@router.get(
    "/exams/{exam_id}/attachment",
    response_model=AssessmentAttachmentDownload,
    tags=["Exams"],
)
def download_assessment(
    exam_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(get_current_profile),
):
    # Step 1: Load the assessment and verify course access.
    user_client = current_user["client"]
    exam_id_string = str(exam_id)
    exam = get_exam_or_404(user_client, exam_id_string)
    course = get_course_or_404(user_client, exam["course_id"])

    role = profile.get("role")
    if role == "teacher":
        check_course_owner(course, profile)

    elif role == "student":
        ensure_student_enrolled(user_client, profile["id"], exam["course_id"])
        # Step 2: Hide draft assessments from students.
        if exam["status"] == "draft":
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Assessment not found",
            )

        computed_status = assessment_computed_status(exam)
        if computed_status == "scheduled":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Assessment is not open yet.",
            )

        if computed_status == "closed":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Assessment is already closed.",
            )

    else:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Student or teacher access required",
        )

    # Step 3: Check that an attachment exists.
    attachment_path = exam.get("attachment_url") or ""
    if len(attachment_path) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="This assessment has no attachment",
        )

    display_name = exam.get("attachment_name")
    if not display_name:
        display_name = os.path.basename(attachment_path)

    # Step 4: Create and return the signed URL.
    signed_url = create_signed_url(
        user_client,
        attachment_path,
        bucket=assessment_bucket,
        expires_in=signed_url_seconds,
    )

    return {
        "exam_id": exam_id_string,
        "file_name": display_name,
        "signed_url": signed_url,
        "expires_in": signed_url_seconds,
    }
