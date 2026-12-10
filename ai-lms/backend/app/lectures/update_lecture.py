# ============================================
# FILE: update_lecture.py
# FOLDER: app/lectures
#
# PURPOSE:
# Updates lecture details for the course owner.
#
# INPUT:
# Lecture UUID, update request, user, and teacher profile.
#
# PROCESS:
# Step 1: Load the lecture and check course ownership.
# Step 2: Collect supplied changes.
# Step 3: Save and return the lecture.
#
# OUTPUT:
# LectureResponse or an HTTP error.
# ============================================

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.courses.check_course_owner import check_course_owner
from app.courses.get_course_or_404 import get_course_or_404
from app.lectures.get_lecture_or_404 import get_lecture_or_404
from app.lectures.models import LectureResponse, LectureUpdate

logger = logging.getLogger(__name__)
router = APIRouter()


@router.put("/lectures/{lecture_id}", response_model=LectureResponse, tags=["Lectures"])
def update_lecture(
    lecture_id: UUID,
    request: LectureUpdate,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    # Step 1: Load the lecture and check course ownership.
    user_client = current_user["client"]
    lecture_id_string = str(lecture_id)
    lecture = get_lecture_or_404(user_client, lecture_id_string)
    course_id = lecture["course_id"]
    course = get_course_or_404(user_client, course_id)
    check_course_owner(course, profile)

    # Step 2: Collect supplied changes.
    changes = {}
    if request.title is not None:
        changes["title"] = request.title

    if request.description is not None:
        changes["description"] = request.description

    if len(changes) == 0:
        return lecture

    # Step 3: Save and return the lecture.
    try:
        response = (
            user_client.table("lectures")
            .update(changes)
            .eq("id", lecture_id_string)
            .execute()
        )
    except APIError as error:
        error_message = error.message
        logger.warning("Update lecture failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not update lecture",
        )

    updated_rows = response.data
    if updated_rows is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Lecture not found",
        )

    if len(updated_rows) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Lecture not found",
        )

    updated_lecture = updated_rows[0]
    return updated_lecture
