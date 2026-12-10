# ============================================
# FILE: get_lecture.py
# FOLDER: app/lectures
#
# PURPOSE:
# Returns one visible lecture.
#
# INPUT:
# Lecture UUID and authenticated user.
#
# PROCESS:
# Step 1: Convert the lecture UUID to a string.
# Step 2: Load and return the lecture.
#
# OUTPUT:
# LectureResponse or a lookup error.
# ============================================

from uuid import UUID

from fastapi import APIRouter, Depends

from app.authentication.get_current_user import get_current_user
from app.lectures.get_lecture_or_404 import get_lecture_or_404
from app.lectures.models import LectureResponse

router = APIRouter()


@router.get("/lectures/{lecture_id}", response_model=LectureResponse, tags=["Lectures"])
def get_lecture(
    lecture_id: UUID,
    current_user: dict = Depends(get_current_user),
):
    # Step 1: Convert the lecture UUID to a string.
    lecture_id_string = str(lecture_id)
    # Step 2: Load and return the lecture.
    user_client = current_user["client"]
    lecture = get_lecture_or_404(user_client, lecture_id_string)
    return lecture
