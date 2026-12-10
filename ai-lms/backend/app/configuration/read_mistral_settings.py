# ============================================
# FILE: read_mistral_settings.py
# FOLDER: app/configuration
#
# PURPOSE:
# Reads the Mistral API key and model name from the environment.
#
# INPUT:
# No function input. It reads MISTRAL_API_KEY and MISTRAL_MODEL
# from backend/.env.
#
# PROCESS:
# Step 1: Load environment variables when this module is imported.
# Step 2: Read and clean the API key and model name.
# Step 3: Use mistral-small-latest when no model is configured.
# Step 4: Reject a missing API key.
#
# OUTPUT:
# Returns the API key and model name to the calling function.
# ============================================

import os

from dotenv import load_dotenv

load_dotenv()


def read_mistral_settings() -> tuple[str, str]:
    # Step 1: Load environment variables when this module is imported.
    # Step 2: Read and clean the API key and model name.
    api_key = os.getenv("MISTRAL_API_KEY", "")
    api_key = api_key.strip()
    model = os.getenv("MISTRAL_MODEL", "")
    model = model.strip()

    # Step 3: Use a safe default when the model is not configured.
    if len(model) == 0:
        model = "mistral-small-latest"

    # Step 4: Reject a missing API key without printing its value.
    if len(api_key) == 0:
        raise RuntimeError("MISTRAL_API_KEY must be set in backend/.env")

    return api_key, model
