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
    computed_status: str | None = None
    duration_minutes: int
    assessment_type: str = "exam"
    creation_mode: str = "ai"
    attachment_url: str | None = None
    attachment_name: str | None = None
    attachment_type: str | None = None
    time_limit_minutes: int = 30
    available_from: datetime | None = None
    due_at: datetime | None = None
    instructions: str | None = None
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

    status: str = Field(pattern="^(draft|published|closed)$")


class SavedAnswer(BaseModel):

    question_id: str
    selected_option: str | None = None


class ExamAttemptStart(BaseModel):

    attempt_id: str
    exam_id: str
    exam_title: str
    course_id: str
    duration_minutes: int
    time_limit_minutes: int = 30
    assessment_type: str = "exam"
    creation_mode: str = "ai"
    instructions: str | None = None
    attachment_url: str | None = None
    attachment_name: str | None = None
    attachment_type: str | None = None
    expires_at: datetime | None = None
    remaining_seconds: int | None = None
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
    assessment_type: str = "exam"
    score: float | None = None
    max_score: float | None = None
    total_points: float | None = None
    percentage: float | None = None
    teacher_feedback: str | None = None
    graded_at: datetime | None = None
    has_submission_file: bool = False
    started_at: datetime | None = None
    submitted_at: datetime | None = None
    submission_file_url: str | None = None
    submission_file_name: str | None = None
    answers: list[AttemptReviewAnswer] = []


class TeacherExamResult(BaseModel):

    attempt_id: str
    student_id: str
    full_name: str
    email: str | None = None
    status: str
    score: float | None = None
    max_score: float | None = None
    total_points: float | None = None
    teacher_feedback: str | None = None
    graded_at: datetime | None = None
    has_submission_file: bool = False
    submitted_at: datetime | None = None
    submission_file_url: str | None = None
    submission_file_name: str | None = None


class AssessmentAttachmentDownload(BaseModel):

    exam_id: str
    file_name: str
    signed_url: str
    expires_in: int


class AttemptSubmissionDownload(BaseModel):

    attempt_id: str
    file_name: str
    signed_url: str
    expires_in: int


class MyExamResult(BaseModel):

    attempt_id: str
    exam_id: str
    exam_title: str
    course_id: str
    course_title: str
    status: str
    score: float | None = None
    max_score: float | None = None
    total_points: float | None = None
    teacher_feedback: str | None = None
    graded_at: datetime | None = None
    has_submission_file: bool = False
    submitted_at: datetime | None = None
    submission_file_url: str | None = None
    submission_file_name: str | None = None


class GradeAttemptRequest(BaseModel):

    score: float
    max_score: float
    feedback: str | None = None
