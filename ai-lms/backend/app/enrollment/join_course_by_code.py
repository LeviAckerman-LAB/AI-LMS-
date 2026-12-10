# ============================================
# FILE: join_course_by_code.py
# FOLDER: app/enrollment
#
# PURPOSE:
# Enrolls the current student in a course using a code.
#
# INPUT:
# Enrollment code, user, and student profile.
#
# PROCESS:
# Step 1: Hash the submitted code.
# Step 2: Call the database function that validates and enrolls.
# Step 3: Translate database errors into clear HTTP errors.
# Step 4: Return the enrollment and its course.
#
# OUTPUT:
# JoinCourseResponse with HTTP 201.
# ============================================

import logging

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.enrollment.hash_enrollment_code import hash_enrollment_code
from app.enrollment.models import JoinCourseRequest, JoinCourseResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/enrollments/join",
    response_model=JoinCourseResponse,
    status_code=status.HTTP_201_CREATED,
    tags=["Enrollment"],
)
def join_course_by_code(
    request: JoinCourseRequest,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_student),
):
    user_client = current_user["client"]
    code_hash = hash_enrollment_code(request.code)

    try:
        response = user_client.rpc(
            "join_course_with_code",
            {"p_code_hash": code_hash},
        ).execute()
    except APIError as error:
        error_message = error.message or ""
        logger.warning("Join course by code failed: %s", error_message)

        if "invalid_enrollment_code" in error_message:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="That enrollment code is not valid",
            )
        if "enrollment_closed" in error_message:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Enrollment for this course is closed",
            )
        if "enrollment_expired" in error_message:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="That enrollment code has expired",
            )
        if "course_full" in error_message:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This course is full",
            )
        if "already_enrolled" in error_message:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="You are already enrolled in this course",
            )
        if "student_access_required" in error_message:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Student access required",
            )

        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                "Could not join the course. "
                "Make sure migration 004 has been applied."
            ),
        )

    rows = response.data or []
    if len(rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The enrollment was not saved",
        )

    enrollment_row = rows[0]
    enrollment_id = enrollment_row["enrollment_id"]
    course_id = enrollment_row["course_id"]

    course_response = (
        user_client.table("courses")
        .select("*")
        .eq("id", course_id)
        .limit(1)
        .execute()
    )
    course_rows = course_response.data or []
    if len(course_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The course was enrolled but could not be loaded",
        )

    return {
        "enrollment_id": enrollment_id,
        "course": course_rows[0],
    }
