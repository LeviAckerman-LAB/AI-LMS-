# ============================================
# FILE: get_enrollment_code_status.py
# FOLDER: app/enrollment
#
# PURPOSE:
# Returns the current enrollment-code settings for a course.
#
# INPUT:
# Course UUID, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the course and verify teacher ownership.
# Step 2: Read the code hint and settings, never the full code.
# Step 3: Include the current enrollment count.
#
# OUTPUT:
# EnrollmentCodeStatus or HTTP 404 when no code exists.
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
from app.enrollment.models import EnrollmentCodeStatus

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/courses/{course_id}/enrollment-code",
    response_model=EnrollmentCodeStatus,
    tags=["Enrollment"],
)
def get_enrollment_code_status(
    course_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    user_client = current_user["client"]
    course_id_string = str(course_id)

    course = get_course_or_404(user_client, course_id_string)
    check_course_owner(course, profile)

    try:
        response = (
            user_client.table("course_enrollment_codes")
            .select("*")
            .eq("course_id", course_id_string)
            .limit(1)
            .execute()
        )
    except APIError as error:
        logger.warning("Load enrollment code failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                "Could not load the enrollment code. "
                "Make sure migration 004 has been applied."
            ),
        )

    rows = response.data or []
    enrolled_count = count_enrolled_students(user_client, course_id_string)

    if len(rows) == 0:
        return {
            "course_id": course_id_string,
            "has_code": False,
            "enrolled_count": enrolled_count,
        }

    row = rows[0]
    return {
        "course_id": course_id_string,
        "has_code": True,
        "code_hint": row.get("code_hint"),
        "is_open": row.get("is_open", False),
        "expires_at": row.get("expires_at"),
        "max_students": row.get("max_students"),
        "enrolled_count": enrolled_count,
        "created_at": row.get("created_at"),
        "updated_at": row.get("updated_at"),
    }
