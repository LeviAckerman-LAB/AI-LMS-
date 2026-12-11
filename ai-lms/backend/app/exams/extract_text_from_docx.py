# ============================================
# FILE: extract_text_from_docx.py
# FOLDER: app/exams
#
# PURPOSE:
# Reads readable text from DOCX bytes.
#
# INPUT:
# DOCX bytes downloaded from private Storage.
#
# PROCESS:
# Step 1: Open the document with python-docx.
# Step 2: Collect paragraph and table text.
# Step 3: Reject documents with no readable text.
#
# OUTPUT:
# A page count of one and the extracted text, or HTTP 422.
# ============================================

import io
import logging

from fastapi import HTTPException, status

logger = logging.getLogger(__name__)


def extract_text_from_docx(file_bytes: bytes) -> tuple[int, str]:
    if len(file_bytes) == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="The uploaded DOCX file is empty",
        )

    # Step 1: Open the document with python-docx.
    try:
        import docx

        document = docx.Document(io.BytesIO(file_bytes))

    except ImportError:
        logger.warning("python-docx is not installed")
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="DOCX text extraction is unavailable on this server",
        )

    except Exception as error:
        error_message = str(error)
        logger.warning("Read DOCX failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="DOCX could not be read",
        )

    # Step 2: Collect paragraph and table text.
    text_parts = []
    for paragraph in document.paragraphs:
        if paragraph.text:
            text_parts.append(paragraph.text)

    for table in document.tables:
        for row in table.rows:
            for cell in row.cells:
                if cell.text:
                    text_parts.append(cell.text)

    extracted_text = "\n".join(text_parts)

    # Step 3: Reject documents with no readable text.
    stripped_text = extracted_text.strip()
    if len(stripped_text) == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="No readable text found in this DOCX file",
        )

    return 1, extracted_text
