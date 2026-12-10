# ============================================
# FILE: get_lecture_text.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Gets readable text from a lecture PDF for exam generation.
#
# INPUT:
# User Supabase client and lecture dictionary.
#
# PROCESS:
# Step 1: Download the private PDF.
# Step 2: Extract text from the PDF.
# Step 3: Apply the existing text size limit.
# Step 4: Return the page count, text, and truncation flag.
#
# OUTPUT:
# A tuple of page count, lecture text, and truncation flag.
# ============================================

from app.exams.download_lecture_pdf import (
    download_lecture_pdf,
)
from app.exams.extract_text_from_pdf import (
    extract_text_from_pdf,
)
from app.exams.limit_text_size import limit_text_size


def get_lecture_text(client, lecture: dict) -> tuple[int, str, bool]:
    # Step 1: Download the private PDF.
    file_path = lecture.get("file_path", "")
    pdf_bytes = download_lecture_pdf(client, file_path)

    # Step 2: Extract text from the PDF.
    page_count, extracted_text = extract_text_from_pdf(pdf_bytes)

    # Step 3: Apply the existing text size limit.
    text, truncated = limit_text_size(extracted_text)

    # Step 4: Return the page count, text, and truncation flag.
    return page_count, text, truncated
