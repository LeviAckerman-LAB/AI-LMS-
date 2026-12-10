# ============================================
# FILE: extract_text_from_pdf.py
# FOLDER: app/exams
#
# PURPOSE:
# Reads readable text from PDF bytes with pypdf.
#
# INPUT:
# PDF bytes downloaded from private Storage.
#
# PROCESS:
# Step 1: Check that the file is not empty and has a PDF signature.
# Step 2: Open the PDF with pypdf.
# Step 3: Handle password-protected PDFs.
# Step 4: Check the page count.
# Step 5: Extract text from every page.
# Step 6: Reject PDFs with no readable text.
#
# OUTPUT:
# A tuple of page count and extracted text, or HTTP 422.
# ============================================

import io
import logging

from fastapi import HTTPException, status
from pypdf import PdfReader
from pypdf.errors import DependencyError, PdfReadError, PyPdfError

from app.exams.constants import maximum_pdf_pages

logger = logging.getLogger(__name__)

pdf_errors = (
    PdfReadError,
    PyPdfError,
    DependencyError,
    ValueError,
    TypeError,
    KeyError,
    OSError,
)


def extract_text_from_pdf(pdf_bytes: bytes) -> tuple[int, str]:
    # Step 1: Check that the file is not empty and has a PDF signature.
    if len(pdf_bytes) == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="PDF file is empty",
        )

    starts_with_pdf_signature = pdf_bytes.startswith(b"%PDF-")
    if not starts_with_pdf_signature:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="File is not a valid PDF",
        )

    # Step 2: Open the PDF with pypdf.
    pdf_stream = io.BytesIO(pdf_bytes)

    try:
        reader = PdfReader(pdf_stream, strict=False)

    except pdf_errors as error:
        error_message = str(error)
        logger.warning("Read PDF failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="PDF could not be read",
        )

    # Step 3: Handle password-protected PDFs.
    if reader.is_encrypted:
        try:
            decrypt_result = reader.decrypt("")

        except pdf_errors as error:
            error_message = str(error)
            logger.warning("Decrypt PDF failed: %s", error_message)
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
                detail="PDF is password protected",
            )

        if not decrypt_result:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
                detail="PDF is password protected",
            )

    # Step 4: Check the page count.
    try:
        page_count = len(reader.pages)

    except pdf_errors as error:
        error_message = str(error)
        logger.warning("Read PDF pages failed: %s", error_message)
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="PDF pages could not be read",
        )

    if page_count == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="PDF has no pages",
        )

    if page_count > maximum_pdf_pages:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="PDF has too many pages for text extraction",
        )

    # Step 5: Extract text from every page.
    text_parts = []
    for page in reader.pages:
        try:
            page_text = page.extract_text()

        except pdf_errors as error:
            error_message = str(error)
            logger.warning("Extract PDF page text failed: %s", error_message)
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
                detail="PDF text could not be read",
            )

        if page_text:
            text_parts.append(page_text)

    extracted_text = "\n\n".join(text_parts)

    # Step 6: Reject PDFs with no readable text.
    stripped_text = extracted_text.strip()
    if len(stripped_text) == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="No readable text found. The PDF may be scanned.",
        )

    return page_count, extracted_text
