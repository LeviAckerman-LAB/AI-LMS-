# ============================================
# FILE: validate_upload.py
# FOLDER: app/lectures
#
# PURPOSE:
# Validates any supported lecture or assessment upload.
#
# INPUT:
# FastAPI UploadFile.
#
# PROCESS:
# Step 1: Read the filename extension and reject unsupported types.
# Step 2: Read at most the size limit plus one byte.
# Step 3: Reject oversized files.
# Step 4: Check the PDF signature when the extension is pdf.
# Step 5: Return bytes, file type, and MIME type.
#
# OUTPUT:
# A tuple of bytes, file type, and MIME type, or HTTP 400/413.
# ============================================

from fastapi import HTTPException, UploadFile, status

from app.lectures import constants
from app.lectures.build_storage_path import get_file_extension


def validate_upload(file: UploadFile) -> tuple[bytes, str, str]:
    # Step 1: Read the filename extension and reject unsupported types.
    file_name = file.filename or ""
    file_type = get_file_extension(file_name)

    if len(file_type) == 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="The uploaded file needs a supported extension",
        )

    if file_type not in constants.allowed_file_extensions:
        allowed_text = ", ".join(constants.allowed_file_extensions)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported file type. Allowed types: {allowed_text}",
        )

    # Step 2: Read at most the size limit plus one byte.
    maximum_file_size = constants.maximum_upload_bytes
    read_limit = maximum_file_size + 1
    file_bytes = file.file.read(read_limit)
    file_size = len(file_bytes)

    # Step 3: Reject oversized files.
    if file_size > maximum_file_size:
        raise HTTPException(
            status_code=status.HTTP_413_CONTENT_TOO_LARGE,
            detail="File is too large. Maximum size is 10 MB",
        )

    # Step 4: Check the PDF signature when the extension is pdf.
    if file_type == "pdf":
        starts_with_pdf_signature = file_bytes.startswith(b"%PDF-")
        if not starts_with_pdf_signature:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="File is not a valid PDF",
            )

    # Step 5: Return bytes, file type, and MIME type.
    provided_mime_type = (file.content_type or "").strip().lower()
    if provided_mime_type in constants.allowed_mime_types:
        mime_type = provided_mime_type

    else:
        mime_type = constants.mime_type_by_extension.get(
            file_type,
            "application/octet-stream",
        )

    return file_bytes, file_type, mime_type
