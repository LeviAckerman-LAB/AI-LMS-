# ============================================
# FILE: update_enrollment_code.py
# FOLDER: app/enrollment
#
# PURPOSE:
# Opens, closes, or updates limits for an enrollment code.
#
# INPUT:
# Course UUID, settings, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the course and verify teacher ownership.
# Step 2: Update only the shared settings, not the code itself.
# Step 3: Return the updated status without the full code.
#
# OUTPUT:
# EnrollmentCodeStatus or an HTTP error.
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
from app.enrollment.models import EnrollmentCodeSettings, EnrollmentCodeStatus

logger = logging.getLogger(__name__)
router = APIRouter()


@router.put(
    "/courses/{course_id}/enrollment-code",
    response_model=EnrollmentCodeStatus,
    tags=["Enrollment"],
)
def update_enrollment_code(
    course_id: UUID,
    request: EnrollmentCodeSettings,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    user_client = current_user["client"]
    course_id_string = str(course_id)

    course = get_course_or_404(user_client, course_id_string)
    check_course_owner(course, profile)

    settings_row = {
        "is_open": request.is_open,
        "expires_at": request.expires_at.isoformat() if request.expires_at else None,
        "max_students": request.max_students,
    }

    try:
        response = (
            user_client.table("course_enrollment_codes")
            .update(settings_row)
            .eq("course_id", course_id_string)
            .execute()
        )
    except APIError as error:
        logger.warning("Update enrollment code failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                "Could not update the enrollment code. "
                "Make sure migration 004 has been applied."
            ),
        )

    rows = response.data or []
    if len(rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Create an enrollment code before changing its settings",
        )

    row = rows[0]
    enrolled_count = count_enrolled_students(user_client, course_id_string)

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
