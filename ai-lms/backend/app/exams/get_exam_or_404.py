# ============================================
# FILE: get_exam_or_404.py
# FOLDER: app/exams
#
# PURPOSE:
# Loads one exam visible through the user's Supabase client.
#
# INPUT:
# A user Supabase client and an exam ID.
#
# PROCESS:
# Step 1: Query the exam row.
# Step 2: Return HTTP 404 when it is missing or hidden by RLS.
#
# OUTPUT:
# The exam row or an HTTP 404 error.
# ============================================

import logging

from fastapi import HTTPException, status
from postgrest.exceptions import APIError

logger = logging.getLogger(__name__)


def get_exam_or_404(user_client, exam_id: str) -> dict:
    try:
        response = (
            user_client.table("exams")
            .select("*")
            .eq("id", exam_id)
            .limit(1)
            .execute()
        )
    except APIError as error:
        logger.warning("Exam lookup failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load the exam",
        )

    rows = response.data or []
    if len(rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Exam not found",
        )

    return rows[0]
