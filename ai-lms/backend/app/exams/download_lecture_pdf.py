# ============================================
# FILE: download_lecture_pdf.py
# FOLDER: app/exams
#
# PURPOSE:
# Downloads a private lecture file using the user's Supabase client.
#
# INPUT:
# User Supabase client and lecture storage path.
#
# PROCESS:
# Step 1: Reject a missing storage path.
# Step 2: Download the file from the private lecture bucket.
# Step 3: Check the downloaded size.
# Step 4: Return the file bytes.
#
# OUTPUT:
# File bytes or HTTP 404/413/502.
# ============================================

import logging

import httpx
from fastapi import HTTPException, status
from storage3.exceptions import StorageApiError

from app.lectures.constants import lecture_bucket, maximum_pdf_bytes

logger = logging.getLogger(__name__)


def download_lecture_pdf(client, file_path: str) -> bytes:
    # Step 1: Reject a missing storage path.
    if len(file_path) == 0:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="This lecture has no file",
        )

    # Step 2: Download the file from the private lecture bucket.
    storage_bucket = client.storage.from_(lecture_bucket)

    try:
        file_bytes = storage_bucket.download(file_path)

    except (StorageApiError, httpx.HTTPError) as error:
        error_message = str(error)
        logger.warning("Download lecture file failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Could not download the lecture file",
        )

    # Step 3: Check the downloaded size.
    if len(file_bytes) > maximum_pdf_bytes:
        raise HTTPException(
            status_code=status.HTTP_413_CONTENT_TOO_LARGE,
            detail="File is too large for text extraction",
        )

    # Step 4: Return the file bytes.
    return file_bytes
