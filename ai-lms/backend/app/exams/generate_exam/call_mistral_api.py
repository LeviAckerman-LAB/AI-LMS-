# ============================================
# FILE: call_mistral_api.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Sends the exam prompt to the Mistral chat completions API.
#
# INPUT:
# System prompt and user prompt strings.
#
# PROCESS:
# Step 1: Read the API key and model from the environment.
# Step 2: Send the request with a timeout.
# Step 3: Translate network and API errors into safe HTTP errors.
# Step 4: Read the generated message content.
#
# OUTPUT:
# The AI response text or a safe HTTP error.
# ============================================

import logging

import httpx
from fastapi import HTTPException, status

from app.configuration.read_mistral_settings import (
    read_mistral_settings,
)
from app.exams.generate_exam.constants import (
    mistral_api_url,
    mistral_timeout_seconds,
)

logger = logging.getLogger(__name__)


def call_mistral_api(system_prompt: str, user_prompt: str) -> str:
    # Step 1: Read the API key and model from the environment.
    try:
        api_key, model = read_mistral_settings()

    except RuntimeError:
        logger.error("Mistral settings are missing or incomplete")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI exam generation is not configured",
        )

    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
    }

    request_body = {
        "model": model,
        "messages": [
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": user_prompt},
        ],
        "temperature": 0.2,
        "response_format": {"type": "json_object"},
    }

    # Step 2: Send the request with a timeout.
    try:
        response = httpx.post(
            mistral_api_url,
            headers=headers,
            json=request_body,
            timeout=mistral_timeout_seconds,
        )

    except httpx.TimeoutException:
        logger.warning("Mistral API request timed out")
        raise HTTPException(
            status_code=status.HTTP_504_GATEWAY_TIMEOUT,
            detail="AI service timed out. Please try again",
        )

    except httpx.HTTPError:
        logger.warning("Mistral API network request failed")
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Could not reach the AI service",
        )

    # Step 3: Translate network and API errors into safe HTTP errors.
    if response.status_code == 401:
        logger.warning("Mistral API rejected the credentials")
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service rejected the API credentials",
        )

    elif response.status_code == 403:
        logger.warning("Mistral API rejected the credentials")
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service rejected the API credentials",
        )

    elif response.status_code == 404:
        logger.warning("Mistral API reported an unavailable model")
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="The configured AI model is not available",
        )

    elif response.status_code == 400:
        logger.warning("Mistral API rejected the request with status %s", response.status_code)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service rejected the generation request",
        )

    elif response.status_code == 422:
        logger.warning("Mistral API rejected the request with status %s", response.status_code)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service rejected the generation request",
        )

    elif response.status_code == 429:
        logger.warning("Mistral API rate limit reached")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI service rate limit reached. Please try again later",
        )

    elif response.status_code >= 500:
        logger.warning("Mistral API failed with status %s", response.status_code)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service is temporarily unavailable",
        )

    elif response.status_code != 200:
        logger.warning("Mistral API returned status %s", response.status_code)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service returned an unexpected response",
        )

    # Step 4: Read the generated message content.
    try:
        response_data = response.json()

    except (ValueError, TypeError):
        logger.warning("Mistral API returned unreadable JSON")
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service returned an unreadable response",
        )

    if not isinstance(response_data, dict):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service returned an unreadable response",
        )

    choices = response_data.get("choices")
    if not isinstance(choices, list):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service returned no choices",
        )

    if len(choices) == 0:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service returned no choices",
        )

    first_choice = choices[0]
    if not isinstance(first_choice, dict):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service returned an unreadable response",
        )

    message = first_choice.get("message")
    if not isinstance(message, dict):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service returned an unreadable response",
        )

    content = message.get("content")
    if not isinstance(content, str):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service returned an empty response",
        )

    stripped_content = content.strip()
    if len(stripped_content) == 0:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI service returned an empty response",
        )

    return content
