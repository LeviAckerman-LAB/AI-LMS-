# ============================================
# FILE: get_lecture_or_404.py
# FOLDER: app/lectures
#
# PURPOSE:
# Loads a lecture visible to the current user.
#
# INPUT:
# User client and lecture ID.
#
# PROCESS:
# Step 1: Query the lecture by ID.
# Step 2: Handle errors and missing rows.
# Step 3: Return the lecture.
#
# OUTPUT:
# Lecture dictionary or HTTP 404/500.
# ============================================

import logging

from fastapi import HTTPException, status
from postgrest.exceptions import APIError

logger = logging.getLogger(__name__)


def get_lecture_or_404(client, lecture_id: str) -> dict:
    # Step 1: Query the lecture by ID.
    try:
        response = (
            client.table("lectures")
            .select("*")
            .eq("id", lecture_id)
            .limit(1)
            .execute()
        )
    except APIError as error:
        error_message = error.message
        logger.warning("Lecture lookup failed: %s", error_message)
        # Step 2: Handle errors.
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not read lecture",
        )

    lecture_rows = response.data

    # Step 2: Handle missing rows.
    if lecture_rows is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Lecture not found",
        )

    if len(lecture_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Lecture not found",
        )

    # Step 3: Return the lecture.
    lecture_row = lecture_rows[0]
    return lecture_row
