# ============================================
# FILE: models.py
# FOLDER: app/enrollment
# PURPOSE:
# Defines enrollment and enrollment-code models.
#
# INPUT:
# Enrollment and student data.
#
# OUTPUT:
# Validated API requests and responses.
#
# PROCESS:
# 1. Define saved enrollment fields.
# 2. Define enrolled student fields.
# 3. Define enrollment-code request and response fields.
# ============================================

from datetime import datetime

from pydantic import BaseModel, Field

from app.courses.models import CourseResponse


class EnrollmentResponse(BaseModel):
    id: str
    course_id: str
    student_id: str
    enrolled_at: datetime | None = None


class EnrolledStudent(BaseModel):
    enrollment_id: str
    student_id: str
    full_name: str
    email: str | None = None
    enrolled_at: datetime | None = None


class EnrollmentCodeSettings(BaseModel):
    is_open: bool = True
    expires_at: datetime | None = None
    max_students: int | None = Field(default=None, gt=0)


class EnrollmentCodeResponse(BaseModel):
    course_id: str
    code: str
    code_hint: str
    is_open: bool
    expires_at: datetime | None = None
    max_students: int | None = None
    enrolled_count: int
    created_at: datetime | None = None
    updated_at: datetime | None = None


class EnrollmentCodeStatus(BaseModel):
    course_id: str
    has_code: bool
    code_hint: str | None = None
    is_open: bool = False
    expires_at: datetime | None = None
    max_students: int | None = None
    enrolled_count: int = 0
    created_at: datetime | None = None
    updated_at: datetime | None = None


class JoinCourseRequest(BaseModel):
    code: str = Field(min_length=4, max_length=40)


class JoinCourseResponse(BaseModel):
    enrollment_id: str
    course: CourseResponse
