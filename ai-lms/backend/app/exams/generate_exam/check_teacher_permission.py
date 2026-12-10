# ============================================
# FILE: check_teacher_permission.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Loads a lecture and checks that the teacher owns its course.
#
# INPUT:
# User Supabase client, teacher profile, and lecture ID.
#
# PROCESS:
# Step 1: Load the lecture visible to the caller.
# Step 2: Load the course that owns the lecture.
# Step 3: Check that the teacher owns the course.
# Step 4: Return the lecture and course.
#
# OUTPUT:
# Lecture and course dictionaries, or an HTTP error.
# ============================================

from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.lectures.get_lecture_or_404 import get_lecture_or_404


def check_teacher_permission(
    client,
    profile: dict,
    lecture_id: str,
) -> tuple[dict, dict]:
    # Step 1: Load the lecture visible to the caller.
    lecture = get_lecture_or_404(client, lecture_id)

    # Step 2: Load the course that owns the lecture.
    course_id = lecture["course_id"]
    course = get_course_or_404(client, course_id)

    # Step 3: Check that the teacher owns the course.
    check_course_owner(course, profile)

    # Step 4: Return the lecture and course.
    return lecture, course
