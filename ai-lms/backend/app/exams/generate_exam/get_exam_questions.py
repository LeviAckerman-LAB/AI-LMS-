# ============================================
# FILE: get_exam_questions.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Loads saved questions for a teacher-owned exam draft.
#
# INPUT:
# User Supabase client and exam ID.
#
# PROCESS:
# Step 1: Query the saved questions.
# Step 2: Translate database errors.
# Step 3: Check that questions were found.
# Step 4: Return the questions in order.
#
# OUTPUT:
# A list of saved question dictionaries, or an HTTP error.
# ============================================

import logging

from fastapi import HTTPException, status
from postgrest.exceptions import APIError

logger = logging.getLogger(__name__)


def get_exam_questions(client, exam_id: str) -> list:
    # Step 1: Query the saved questions.
    try:
        response = (
            client.table("questions")
            .select(
                "id, exam_id, question_text, option_a, option_b, option_c, "
                "option_d, correct_option, explanation, points, order_number"
            )
            .eq("exam_id", exam_id)
            .order("order_number")
            .execute()
        )

    except APIError as error:
        error_message = error.message
        logger.warning("Load exam questions failed: %s", error_message)
        # Step 2: Translate database errors.
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load the generated questions",
        )

    question_rows = response.data

    # Step 3: Check that questions were found.
    if question_rows is None:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The generated questions could not be loaded",
        )

    if len(question_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The generated questions could not be loaded",
        )

    # Step 4: Return the questions in order.
    return question_rows
