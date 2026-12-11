# ============================================
# FILE: build_attempt_result.py
# FOLDER: app/exams
#
# PURPOSE:
# Builds a complete, role-safe attempt result response.
#
# INPUT:
# User client, attempt row, and whether review answers are needed.
#
# PROCESS:
# Step 1: Load the exam and course titles.
# Step 2: Load the reviewed answers from the secure database function.
# Step 3: Combine everything into one response dictionary.
#
# OUTPUT:
# A dictionary matching AttemptResult.
# ============================================

import logging

from postgrest.exceptions import APIError

logger = logging.getLogger(__name__)


def build_attempt_result(
    user_client,
    attempt: dict,
    include_answers: bool,
) -> dict:
    exam_response = (
        user_client.table("exams")
        .select("*")
        .eq("id", attempt["exam_id"])
        .limit(1)
        .execute()
    )
    exam_rows = exam_response.data or []
    exam = exam_rows[0] if len(exam_rows) > 0 else {}

    course_response = (
        user_client.table("courses")
        .select("*")
        .eq("id", exam.get("course_id", ""))
        .limit(1)
        .execute()
    )
    course_rows = course_response.data or []
    course = course_rows[0] if len(course_rows) > 0 else {}

    answers = []
    if include_answers:
        try:
            review_response = user_client.rpc(
                "get_attempt_review",
                {"p_attempt_id": attempt["id"]},
            ).execute()
            answers = review_response.data or []
        except APIError as error:
            logger.warning("Load attempt review failed: %s", error.message)

    return {
        "attempt_id": attempt["id"],
        "exam_id": attempt["exam_id"],
        "exam_title": exam.get("title", "Assessment"),
        "course_id": exam.get("course_id", ""),
        "course_title": course.get("title", "Course"),
        "status": attempt["status"],
        "assessment_type": exam.get("assessment_type", "exam"),
        "score": attempt.get("score"),
        "total_points": attempt.get("total_points"),
        "started_at": attempt.get("started_at"),
        "submitted_at": attempt.get("submitted_at"),
        "submission_file_url": attempt.get("submission_file_url"),
        "submission_file_name": attempt.get("submission_file_name"),
        "answers": answers,
    }
