# ============================================
# FILE: extract_text_from_file.py
# FOLDER: app/exams
#
# PURPOSE:
# Dispatches text extraction based on the lecture file type.
#
# INPUT:
# Raw file bytes and the lowercase file type.
#
# PROCESS:
# Step 1: Normalize the file type.
# Step 2: Route PDF, DOCX, and PPTX to their readers.
# Step 3: Route Markdown and programming files to the text reader.
# Step 4: Reject images, archives, and packet files with a clear message.
#
# OUTPUT:
# A tuple of page count and extracted text, or HTTP 422.
# ============================================

from fastapi import HTTPException, status

from app.exams.extract_text_from_docx import extract_text_from_docx
from app.exams.extract_text_from_pdf import extract_text_from_pdf
from app.exams.extract_text_from_pptx import extract_text_from_pptx
from app.exams.extract_text_from_text import extract_text_from_text
from app.lectures.constants import extractable_file_extensions


def normalize_file_type(file_type: str | None, file_path: str | None) -> str:
    if file_type:
        normalized_type = file_type.strip().lower().lstrip(".")

    elif file_path:
        name_parts = file_path.rsplit(".", 1)
        if len(name_parts) == 2:
            normalized_type = name_parts[1].strip().lower()

        else:
            normalized_type = ""

    else:
        normalized_type = ""

    return normalized_type


def extract_text_from_file(
    file_bytes: bytes,
    file_type: str,
) -> tuple[int, str]:
    # Step 1: Normalize the file type.
    normalized_type = normalize_file_type(file_type, None)

    # Step 2: Route supported text formats to their readers.
    if normalized_type == "pdf":
        return extract_text_from_pdf(file_bytes)

    elif normalized_type == "docx":
        return extract_text_from_docx(file_bytes)

    elif normalized_type == "pptx":
        return extract_text_from_pptx(file_bytes)

    # Step 3: Route Markdown and programming files to the text reader.
    elif normalized_type in extractable_file_extensions:
        return extract_text_from_text(file_bytes, normalized_type)

    # Step 4: Reject images, archives, and packet files with a clear message.
    else:
        shown_type = normalized_type.upper()
        if len(shown_type) == 0:
            shown_type = "this file type"

        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail=(
                f"AI generation is not available for {shown_type} files. "
                "Upload a PDF, DOCX, PPTX, TXT, CSV, Markdown, or source code "
                "lecture to generate questions."
            ),
        )
