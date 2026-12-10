# ============================================
# FILE: check_course_owner.py
# FOLDER: app/courses
#
# PURPOSE:
# Checks that a teacher owns the course.
#
# INPUT:
# Course and profile dictionaries.
#
# PROCESS:
# Step 1: Compare teacher_id with the profile ID.
# Step 2: Reject access when they differ.
#
# OUTPUT:
# None, or HTTP 403.
# ============================================

from fastapi import HTTPException, status


def check_course_owner(course: dict, profile: dict) -> None:
    # Step 1: Compare teacher_id with the profile ID.
    course_teacher_id = course.get("teacher_id")
    profile_user_id = profile.get("id")

    # Step 2: Reject access when they differ.
    if course_teacher_id == profile_user_id:
        return

    else:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You can only modify your own courses",
        )
