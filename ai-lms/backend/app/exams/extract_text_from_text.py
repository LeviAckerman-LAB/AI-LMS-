# ============================================
# FILE: extract_text_from_text.py
# FOLDER: app/exams
#
# PURPOSE:
# Reads readable text from plain text and CSV bytes.
#
# INPUT:
# Raw file bytes and the lowercase file type.
#
# PROCESS:
# Step 1: Decode bytes as UTF-8 with an ASCII fallback.
# Step 2: Reject files with no readable text.
# Step 3: Return the decoded text.
#
# OUTPUT:
# A page count of one and the extracted text, or HTTP 422.
# ============================================

from fastapi import HTTPException, status


def extract_text_from_text(file_bytes: bytes, file_type: str) -> tuple[int, str]:
    # Step 1: Decode bytes as UTF-8 with an ASCII fallback.
    if len(file_bytes) == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="The uploaded file is empty",
        )

    try:
        extracted_text = file_bytes.decode("utf-8-sig")

    except UnicodeDecodeError:
        try:
            extracted_text = file_bytes.decode("latin-1")

        except UnicodeDecodeError:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
                detail=f"Could not read this {file_type.upper()} file as text",
            )

    # Step 2: Reject files with no readable text.
    stripped_text = extracted_text.strip()
    if len(stripped_text) == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="No readable text found in this file",
        )

    # Step 3: Return the decoded text.
    return 1, extracted_text
