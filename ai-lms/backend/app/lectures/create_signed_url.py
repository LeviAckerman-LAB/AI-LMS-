# ============================================
# FILE: create_signed_url.py
# FOLDER: app/lectures
#
# PURPOSE:
# Creates a temporary private-file download link.
#
# INPUT:
# User client, storage path, and optional bucket name.
#
# PROCESS:
# Step 1: Request a signed URL from Storage.
# Step 2: Read either supported response key.
# Step 3: Return the URL or report a missing link.
#
# OUTPUT:
# Signed URL string or HTTP 502.
# ============================================

import logging

import httpx
from fastapi import HTTPException, status
from storage3.exceptions import StorageApiError

from app.lectures.constants import lecture_bucket, signed_url_seconds

logger = logging.getLogger(__name__)


def create_signed_url(
    client,
    file_path: str,
    bucket: str = lecture_bucket,
    expires_in: int = signed_url_seconds,
) -> str:
    # Step 1: Request a signed URL from Storage.
    storage_bucket = client.storage.from_(bucket)

    try:
        result = storage_bucket.create_signed_url(
            file_path,
            expires_in,
        )

    except (StorageApiError, httpx.HTTPError) as error:
        error_message = str(error)
        logger.warning("Create signed URL failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Could not create a download link",
        )

    # Step 2: Read either supported response key.
    if result is None:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Storage did not return a download link",
        )

    signed_url = result.get("signedURL")
    if signed_url is None:
        signed_url = result.get("signedUrl")

    # Step 3: Return the URL or report a missing link.
    if signed_url is None:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Storage did not return a download link",
        )

    if len(signed_url) == 0:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Storage did not return a download link",
        )

    return signed_url
