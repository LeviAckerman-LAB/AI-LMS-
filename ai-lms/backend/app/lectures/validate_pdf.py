# ============================================
# FILE: validate_pdf.py
# FOLDER: app/lectures
#
# PURPOSE:
# Reads and validates an uploaded PDF.
#
# INPUT:
# FastAPI UploadFile.
#
# PROCESS:
# Step 1: Check the content type.
# Step 2: Read at most the size limit plus one byte.
# Step 3: Check size and PDF signature, then return bytes.
#
# OUTPUT:
# PDF bytes or HTTP 400/413.
# ============================================

from fastapi import HTTPException, UploadFile, status

from app.lectures import constants


def validate_pdf(file: UploadFile) -> bytes:
    # Step 1: Check the content type.
    if file.content_type != "application/pdf":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only PDF files are allowed",
        )

    # Step 2: Read at most the size limit plus one byte.
    maximum_file_size = constants.maximum_pdf_bytes
    read_limit = maximum_file_size + 1
    pdf_bytes = file.file.read(read_limit)
    file_size = len(pdf_bytes)

    # Step 3: Check size and PDF signature, then return bytes.
    if file_size > maximum_file_size:
        raise HTTPException(
            status_code=status.HTTP_413_CONTENT_TOO_LARGE,
            detail="PDF is too large. Maximum size is 10 MB",
        )

    starts_with_pdf_signature = pdf_bytes.startswith(b"%PDF-")
    if starts_with_pdf_signature:
        return pdf_bytes

    else:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="File is not a valid PDF",
        )
