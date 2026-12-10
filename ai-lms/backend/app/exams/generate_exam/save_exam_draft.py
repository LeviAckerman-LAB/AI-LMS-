# ============================================
# FILE: save_exam_draft.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Saves a generated exam and its questions as a draft.
#
# INPUT:
# User Supabase client, lecture, questions, difficulty, and count.
#
# PROCESS:
# Step 1: Build the exam row with draft status.
# Step 2: Insert the exam.
# Step 3: Build and insert the question rows.
# Step 4: Remove the exam if saving questions fails.
# Step 5: Return the saved exam row.
#
# OUTPUT:
# The saved draft exam dictionary, or an HTTP error.
# ============================================

import logging

from fastapi import HTTPException, status
from postgrest.exceptions import APIError

logger = logging.getLogger(__name__)


def delete_partial_exam_draft(client, exam_id: str) -> None:
    """Best-effort cleanup if saving questions for a draft exam fails."""
    try:
        exams_table = client.table("exams")
        exams_table.delete().eq("id", exam_id).execute()

    except APIError:
        logger.warning("Could not remove the partial exam draft")


def save_exam_draft(
    client,
    lecture: dict,
    questions: list,
    difficulty: str,
    number_of_questions: int,
) -> dict:
    # Step 1: Build the exam row with draft status.
    lecture_title = lecture["title"]
    exam_title = f"{lecture_title} - AI Draft Exam"
    exam_description = (
        f"AI-generated draft from lecture '{lecture_title}'. "
        f"Difficulty: {difficulty}. "
        f"Requested questions: {number_of_questions}."
    )

    exam_row = {
        "course_id": lecture["course_id"],
        "title": exam_title,
        "description": exam_description,
        "status": "draft",
    }

    # Step 2: Insert the exam.
    try:
        exam_response = client.table("exams").insert(exam_row).execute()

    except APIError as error:
        error_message = error.message
        logger.warning("Save exam draft failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not save the exam draft",
        )

    exam_rows = exam_response.data
    if exam_rows is None:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The exam draft was not created",
        )

    if len(exam_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The exam draft was not created",
        )

    saved_exam = exam_rows[0]
    exam_id = saved_exam["id"]

    # Step 3: Build and insert the question rows.
    question_rows = []
    order_number = 1

    for question in questions:
        question_row = {
            "exam_id": exam_id,
            "question_text": question["question_text"],
            "option_a": question["option_a"],
            "option_b": question["option_b"],
            "option_c": question["option_c"],
            "option_d": question["option_d"],
            "correct_option": question["correct_option"],
            "explanation": question["explanation"],
            "points": 1,
            "order_number": order_number,
        }
        question_rows.append(question_row)
        order_number = order_number + 1

    try:
        question_response = client.table("questions").insert(question_rows).execute()

    except APIError as error:
        error_message = error.message
        logger.warning("Save exam questions failed: %s", error_message)

        # Step 4: Remove the exam if saving questions fails.
        delete_partial_exam_draft(client, exam_id)

        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not save the generated questions",
        )

    question_data = question_response.data
    if question_data is None:
        # Step 4: Remove the exam if saving questions fails.
        delete_partial_exam_draft(client, exam_id)

        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The generated questions were not saved",
        )

    if len(question_data) == 0:
        # Step 4: Remove the exam if saving questions fails.
        delete_partial_exam_draft(client, exam_id)

        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="The generated questions were not saved",
        )

    # Step 5: Return the saved exam row.
    return saved_exam
