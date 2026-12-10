# ============================================
# FILE: list_enrolled_students.py
# FOLDER: app/enrollment
#
# PURPOSE:
# Lists students enrolled in a teacher's course.
#
# INPUT:
# Course UUID, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the course and verify ownership.
# Step 2: Fetch enrollments and matching profiles.
# Step 3: Combine the rows and return student details.
#
# OUTPUT:
# List of EnrolledStudent models.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.enrollment.models import EnrolledStudent

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/courses/{course_id}/students",
    response_model=list[EnrolledStudent], tags=["Courses"],
)
def list_enrolled_students(
    course_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    # Step 1: Load the course and verify ownership.
    user_client = current_user["client"]
    course_id_string = str(course_id)
    course = get_course_or_404(user_client, course_id_string)
    check_course_owner(course, profile)

    # Step 2: Fetch enrollments and matching profiles.
    try:
        enrollment_response = (
            user_client.table("enrollments")
            .select("id, student_id, enrolled_at")
            .eq("course_id", course_id_string)
            .execute()
        )
    except APIError as error:
        error_message = error.message
        logger.warning("List enrollments failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load enrolled students",
        )

    enrollments = enrollment_response.data
    if enrollments is None:
        enrollments = []

    if len(enrollments) == 0:
        return []

    student_ids = []
    for enrollment in enrollments:
        student_id = enrollment["student_id"]
        student_ids.append(student_id)

    try:
        profile_response = (
            user_client.table("profiles")
            .select("id, full_name, email")
            .in_("id", student_ids)
            .execute()
        )
    except APIError as error:
        error_message = error.message
        logger.warning("List student profiles failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load student profiles",
        )

    profile_rows = profile_response.data
    if profile_rows is None:
        profile_rows = []

    profiles_by_id = {}
    for row in profile_rows:
        row_id = row["id"]
        profiles_by_id[row_id] = row

    # Step 3: Combine the rows and return student details.
    results = []
    for enrollment in enrollments:
        student_id = enrollment["student_id"]
        student = profiles_by_id.get(student_id, {})

        result = {
            "enrollment_id": enrollment["id"],
            "student_id": student_id,
            "full_name": student.get("full_name", ""),
            "email": student.get("email"),
            "enrolled_at": enrollment["enrolled_at"],
        }
        results.append(result)

    return results
