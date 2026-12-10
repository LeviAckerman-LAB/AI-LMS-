# ============================================
# FILE: create_enrollment_code.py
# FOLDER: app/enrollment
#
# PURPOSE:
# Creates or regenerates a course enrollment code.
#
# INPUT:
# Course UUID, optional settings, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the course and verify teacher ownership.
# Step 2: Generate a new code and store only its hash.
# Step 3: Return the plaintext code once so it can be shared.
#
# OUTPUT:
# EnrollmentCodeResponse with HTTP 201.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.enrollment.count_enrolled_students import count_enrolled_students
from app.enrollment.generate_enrollment_code import generate_enrollment_code
from app.enrollment.hash_enrollment_code import hash_enrollment_code
from app.enrollment.models import EnrollmentCodeResponse, EnrollmentCodeSettings

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/courses/{course_id}/enrollment-code",
    response_model=EnrollmentCodeResponse,
    status_code=status.HTTP_201_CREATED,
    tags=["Enrollment"],
)
def create_enrollment_code(
    course_id: UUID,
    request: EnrollmentCodeSettings,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    user_client = current_user["client"]
    course_id_string = str(course_id)

    course = get_course_or_404(user_client, course_id_string)
    check_course_owner(course, profile)

    code = generate_enrollment_code()
    code_hash = hash_enrollment_code(code)
    code_hint = code[-4:]

    code_row = {
        "course_id": course_id_string,
        "code_hash": code_hash,
        "code_hint": code_hint,
        "is_open": request.is_open,
        "expires_at": request.expires_at.isoformat() if request.expires_at else None,
        "max_students": request.max_students,
    }

    try:
        existing_response = (
            user_client.table("course_enrollment_codes")
            .select("id")
            .eq("course_id", course_id_string)
            .limit(1)
            .execute()
        )
        existing_rows = existing_response.data or []

        if len(existing_rows) == 0:
            response = (
                user_client.table("course_enrollment_codes")
                .insert(code_row)
                .execute()
            )
        else:
            response = (
                user_client.table("course_enrollment_codes")
                .update(code_row)
                .eq("course_id", course_id_string)
                .execute()
            )
    except APIError as error:
        logger.warning("Save enrollment code failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                "Could not save the enrollment code. "
                "Make sure migration 004 has been applied."
            ),
        )

    saved_rows = response.data or []
    if len(saved_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The enrollment code was not saved",
        )

    saved_row = saved_rows[0]
    enrolled_count = count_enrolled_students(user_client, course_id_string)

    return {
        "course_id": course_id_string,
        "code": code,
        "code_hint": saved_row.get("code_hint", code_hint),
        "is_open": saved_row.get("is_open", request.is_open),
        "expires_at": saved_row.get("expires_at"),
        "max_students": saved_row.get("max_students"),
        "enrolled_count": enrolled_count,
        "created_at": saved_row.get("created_at"),
        "updated_at": saved_row.get("updated_at"),
    }
