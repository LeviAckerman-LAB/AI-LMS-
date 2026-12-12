# ============================================
# FILE: list_exam_results.py
# FOLDER: app/exams
#
# PURPOSE:
# Lists every student attempt for a teacher's exam.
#
# INPUT:
# Exam UUID, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the exam and verify course ownership.
# Step 2: Fetch attempts and matching student profiles.
# Step 3: Return scores and submission times.
#
# OUTPUT:
# List of TeacherExamResult models.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.get_exam_or_404 import get_exam_or_404
from app.exams.models import TeacherExamResult

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/exams/{exam_id}/results",
    response_model=list[TeacherExamResult],
    tags=["Exams"],
)
def list_exam_results(
    exam_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    user_client = current_user["client"]
    exam_id_string = str(exam_id)

    exam = get_exam_or_404(user_client, exam_id_string)
    course = get_course_or_404(user_client, exam["course_id"])
    check_course_owner(course, profile)

    try:
        attempt_response = (
            user_client.table("exam_attempts")
            .select("*")
            .eq("exam_id", exam_id_string)
            .execute()
        )
    except APIError as error:
        logger.warning("List exam results failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load exam results",
        )

    attempts = attempt_response.data or []
    if len(attempts) == 0:
        return []

    student_ids = []
    for attempt in attempts:
        student_ids.append(attempt["student_id"])

    try:
        profile_response = (
            user_client.table("profiles")
            .select("id, full_name, email")
            .in_("id", student_ids)
            .execute()
        )
    except APIError as error:
        logger.warning("Load result profiles failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load student profiles",
        )

    profiles_by_id = {}
    for row in profile_response.data or []:
        profiles_by_id[row["id"]] = row

    results = []
    for attempt in attempts:
        student = profiles_by_id.get(attempt["student_id"], {})
        total_points = attempt.get("total_points")
        max_score = attempt.get("max_score")
        if max_score is None:
            max_score = total_points
        submission_file_url = attempt.get("submission_file_url")
        results.append({
            "attempt_id": attempt["id"],
            "student_id": attempt["student_id"],
            "full_name": student.get("full_name", ""),
            "email": student.get("email"),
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
