# ============================================
# FILE: get_exam.py
# FOLDER: app/exams
#
# PURPOSE:
# Returns one exam to its teacher or an enrolled student.
#
# INPUT:
# Exam UUID, user, and current profile.
#
# PROCESS:
# Step 1: Load the exam visible through RLS.
# Step 2: Verify teacher ownership or student enrollment.
# Step 3: Hide drafts from students.
#
# OUTPUT:
# ExamSummary or an HTTP error.
# ============================================

from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status

from app.authentication.get_current_profile import get_current_profile
from app.authentication.get_current_user import get_current_user
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.attempt_expiry import assessment_computed_status
from app.exams.ensure_student_enrolled import ensure_student_enrolled
from app.exams.get_exam_or_404 import get_exam_or_404
from app.exams.models import ExamSummary

router = APIRouter()


@router.get("/exams/{exam_id}", response_model=ExamSummary, tags=["Exams"])
def get_exam(
    exam_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(get_current_profile),
):
    user_client = current_user["client"]
    exam = get_exam_or_404(user_client, str(exam_id))
    course_id = exam["course_id"]
    course = get_course_or_404(user_client, course_id)

    role = profile.get("role")
    if role == "teacher":
        check_course_owner(course, profile)
    elif role == "student":
        ensure_student_enrolled(user_client, profile["id"], course_id)
        if exam["status"] == "draft":
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Exam not found",
            )

    else:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Student or teacher access required",
        )

    exam["computed_status"] = assessment_computed_status(exam)
    if role == "student" and exam["computed_status"] == "scheduled":
        exam["attachment_url"] = None
        exam["attachment_name"] = None
        exam["attachment_type"] = None

    return exam
