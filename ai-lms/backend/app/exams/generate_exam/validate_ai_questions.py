# ============================================
# FILE: validate_ai_questions.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Validates and cleans AI-generated multiple-choice questions.
#
# INPUT:
# Raw questions list, requested count, and lecture text.
#
# PROCESS:
# Step 1: Check that the question count matches the request.
# Step 2: Check every required field.
# Step 3: Check the correct answer and answer choices.
# Step 4: Reject duplicate questions.
# Step 5: Check that the source quote exists in the lecture.
# Step 6: Check text lengths and build clean question dictionaries.
#
# OUTPUT:
# A clean list of validated questions, or HTTP 502.
# ============================================

from fastapi import HTTPException, status

from app.exams.generate_exam.constants import (
    maximum_explanation_characters,
    maximum_option_characters,
    maximum_question_characters,
    maximum_source_quote_characters,
    minimum_source_quote_characters,
)

required_fields = (
    "question_text",
    "option_a",
    "option_b",
    "option_c",
    "option_d",
    "correct_option",
    "explanation",
    "source_quote",
)

valid_correct_options = ["A", "B", "C", "D"]


def normalize_text(text: str) -> str:
    """Lowercase text and collapse repeated whitespace for reliable matching."""
    lower_text = text.lower()
    words = lower_text.split()
    return " ".join(words)


def validate_ai_questions(
    raw_questions: list,
    requested_count: int,
    lecture_text: str,
) -> list:
    # Step 1: Check that the question count matches the request.
    if len(raw_questions) != requested_count:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"AI returned {len(raw_questions)} questions instead of {requested_count}",
        )

    normalized_lecture = normalize_text(lecture_text)
    seen_questions = set()
    clean_questions = []

    for index, raw_question in enumerate(raw_questions, start=1):
        if not isinstance(raw_question, dict):
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Question {index} is not a JSON object",
            )

        # Step 2: Check every required field.
        values = {}

        for field in required_fields:
            value = raw_question.get(field)

            if not isinstance(value, str):
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail=f"Question {index} is missing {field}",
                )

            value = value.strip()

            if len(value) == 0:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail=f"Question {index} has an empty {field}",
                )

            values[field] = value

        # Step 3: Check the correct answer and answer choices.
        correct_option = values["correct_option"].upper()
        if correct_option not in valid_correct_options:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Question {index} has an invalid correct answer",
            )

        options = [
            values["option_a"],
            values["option_b"],
            values["option_c"],
            values["option_d"],
        ]

        normalized_options = []
        for option in options:
            normalized_option = normalize_text(option)
            normalized_options.append(normalized_option)

        unique_options = set(normalized_options)
        if len(normalized_options) != len(unique_options):
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Question {index} has duplicate answer choices",
            )

        # Step 4: Reject duplicate questions.
        question_key = normalize_text(values["question_text"])
        if question_key in seen_questions:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Question {index} is a duplicate question",
            )

        seen_questions.add(question_key)

        # Step 5: Check that the source quote exists in the lecture.
        source_quote = values["source_quote"]
        if len(source_quote) < minimum_source_quote_characters:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Question {index} has a source quote that is too short",
            )

        normalized_quote = normalize_text(source_quote)
        if normalized_quote not in normalized_lecture:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Question {index} is not supported by the lecture text",
            )

        # Step 6: Check text lengths and build clean question dictionaries.
        if len(values["question_text"]) > maximum_question_characters:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Question {index} is too long",
            )

        for option in options:
            if len(option) > maximum_option_characters:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail=f"Question {index} has an answer choice that is too long",
                )

        if len(values["explanation"]) > maximum_explanation_characters:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Question {index} has an explanation that is too long",
            )

        if len(source_quote) > maximum_source_quote_characters:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Question {index} has a source quote that is too long",
            )

        clean_question = {
            "question_text": values["question_text"],
            "option_a": values["option_a"],
            "option_b": values["option_b"],
            "option_c": values["option_c"],
            "option_d": values["option_d"],
            "correct_option": correct_option,
            "explanation": values["explanation"],
        }

        clean_questions.append(clean_question)

    return clean_questions
