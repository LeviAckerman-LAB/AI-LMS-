# ============================================
# FILE: delete_pdf.py
# FOLDER: app/lectures
#
# PURPOSE:
# Attempts to remove a stored lecture, assessment, or submission file.
#
# INPUT:
# User client, storage path, and optional bucket name.
#
# PROCESS:
# Step 1: Skip empty paths.
# Step 2: Remove the file from the requested bucket.
# Step 3: Log storage errors without raising them.
#
# OUTPUT:
# None; storage errors are logged.
# ============================================

import logging

import httpx
from storage3.exceptions import StorageApiError

from app.lectures.constants import lecture_bucket

logger = logging.getLogger(__name__)


def delete_pdf(
    client,
    file_path: str,
    bucket: str = lecture_bucket,
) -> None:
    # Step 1: Skip empty paths.
    if len(file_path) == 0:
        return

    else:
        # Step 2: Remove the file from the requested bucket.
        try:
            storage_bucket = client.storage.from_(bucket)
            storage_bucket.remove([file_path])

        # Step 3: Log storage errors without raising them.
        except (StorageApiError, httpx.HTTPError) as error:
            error_message = str(error)
            logger.warning("Delete stored file failed: %s", error_message)
