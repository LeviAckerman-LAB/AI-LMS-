# ============================================
# FILE: read_supabase_settings.py
#
# PURPOSE:
# Reads the Supabase project URL and API key from the environment.
#
# INPUT:
# No function input. It reads SUPABASE_URL and SUPABASE_KEY from backend/.env.
#
# PROCESS:
# Step 1: Load environment variables when this module is imported.
# Step 2: Read and check the URL and key.
# Step 3: Remove the REST suffix from the URL when present.
#
# OUTPUT:
# Returns the project URL and API key to the calling function.
# ============================================

import os

from dotenv import load_dotenv

load_dotenv()


def read_supabase_settings() -> tuple[str, str]:
    project_url = os.getenv("SUPABASE_URL", "")
    project_url = project_url.strip()
    api_key = os.getenv("SUPABASE_KEY", "")
    api_key = api_key.strip()

    # Both settings are required before a connection can be made.
    if project_url == "":
        raise RuntimeError(
            "SUPABASE_URL and SUPABASE_KEY must be set in backend/.env"
        )
    elif api_key == "":
        raise RuntimeError(
            "SUPABASE_URL and SUPABASE_KEY must be set in backend/.env"
        )

    project_url = project_url.rstrip("/")
    # Accept a REST URL as well as a plain project URL.
    if project_url.endswith("/rest/v1"):
        suffix_length = len("/rest/v1")
        project_url = project_url[:-suffix_length]

    return project_url, api_key
