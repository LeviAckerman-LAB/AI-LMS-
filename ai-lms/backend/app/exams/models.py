# ============================================
# FILE: models.py
# FOLDER: app/exams
#
# PURPOSE:
# Defines exam question, lifecycle, attempt, and result models.
#
# INPUT:
# Lecture text and exam JSON data.
#
# PROCESS:
# Step 1: Define safe student question fields.
# Step 2: Define teacher-only correct-answer fields.
# Step 3: Define attempt and result responses.
#
# OUTPUT:
# Validated API request and response data.
# ============================================

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, Field


class LectureTextResponse(BaseModel):

    lecture_id: str
    course_id: str
    page_count: int
    character_count: int
    truncated: bool
    text: str


class ExamSummary(BaseModel):

    id: str
    course_id: str
    title: str
    description: str
    status: str
    duration_minutes: int
    created_at: datetime | None = None
    updated_at: datetime | None = None


class ExamQuestionResponse(BaseModel):

    id: str
    exam_id: str
    question_text: str
    option_a: str
    option_b: str
    option_c: str
    option_d: str
    points: int
    order_number: int
    correct_option: str | None = None
    explanation: str | None = None


class ExamStatusUpdate(BaseModel):

    status: str = Field(pattern="^(published|closed)$")


class SavedAnswer(BaseModel):

    question_id: str
    selected_option: str | None = None


class ExamAttemptStart(BaseModel):

    attempt_id: str
    exam_id: str
    exam_title: str
    course_id: str
    duration_minutes: int
    started_at: datetime | None = None
    questions: list[ExamQuestionResponse]
    saved_answers: list[SavedAnswer] = []


class AnswerInput(BaseModel):

    question_id: UUID
    selected_option: str | None = Field(default=None, pattern="^[ABCD]$")


class SaveAnswersRequest(BaseModel):

    answers: list[AnswerInput] = Field(min_length=1)


class SaveAnswersResponse(BaseModel):

    message: str
    saved_count: int


class AttemptReviewAnswer(BaseModel):

    question_id: str
    question_text: str
    option_a: str
    option_b: str
    option_c: str
    option_d: str
    selected_option: str | None = None
    correct_option: str
    is_correct: bool | None = None
    explanation: str = ""
    points: int
    order_number: int


class AttemptResult(BaseModel):

    attempt_id: str
    exam_id: str
    exam_title: str
    course_id: str
    course_title: str
    status: str
    score: int | None = None
    total_points: int | None = None
    started_at: datetime | None = None
    submitted_at: datetime | None = None
    answers: list[AttemptReviewAnswer] = []


class TeacherExamResult(BaseModel):

    attempt_id: str
    student_id: str
    full_name: str
    email: str | None = None
    status: str
    score: int | None = None
    total_points: int | None = None
    submitted_at: datetime | None = None


class MyExamResult(BaseModel):

    attempt_id: str
    exam_id: str
    exam_title: str
    course_id: str
    course_title: str
    status: str
    score: int | None = None
    total_points: int | None = None
    submitted_at: datetime | None = None
