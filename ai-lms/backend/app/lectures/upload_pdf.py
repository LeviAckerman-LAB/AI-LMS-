# ============================================
# FILE: upload_pdf.py
# FOLDER: app/lectures
#
# PURPOSE:
# Uploads lecture, assessment, or submission bytes to Supabase Storage.
#
# INPUT:
# User client, storage path, file bytes, MIME type, and bucket.
#
# PROCESS:
# Step 1: Upload to the requested bucket without overwriting.
# Step 2: Translate storage and HTTP errors.
#
# OUTPUT:
# None, or HTTP 502.
# ============================================

import logging

import httpx
from fastapi import HTTPException, status
from storage3.exceptions import StorageApiError

from app.lectures.constants import lecture_bucket

logger = logging.getLogger(__name__)


def upload_pdf(
    client,
    file_path: str,
    pdf_bytes: bytes,
    content_type: str = "application/pdf",
    bucket: str = lecture_bucket,
) -> None:
    # Step 1: Upload to the requested bucket without overwriting.
    try:
        storage_bucket = client.storage.from_(bucket)
        upload_options = {"content-type": content_type, "upsert": "false"}
        storage_bucket.upload(file_path, pdf_bytes, upload_options)

    # Step 2: Translate storage and HTTP errors.
    except (StorageApiError, httpx.HTTPError) as error:
        error_message = str(error)
        logger.warning("Upload file failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Could not upload the file to storage",
        )
