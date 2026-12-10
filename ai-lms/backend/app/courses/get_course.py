# ============================================
# FILE: get_course.py
# FOLDER: app/courses
#
# PURPOSE:
# Returns one course visible to the current user.
#
# INPUT:
# Course UUID and authenticated user.
#
# PROCESS:
# Step 1: Convert the UUID to a string.
# Step 2: Load and return the course.
#
# OUTPUT:
# CourseResponse or a lookup error.
# ============================================

from uuid import UUID

from fastapi import APIRouter, Depends

from app.authentication.get_current_user import get_current_user
from app.courses.get_course_or_404 import get_course_or_404
from app.courses.models import CourseResponse

router = APIRouter()


@router.get("/courses/{course_id}", response_model=CourseResponse, tags=["Courses"])
def get_course(
    course_id: UUID,
    current_user: dict = Depends(get_current_user),
):
    # Step 1: Convert the UUID to a string.
    course_id_string = str(course_id)
    # Step 2: Load and return the course.
    user_client = current_user["client"]
    course = get_course_or_404(user_client, course_id_string)
    return course
