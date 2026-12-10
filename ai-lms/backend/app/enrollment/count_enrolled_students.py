# ============================================
# FILE: count_enrolled_students.py
# FOLDER: app/enrollment
#
# PURPOSE:
# Counts the students currently enrolled in a course.
#
# INPUT:
# A user Supabase client and a course ID.
#
# PROCESS:
# Step 1: Ask Supabase for the exact enrollment count.
# Step 2: Return zero when no count is available.
#
# OUTPUT:
# An integer enrollment count.
# ============================================

def count_enrolled_students(user_client, course_id: str) -> int:
    response = (
        user_client.table("enrollments")
        .select("id", count="exact")
        .eq("course_id", course_id)
        .execute()
    )
    if response.count is None:
        return 0
    return response.count
