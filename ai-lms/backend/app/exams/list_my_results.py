# ============================================
# FILE: list_my_results.py
# FOLDER: app/exams
#
# PURPOSE:
# Lists the current student's exam attempts and scores.
#
# INPUT:
# User and student profile.
#
# PROCESS:
# Step 1: Load all attempts for the student.
# Step 2: Load the related exams and courses.
# Step 3: Return attempt summaries newest first.
#
# OUTPUT:
# List of MyExamResult models.
# ============================================

import logging

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.exams.models import MyExamResult

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/my-results",
    response_model=list[MyExamResult],
    tags=["Exams"],
)
def list_my_results(
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_student),
):
    user_client = current_user["client"]

    try:
        attempt_response = (
            user_client.table("exam_attempts")
            .select("*")
            .eq("student_id", profile["id"])
            .order("started_at", desc=True)
            .execute()
        )
    except APIError as error:
        logger.warning("List my results failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load your results",
        )

    attempts = attempt_response.data or []
    if len(attempts) == 0:
        return []

    exam_ids = []
    for attempt in attempts:
        exam_ids.append(attempt["exam_id"])

    exam_response = (
        user_client.table("exams")
        .select("*")
        .in_("id", exam_ids)
        .execute()
    )
    exams_by_id = {}
    course_ids = []
    for row in exam_response.data or []:
        exams_by_id[row["id"]] = row
        course_ids.append(row["course_id"])

    courses_by_id = {}
    if len(course_ids) > 0:
        course_response = (
            user_client.table("courses")
            .select("*")
            .in_("id", course_ids)
            .execute()
        )
        for row in course_response.data or []:
            courses_by_id[row["id"]] = row

    results = []
    for attempt in attempts:
        exam = exams_by_id.get(attempt["exam_id"], {})
        course = courses_by_id.get(exam.get("course_id", ""), {})
        total_points = attempt.get("total_points")
        max_score = attempt.get("max_score")
        if max_score is None:
            max_score = total_points
        submission_file_url = attempt.get("submission_file_url")
        results.append({
            "attempt_id": attempt["id"],
            "exam_id": attempt["exam_id"],
            "exam_title": exam.get("title", "Exam"),
            "course_id": exam.get("course_id", ""),
            "course_title": course.get("title", "Course"),
            "status": attempt["status"],
            "score": attempt.get("score"),
            "max_score": max_score,
            "total_points": total_points,
            "teacher_feedback": attempt.get("teacher_feedback"),
            "graded_at": attempt.get("graded_at"),
            "has_submission_file": bool(submission_file_url),
            "submitted_at": attempt.get("submitted_at"),
            "submission_file_url": submission_file_url,
            "submission_file_name": attempt.get("submission_file_name"),
        })

    return results
