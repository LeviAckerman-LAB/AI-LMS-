# ============================================
# FILE: limit_text_size.py
# FOLDER: app/exams
#
# PURPOSE:
# Limits the amount of extracted lecture text.
#
# INPUT:
# Extracted text string.
#
# PROCESS:
# Step 1: Compare the text length with the limit.
# Step 2: Cut the text when it is too long.
#
# OUTPUT:
# A tuple of limited text and a truncated flag.
# ============================================

from app.exams import constants


def limit_text_size(text: str) -> tuple[str, bool]:
    # Step 1: Compare the text length with the limit.
    limit = constants.maximum_extracted_characters
    if len(text) <= limit:
        return text, False

    # Step 2: Cut the text when it is too long.
    limited_text = text[:limit]
    return limited_text, True
