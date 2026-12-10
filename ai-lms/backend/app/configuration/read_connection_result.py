# ============================================
# FILE: read_connection_result.py
#
# PURPOSE:
# Translates a Supabase HTTP response into a simple status dictionary.
#
# INPUT:
# An httpx.Response object.
#
# PROCESS:
# Step 1: Read the HTTP status code.
# Step 2: Choose the matching connection result.
# Step 3: Log an unexpected response.
#
# OUTPUT:
# Returns connected and reason values to the connection check.
# ============================================

import logging

import httpx

logger = logging.getLogger(__name__)


def read_connection_result(response: httpx.Response) -> dict:
    status_code = response.status_code
    connected = False
    reason = f"unexpected_status_{status_code}"
    unexpected_response = False

    # Each status code has a specific meaning.
    if status_code == 200:
        connected = True
        reason = "database_reachable"
    elif status_code == 206:
        connected = True
        reason = "database_reachable"
    elif status_code == 404:
        # This specific error means Supabase answered but the table is missing.
        if "PGRST205" in response.text:
            connected = True
            reason = "auth_ok_schema_not_created"
        else:
            unexpected_response = True
    elif status_code == 401:
        reason = "invalid_or_unauthorized_key"
    elif status_code == 403:
        reason = "invalid_or_unauthorized_key"
    else:
        unexpected_response = True

    if unexpected_response:
        logger.warning("Unexpected Supabase status code: %s", status_code)

    return {"connected": connected, "reason": reason}
