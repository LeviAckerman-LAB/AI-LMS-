# ============================================
# FILE: models.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Defines request and response models for exam generation.
#
# INPUT:
# Teacher request JSON and saved draft exam data.
#
# PROCESS:
# Step 1: Define the generation request.
# Step 2: Define a generated question response.
# Step 3: Define validation results and the draft response.
#
# OUTPUT:
# Validated API request and response data.
# ============================================

from pydantic import BaseModel, Field


class ExamGenerationRequest(BaseModel):

    number_of_questions: int = Field(
        description="The number of questions to generate: 5, 10, 20, or 30",
    )
    difficulty: str = Field(
        description="The difficulty level: Easy, Medium, or Hard",
    )


class GeneratedQuestionResponse(BaseModel):

    id: str
    question_text: str
    option_a: str
    option_b: str
    option_c: str
    option_d: str
    correct_option: str
    explanation: str
    points: int
    order_number: int


class ExamValidationResponse(BaseModel):

    status: str
    requested_questions: int
    valid_questions: int
    duplicate_questions: int
    invalid_questions: int
    relevance_checked: bool
    lecture_page_count: int
    lecture_text_truncated: bool


class ExamDraftResponse(BaseModel):

    exam_id: str
    course_id: str
    lecture_id: str
    title: str
    status: str
    difficulty: str
    number_of_questions: int
    questions: list[GeneratedQuestionResponse]
    validation: ExamValidationResponse
