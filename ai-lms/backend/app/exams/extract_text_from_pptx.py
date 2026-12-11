# ============================================
# FILE: extract_text_from_pptx.py
# FOLDER: app/exams
#
# PURPOSE:
# Reads readable text from PPTX bytes.
#
# INPUT:
# PPTX bytes downloaded from private Storage.
#
# PROCESS:
# Step 1: Open the presentation with python-pptx.
# Step 2: Collect text from every slide shape.
# Step 3: Reject presentations with no readable text.
#
# OUTPUT:
# A page count of one and the extracted text, or HTTP 422.
# ============================================

import io
import logging

from fastapi import HTTPException, status

logger = logging.getLogger(__name__)


def extract_text_from_pptx(file_bytes: bytes) -> tuple[int, str]:
    if len(file_bytes) == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="The uploaded PPTX file is empty",
        )

    # Step 1: Open the presentation with python-pptx.
    try:
        from pptx import Presentation

        presentation = Presentation(io.BytesIO(file_bytes))

    except ImportError:
        logger.warning("python-pptx is not installed")
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="PPTX text extraction is unavailable on this server",
        )

    except Exception as error:
        error_message = str(error)
        logger.warning("Read PPTX failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="PPTX could not be read",
        )

    # Step 2: Collect text from every slide shape.
    text_parts = []
    for slide in presentation.slides:
        for shape in slide.shapes:
            has_text_frame = getattr(shape, "has_text_frame", False)
            if not has_text_frame:
                continue

            for paragraph in shape.text_frame.paragraphs:
                paragraph_text = "".join(
                    run.text for run in paragraph.runs if run.text
                )
                if paragraph_text:
                    text_parts.append(paragraph_text)

    extracted_text = "\n".join(text_parts)

    # Step 3: Reject presentations with no readable text.
    stripped_text = extracted_text.strip()
    if len(stripped_text) == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="No readable text found in this PPTX file",
        )

    return 1, extracted_text
