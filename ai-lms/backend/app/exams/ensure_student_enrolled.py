# ============================================
# FILE: ensure_student_enrolled.py
# FOLDER: app/exams
#
# PURPOSE:
# Confirms that the current student is enrolled in a course.
#
# INPUT:
# A user Supabase client, student ID, and course ID.
#
# PROCESS:
# Step 1: Query for the student's enrollment.
# Step 2: Return HTTP 403 when the course is not joined.
#
# OUTPUT:
# None, or an HTTP 403 error.
# ============================================

import logging

from fastapi import HTTPException, status
from postgrest.exceptions import APIError

logger = logging.getLogger(__name__)


def ensure_student_enrolled(
    user_client,
    student_id: str,
    course_id: str,
) -> None:
    try:
        response = (
            user_client.table("enrollments")
            .select("id")
            .eq("course_id", course_id)
            .eq("student_id", student_id)
            .limit(1)
            .execute()
        )
    except APIError as error:
        logger.warning("Enrollment lookup failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not check course access",
        )

    rows = response.data or []
    if len(rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Join this course before opening its exams",
        )
