# ============================================
# FILE: get_lecture_text.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Gets readable text from a lecture file for exam generation.
#
# INPUT:
# User Supabase client and lecture dictionary.
#
# PROCESS:
# Step 1: Download the private lecture file.
# Step 2: Choose the extractor from the lecture file type.
# Step 3: Apply the existing text size limit.
# Step 4: Return the page count, text, and truncation flag.
#
# OUTPUT:
# A tuple of page count, lecture text, and truncation flag.
# ============================================

from app.exams.download_lecture_pdf import (
    download_lecture_pdf,
)
from app.exams.extract_text_from_file import (
    extract_text_from_file,
    normalize_file_type,
)
from app.exams.limit_text_size import limit_text_size


def get_lecture_text(client, lecture: dict) -> tuple[int, str, bool]:
    # Step 1: Download the private lecture file.
    file_path = lecture.get("file_path", "")
    file_bytes = download_lecture_pdf(client, file_path)

    # Step 2: Choose the extractor from the lecture file type.
    file_type = normalize_file_type(
        lecture.get("file_type"),
        file_path,
    )
    page_count, extracted_text = extract_text_from_file(file_bytes, file_type)

    # Step 3: Apply the existing text size limit.
    text, truncated = limit_text_size(extracted_text)

    # Step 4: Return the page count, text, and truncation flag.
    return page_count, text, truncated
