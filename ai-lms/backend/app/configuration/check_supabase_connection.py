# ============================================
# FILE: check_supabase_connection.py
#
# PURPOSE:
# Checks whether the Supabase database can be reached.
#
# INPUT:
# No function input.
#
# PROCESS:
# Step 1: Read settings and build the request headers.
# Step 2: Send a small request to the profiles table.
# Step 3: Handle network errors or call read_connection_result.
#
# OUTPUT:
# Returns connected and reason values to health_check.
# ============================================

import logging

import httpx

from app.configuration.read_connection_result import (
    read_connection_result,
)
from app.configuration.read_supabase_settings import (
    read_supabase_settings,
)

logger = logging.getLogger(__name__)


def check_supabase_connection() -> dict:
    project_url, api_key = read_supabase_settings()
    headers = {"apikey": api_key, "Authorization": f"Bearer {api_key}"}

    probe_url = f"{project_url}/rest/v1/profiles?select=id&limit=1"

    try:
        response = httpx.get(probe_url, headers=headers, timeout=10.0)
    except httpx.RequestError as error:
        error_type = type(error).__name__
        logger.warning("Supabase connection failed: %s", error_type)
        return {"connected": False, "reason": "network_error"}

    return read_connection_result(response)
