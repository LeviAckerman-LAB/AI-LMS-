# ============================================
# FILE: generate_exam.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Generates a draft multiple-choice exam from a lecture PDF.
#
# INPUT:
# Lecture UUID, question count, difficulty, user, and teacher profile.
#
# PROCESS:
# Step 1: Validate the question count and difficulty.
# Step 2: Check teacher permission and load the lecture.
# Step 3: Get the lecture text.
# Step 4: Prepare the AI prompt.
# Step 5: Call the Mistral API.
# Step 6: Parse the AI response.
# Step 7: Validate the AI questions.
# Step 8: Save the exam as a draft.
# Step 9: Load the saved questions.
# Step 10: Return the draft details.
#
# OUTPUT:
# ExamDraftResponse with HTTP 201, or an HTTP error.
# ============================================

from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.exams.generate_exam.constants import (
    allowed_difficulties,
    allowed_question_counts,
)
from app.exams.generate_exam.models import (
    ExamDraftResponse,
    ExamGenerationRequest,
)
from app.exams.generate_exam.check_teacher_permission import (
    check_teacher_permission,
)
from app.exams.generate_exam.get_lecture_text import (
    get_lecture_text,
)
from app.exams.generate_exam.prepare_ai_prompt import (
    prepare_ai_prompt,
)
from app.exams.generate_exam.call_mistral_api import (
    call_mistral_api,
)
from app.exams.generate_exam.parse_ai_response import (
    parse_ai_response,
)
from app.exams.generate_exam.validate_ai_questions import (
    validate_ai_questions,
)
from app.exams.generate_exam.save_exam_draft import (
    save_exam_draft,
)
from app.exams.generate_exam.get_exam_questions import (
    get_exam_questions,
)

router = APIRouter()


@router.post(
    "/lectures/{lecture_id}/generate-exam",
    response_model=ExamDraftResponse,
    status_code=status.HTTP_201_CREATED,
    tags=["Exams"],
)
def generate_exam(
    lecture_id: UUID,
    request: ExamGenerationRequest,
    current_user: dict = Depends(get_current_user),
    profile: dict = Depends(require_teacher),
):
    # Step 1: Validate the question count and difficulty.
    number_of_questions = request.number_of_questions
    trimmed_difficulty = request.difficulty.strip()
    difficulty = trimmed_difficulty.lower()

    if number_of_questions not in allowed_question_counts:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="number_of_questions must be 5, 10, 20, or 30",
        )

    if difficulty not in allowed_difficulties:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="difficulty must be Easy, Medium, or Hard",
        )

    # Step 2: Check teacher permission and load the lecture.
    user_client = current_user["client"]
    lecture_id_string = str(lecture_id)
    lecture, course = check_teacher_permission(
        user_client,
        profile,
        lecture_id_string,
    )

    # Step 3: Get the lecture text.
    page_count, lecture_text, lecture_text_truncated = get_lecture_text(
        user_client,
        lecture,
    )

    # Step 4: Prepare the AI prompt.
    system_prompt, user_prompt = prepare_ai_prompt(
        lecture["title"],
        lecture_text,
        number_of_questions,
        difficulty,
    )

    # Step 5: Call the Mistral API.
    raw_response = call_mistral_api(system_prompt, user_prompt)

    # Step 6: Parse the AI response.
    raw_questions = parse_ai_response(raw_response)

    # Step 7: Validate the AI questions.
    questions = validate_ai_questions(
        raw_questions,
        number_of_questions,
        lecture_text,
    )

    # Step 8: Save the exam as a draft.
    saved_exam = save_exam_draft(
        user_client,
        lecture,
        questions,
        difficulty,
        number_of_questions,
    )

    # Step 9: Load the saved questions.
    saved_questions = get_exam_questions(user_client, saved_exam["id"])

    # Step 10: Return the draft details.
    return {
        "exam_id": saved_exam["id"],
        "course_id": course["id"],
        "lecture_id": lecture_id_string,
        "title": saved_exam["title"],
        "status": saved_exam["status"],
        "difficulty": difficulty,
        "number_of_questions": number_of_questions,
        "questions": saved_questions,
        "validation": {
            "status": "passed",
            "requested_questions": number_of_questions,
            "valid_questions": len(questions),
            "duplicate_questions": 0,
            "invalid_questions": 0,
            "relevance_checked": True,
            "lecture_page_count": page_count,
            "lecture_text_truncated": lecture_text_truncated,
        },
    }
