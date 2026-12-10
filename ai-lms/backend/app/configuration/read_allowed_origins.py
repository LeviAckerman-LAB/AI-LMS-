# ============================================
# FILE: read_allowed_origins.py
# FOLDER: app/configuration
#
# PURPOSE:
# Reads the browser origins that may call the backend.
#
# INPUT:
# Optional ALLOWED_ORIGINS from backend/.env.
#
# PROCESS:
# Step 1: Read a comma-separated ALLOWED_ORIGINS value.
# Step 2: Fall back to common local development origins.
#
# OUTPUT:
# A list of allowed origin strings for CORS.
# ============================================

import os

from dotenv import load_dotenv

load_dotenv()


def read_allowed_origins() -> list[str]:
    raw_origins = os.getenv("ALLOWED_ORIGINS", "")
    if raw_origins.strip() != "":
        origins = []
        for item in raw_origins.split(","):
            origin = item.strip()
            if origin != "":
                origins.append(origin)
        return origins

    return [
        "http://localhost:5173",
        "http://127.0.0.1:5173",
        "http://localhost:3000",
        "http://127.0.0.1:3000",
    ]
