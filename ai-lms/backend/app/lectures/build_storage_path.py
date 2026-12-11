# ============================================
# FILE: build_storage_path.py
# FOLDER: app/lectures
#
# PURPOSE:
# Builds a unique, safe storage path inside a course folder.
#
# INPUT:
# Course ID and original filename.
#
# PROCESS:
# Step 1: Keep the base filename and allowed characters.
# Step 2: Limit the name length and preserve a safe extension.
# Step 3: Prefix the name with the course ID and a unique ID.
#
# OUTPUT:
# Storage path string.
# ============================================

import os
from uuid import UUID, uuid4

from app.lectures.constants import allowed_file_extensions


def get_file_extension(original_name: str | None) -> str:
    if not original_name:
        return ""

    base_name = os.path.basename(original_name)
    name_parts = base_name.rsplit(".", 1)
    if len(name_parts) != 2:
        return ""

    extension = name_parts[1].strip().lower()
    return extension


def build_storage_path(course_id: UUID | str, original_name: str | None) -> str:
    # Step 1: Keep the base filename and allowed characters.
    if original_name:
        filename = original_name

    else:
        filename = "lecture.pdf"

    name = os.path.basename(filename)
    extension = get_file_extension(name)

    safe_characters = []
    for character in name:
        if character.isalnum():
            safe_characters.append(character)

        elif character in "._- ":
            safe_characters.append(character)

    safe_name = "".join(safe_characters)

    # Step 2: Limit the name length and preserve a safe extension.
    safe_name = safe_name.strip()
    safe_name = safe_name.replace(" ", "_")
    safe_name = safe_name[:100]

    if len(safe_name) == 0:
        safe_name = "lecture.pdf"

    if extension in allowed_file_extensions:
        expected_suffix = "." + extension
        lower_case_name = safe_name.lower()
        if not lower_case_name.endswith(expected_suffix):
            safe_name = safe_name + expected_suffix

    else:
        lower_case_name = safe_name.lower()
        if not lower_case_name.endswith(".pdf"):
            safe_name = safe_name + ".pdf"

    # Step 3: Prefix the name with the course ID and a unique ID.
    unique_id = uuid4()
    unique_part = unique_id.hex
    storage_path = f"{course_id}/{unique_part}_{safe_name}"
    return storage_path
