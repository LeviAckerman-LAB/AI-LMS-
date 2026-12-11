# ============================================
# FILE: models.py
# FOLDER: app/lectures
# PURPOSE:
# Defines lecture update, response, and download models.
#
# INPUT:
# Request JSON and lecture data.
#
# OUTPUT:
# Validated API data.
#
# PROCESS:
# 1. Define editable fields.
# 2. Define lecture and download response fields.
# ============================================

from datetime import datetime

from pydantic import BaseModel, Field


class LectureUpdate(BaseModel):

    title: str | None = Field(default=None, min_length=1, max_length=200)
    description: str | None = Field(default=None, max_length=2000)


class LectureResponse(BaseModel):

    id: str
    course_id: str
    title: str
    description: str
    file_path: str
    file_type: str = "pdf"
    mime_type: str | None = None
    created_at: datetime | None = None
    updated_at: datetime | None = None


class LectureDownload(BaseModel):

    lecture_id: str
    file_path: str
    signed_url: str
    expires_in: int
