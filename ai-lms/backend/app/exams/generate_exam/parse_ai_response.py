# ============================================
# FILE: parse_ai_response.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Converts the Mistral response text into a questions list.
#
# INPUT:
# Raw AI response text.
#
# PROCESS:
# Step 1: Remove optional Markdown code fences.
# Step 2: Parse the text as JSON.
# Step 3: Check that the questions list exists.
# Step 4: Return the raw question items.
#
# OUTPUT:
# A list of raw question dictionaries, or HTTP 502.
# ============================================

import json

from fastapi import HTTPException, status


def parse_ai_response(raw_response: str) -> list:
    # Step 1: Remove optional Markdown code fences.
    cleaned_response = raw_response.strip()

    if cleaned_response.startswith("```"):
        response_lines = cleaned_response.splitlines()

        if len(response_lines) >= 2:
            response_lines = response_lines[1:]

            last_line = response_lines[-1].strip()
            if last_line.startswith("```"):
                response_lines = response_lines[:-1]

            cleaned_response = "\n".join(response_lines)
            cleaned_response = cleaned_response.strip()

    # Step 2: Parse the text as JSON.
    try:
        response_data = json.loads(cleaned_response)

    except (json.JSONDecodeError, TypeError):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI response was not valid JSON",
        )

    # Step 3: Check that the questions list exists.
    if not isinstance(response_data, dict):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI response was not a JSON object",
        )

    raw_questions = response_data.get("questions")
    if not isinstance(raw_questions, list):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI response is missing the questions list",
        )

    # Step 4: Return the raw question items.
    return raw_questions
