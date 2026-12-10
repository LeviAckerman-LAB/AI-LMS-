# ============================================
# FILE: hash_enrollment_code.py
# FOLDER: app/enrollment
#
# PURPOSE:
# Hashes an enrollment code before it is stored.
#
# INPUT:
# A code typed by a student or generated for a teacher.
#
# PROCESS:
# Step 1: Normalize the code by removing spaces and hyphens.
# Step 2: Add an optional ENROLLMENT_CODE_PEPPER value.
# Step 3: Return a SHA-256 hex hash.
#
# OUTPUT:
# A stable hash string used for database lookups.
# ============================================

import hashlib
import os

from dotenv import load_dotenv

load_dotenv()


def hash_enrollment_code(code: str) -> str:
    normalized_code = code.strip().upper()
    normalized_code = normalized_code.replace("-", "")
    normalized_code = normalized_code.replace(" ", "")

    pepper = os.getenv("ENROLLMENT_CODE_PEPPER", "").strip()
    value_to_hash = f"{pepper}:{normalized_code}"
    return hashlib.sha256(value_to_hash.encode("utf-8")).hexdigest()
