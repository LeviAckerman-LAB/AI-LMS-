# ============================================
# FILE: get_supabase_client.py
#
# PURPOSE:
# Creates and reuses one shared Supabase client.
#
# INPUT:
# No function input.
#
# PROCESS:
# Step 1: Check whether a shared client already exists.
# Step 2: Read settings and create it only when needed.
# Step 3: Return the new or existing client.
#
# OUTPUT:
# Returns the shared Supabase client to the calling function.
# ============================================

import logging

from supabase import Client, create_client

from app.configuration.read_supabase_settings import (
    read_supabase_settings,
)

logger = logging.getLogger(__name__)

_supabase_client: Client | None = None


def get_supabase_client() -> Client:
    global _supabase_client

    # Create the shared client only on the first call.
    if _supabase_client is None:
        project_url, api_key = read_supabase_settings()
        logger.info("Creating Supabase client for %s", project_url)
        _supabase_client = create_client(project_url, api_key)

        return _supabase_client
    else:
        return _supabase_client
