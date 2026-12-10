# ============================================
# FILE: enroll_student.py
# FOLDER: app/enrollment
#
# PURPOSE:
# Enrolls the current student in a course.
#
# INPUT:
# Course UUID, current user, and student profile.
#
# PROCESS:
# Step 1: Check that the course exists.
# Step 2: Insert the enrollment.
# Step 3: Handle duplicates and return the row.
#
# OUTPUT:
# EnrollmentResponse with HTTP 201.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.courses.get_course_or_404 import get_course_or_404
from app.enrollment.models import EnrollmentResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/courses/{course_id}/enroll",
    name="enroll_in_course",
    response_model=EnrollmentResponse,
    status_code=status.HTTP_201_CREATED,
    tags=["Courses"],
)
def enroll_student(
    course_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_student),
):
    # Step 1: Check that the course exists.
    user_client = current_user["client"]
    course_id_string = str(course_id)
    get_course_or_404(user_client, course_id_string)

    # Step 2: Insert the enrollment.
    new_enrollment = {
        "course_id": course_id_string,
        "student_id": profile["id"],
    }

    try:
        response = user_client.table("enrollments").insert(new_enrollment).execute()
    except APIError as error:
        error_code = error.code
        error_message = error.message

        # Step 3: Handle duplicates and other errors.
        if error_code == "23505":
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="You are already enrolled in this course",
            )
        else:
            logger.warning("Enroll failed: %s", error_message)
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Could not enroll in course",
            )

    enrollment_rows = response.data
    if enrollment_rows is None:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Enrollment was not saved",
        )

    if len(enrollment_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Enrollment was not saved",
        )

    enrollment_row = enrollment_rows[0]
    return enrollment_row
