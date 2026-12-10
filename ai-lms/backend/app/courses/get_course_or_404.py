# ============================================
# FILE: get_course_or_404.py
# FOLDER: app/courses
#
# PURPOSE:
# Loads a course using the caller's Supabase client.
#
# INPUT:
# Supabase client and course ID.
#
# PROCESS:
# Step 1: Query the course by ID.
# Step 2: Handle query errors and missing rows.
# Step 3: Return the course.
#
# OUTPUT:
# Course dictionary or HTTP 404/500.
# ============================================

import logging

from fastapi import HTTPException, status
from postgrest.exceptions import APIError

logger = logging.getLogger(__name__)


def get_course_or_404(client, course_id: str) -> dict:
    # Step 1: Query the course by ID.
    try:
        response = (
            client.table("courses")
            .select("*")
            .eq("id", course_id)
            .limit(1)
            .execute()
        )
    except APIError as error:
        error_message = error.message
        logger.warning("Course lookup failed: %s", error_message)
        # Step 2: Handle query errors.
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not read course",
        )

    course_rows = response.data

    # Step 2: Handle missing rows.
    if course_rows is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Course not found",
        )

    if len(course_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Course not found",
        )

    # Step 3: Return the course.
    course_row = course_rows[0]
    return course_row
