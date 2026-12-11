# ============================================
# FILE: list_course_exams.py
# FOLDER: app/exams
#
# PURPOSE:
# Lists exams in a course for its teacher or enrolled students.
#
# INPUT:
# Course UUID, user, and current profile.
#
# PROCESS:
# Step 1: Verify teacher ownership or student enrollment.
# Step 2: Teachers see every status; students see published/closed.
# Step 3: Return exams newest first.
#
# OUTPUT:
# List of ExamSummary models.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_profile import get_current_profile
from app.authentication.get_current_user import get_current_user
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.exams.attempt_expiry import assessment_computed_status
from app.exams.ensure_student_enrolled import ensure_student_enrolled
from app.exams.models import ExamSummary

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/courses/{course_id}/exams",
    response_model=list[ExamSummary],
    tags=["Exams"],
)
@router.get(
    "/courses/{course_id}/assessments",
    response_model=list[ExamSummary],
    tags=["Exams"],
)
def list_course_exams(
    course_id: UUID,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(get_current_profile),
):
    user_client = current_user["client"]
    course_id_string = str(course_id)
    course = get_course_or_404(user_client, course_id_string)

    role = profile.get("role")
    if role == "teacher":
        check_course_owner(course, profile)
    elif role == "student":
        ensure_student_enrolled(user_client, profile["id"], course_id_string)
    else:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Student or teacher access required",
        )

    try:
        query = (
            user_client.table("exams")
            .select("*")
            .eq("course_id", course_id_string)
        )
        if role == "student":
            query = query.in_("status", ["published", "closed"])

        response = query.order("created_at", desc=True).execute()
        rows = response.data or []

        results = []
        for row in rows:
            computed_status = assessment_computed_status(row)
            row["computed_status"] = computed_status

            if role == "student" and computed_status == "scheduled":
                row["attachment_url"] = None
                row["attachment_name"] = None
                row["attachment_type"] = None

            results.append(row)

        return results
    except APIError as error:
        logger.warning("List course exams failed: %s", error.message)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Could not load exams",
        )
