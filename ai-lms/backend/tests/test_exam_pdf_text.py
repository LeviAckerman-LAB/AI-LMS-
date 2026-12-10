import io
from types import SimpleNamespace
from unittest.mock import MagicMock, patch

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from storage3.exceptions import StorageApiError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.exams import constants
from app.exams.download_lecture_pdf import (
    download_lecture_pdf,
)
from app.exams.extract_text_from_pdf import (
    extract_text_from_pdf,
)
from app.exams.limit_text_size import limit_text_size
from app.main import app
from pypdf import PdfWriter

client = TestClient(app)

COURSE_ID = "11111111-1111-1111-1111-111111111111"
LECTURE_ID = "66666666-6666-6666-6666-666666666666"
TEACHER_ID = "22222222-2222-2222-2222-222222222222"
STUDENT_ID = "33333333-3333-3333-3333-333333333333"
OTHER_TEACHER_ID = "77777777-7777-7777-7777-777777777777"
FILE_PATH = f"{COURSE_ID}/abc123_week1.pdf"


def make_text_pdf(text: str) -> bytes:
    objects = []
    objects.append(b"<< /Type /Catalog /Pages 2 0 R >>")
    objects.append(b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>")
    objects.append(
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] "
        b"/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>"
    )
    content = f"BT /F1 24 Tf 72 720 Td ({text}) Tj ET".encode()
    objects.append(
        b"<< /Length "
        + str(len(content)).encode()
        + b" >>\nstream\n"
        + content
        + b"\nendstream"
    )
    objects.append(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")

    pdf = bytearray(b"%PDF-1.4\n")
    offsets = []
    for number, body in enumerate(objects, start=1):
        offsets.append(len(pdf))
        pdf.extend(f"{number} 0 obj\n".encode() + body + b"\nendobj\n")

    xref_offset = len(pdf)
    pdf.extend(f"xref\n0 {len(objects) + 1}\n".encode())
    pdf.extend(b"0000000000 65535 f \n")
    for offset in offsets:
        pdf.extend(f"{offset:010d} 00000 n \n".encode())
    pdf.extend(
        f"trailer\n<< /Size {len(objects) + 1} /Root 1 0 R >>\n"
        f"startxref\n{xref_offset}\n%%EOF\n".encode()
    )
    return bytes(pdf)


def make_blank_pdf() -> bytes:
    writer = PdfWriter()
    writer.add_blank_page(width=612, height=792)
    buffer = io.BytesIO()
    writer.write(buffer)
    return buffer.getvalue()


def make_encrypted_pdf() -> bytes:
    writer = PdfWriter()
    writer.add_blank_page(width=612, height=792)
    writer.encrypt("secret")
    buffer = io.BytesIO()
    writer.write(buffer)
    return buffer.getvalue()


def make_many_page_pdf(page_count: int) -> bytes:
    writer = PdfWriter()
    for _ in range(page_count):
        writer.add_blank_page(width=612, height=792)
    buffer = io.BytesIO()
    writer.write(buffer)
    return buffer.getvalue()


def make_course(**changes):
    course = {
        "id": COURSE_ID,
        "teacher_id": TEACHER_ID,
        "title": "Math",
        "description": "Algebra",
        "created_at": "2026-01-01T00:00:00+00:00",
        "updated_at": "2026-01-01T00:00:00+00:00",
    }
    course.update(changes)
    return course


def make_lecture(**changes):
    lecture = {
        "id": LECTURE_ID,
        "course_id": COURSE_ID,
        "title": "Week 1",
        "description": "Introduction",
        "file_path": FILE_PATH,
        "created_at": "2026-01-02T00:00:00+00:00",
        "updated_at": "2026-01-02T00:00:00+00:00",
    }
    lecture.update(changes)
    return lecture


def override_user(user_id, fake_client):
    app.dependency_overrides[get_current_user] = lambda: {
        "id": user_id,
        "client": fake_client,
    }


def override_teacher(teacher_id=TEACHER_ID):
    app.dependency_overrides[require_teacher] = lambda: {
        "id": teacher_id,
        "role": "teacher",
    }


def test_extract_text_from_valid_pdf():
    page_count, text = extract_text_from_pdf(make_text_pdf("Hello Lecture"))

    assert page_count == 1
    assert "Hello Lecture" in text


def test_extract_text_rejects_empty_file():
    with pytest.raises(HTTPException) as raised:
        extract_text_from_pdf(b"")

    assert raised.value.status_code == 422


def test_extract_text_rejects_non_pdf_file():
    with pytest.raises(HTTPException) as raised:
        extract_text_from_pdf(b"not really a pdf")

    assert raised.value.status_code == 422


def test_extract_text_rejects_corrupted_pdf():
    with pytest.raises(HTTPException) as raised:
        extract_text_from_pdf(b"%PDF-1.4\nthis file is broken")

    assert raised.value.status_code == 422


def test_extract_text_rejects_scanned_pdf():
    with pytest.raises(HTTPException) as raised:
        extract_text_from_pdf(make_blank_pdf())

    assert raised.value.status_code == 422
    assert "scanned" in raised.value.detail.lower()


def test_extract_text_rejects_encrypted_pdf():
    with pytest.raises(HTTPException) as raised:
        extract_text_from_pdf(make_encrypted_pdf())

    assert raised.value.status_code == 422


def test_extract_text_rejects_too_many_pages():
    with pytest.raises(HTTPException) as raised:
        extract_text_from_pdf(make_many_page_pdf(101))

    assert raised.value.status_code == 422


def test_limit_text_size_keeps_short_text():
    text, truncated = limit_text_size("short text")

    assert text == "short text"
    assert truncated is False


def test_limit_text_size_truncates_long_text(monkeypatch):
    monkeypatch.setattr(constants, "maximum_extracted_characters", 10)

    text, truncated = limit_text_size("0123456789abcdef")

    assert text == "0123456789"
    assert truncated is True


def test_download_lecture_pdf_returns_bytes():
    fake_client = MagicMock()
    fake_client.storage.from_.return_value.download.return_value = b"%PDF-1.4"

    pdf_bytes = download_lecture_pdf(fake_client, FILE_PATH)

    assert pdf_bytes == b"%PDF-1.4"
    fake_client.storage.from_.return_value.download.assert_called_once_with(FILE_PATH)


def test_download_lecture_pdf_rejects_empty_path():
    fake_client = MagicMock()

    with pytest.raises(HTTPException) as raised:
        download_lecture_pdf(fake_client, "")

    assert raised.value.status_code == 404
    fake_client.storage.from_.assert_not_called()


def test_download_lecture_pdf_maps_storage_error_to_502():
    fake_client = MagicMock()
    fake_client.storage.from_.return_value.download.side_effect = StorageApiError(
        "download failed",
        "StorageError",
        500,
    )

    with pytest.raises(HTTPException) as raised:
        download_lecture_pdf(fake_client, FILE_PATH)

    assert raised.value.status_code == 502


def test_download_lecture_pdf_rejects_oversized_file(monkeypatch):
    download_module = __import__(
        "app.exams.download_lecture_pdf",
        fromlist=["maximum_pdf_bytes"],
    )
    monkeypatch.setattr(download_module, "maximum_pdf_bytes", 5)
    fake_client = MagicMock()
    fake_client.storage.from_.return_value.download.return_value = b"%PDF-1.4"

    with pytest.raises(HTTPException) as raised:
        download_lecture_pdf(fake_client, FILE_PATH)

    assert raised.value.status_code == 413


@patch(
    "app.exams.extract_lecture_text.download_lecture_pdf",
    return_value=make_text_pdf("Hello Lecture"),
)
@patch(
    "app.exams.extract_lecture_text.get_course_or_404",
    return_value=make_course(),
)
@patch(
    "app.exams.extract_lecture_text.get_lecture_or_404",
    return_value=make_lecture(),
)
def test_owner_teacher_can_extract_lecture_text(
    mock_get_lecture,
    mock_get_course,
    mock_download,
):
    fake_client = MagicMock()
    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.post(f"/lectures/{LECTURE_ID}/extract-text")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    body = response.json()
    assert "Hello Lecture" in body["text"]
    assert body["lecture_id"] == LECTURE_ID
    assert body["course_id"] == COURSE_ID
    assert body["page_count"] == 1
    assert body["truncated"] is False
    assert "file_path" not in body
    assert "signed_url" not in body
    mock_download.assert_called_once_with(fake_client, FILE_PATH)


@patch(
    "app.exams.extract_lecture_text.download_lecture_pdf"
)
def test_student_cannot_extract_lecture_text(mock_download):
    fake_client = MagicMock()

    def deny_teacher():
        raise HTTPException(status_code=403, detail="Teacher access required")

    override_user(STUDENT_ID, fake_client)
    app.dependency_overrides[require_teacher] = deny_teacher

    try:
        response = client.post(f"/lectures/{LECTURE_ID}/extract-text")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 403
    mock_download.assert_not_called()


@patch(
    "app.exams.extract_lecture_text.download_lecture_pdf"
)
@patch(
    "app.exams.extract_lecture_text.get_course_or_404",
    return_value=make_course(),
)
@patch(
    "app.exams.extract_lecture_text.get_lecture_or_404",
    return_value=make_lecture(),
)
def test_other_teacher_cannot_extract_lecture_text(
    mock_get_lecture,
    mock_get_course,
    mock_download,
):
    fake_client = MagicMock()
    override_user(OTHER_TEACHER_ID, fake_client)
    override_teacher(OTHER_TEACHER_ID)

    try:
        response = client.post(f"/lectures/{LECTURE_ID}/extract-text")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 403
    mock_download.assert_not_called()


@patch(
    "app.exams.extract_lecture_text.get_course_or_404",
    return_value=make_course(),
)
@patch(
    "app.exams.extract_lecture_text.get_lecture_or_404",
    return_value=make_lecture(file_path=""),
)
def test_lecture_without_pdf_returns_404(mock_get_lecture, mock_get_course):
    fake_client = MagicMock()
    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.post(f"/lectures/{LECTURE_ID}/extract-text")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 404


@patch(
    "app.exams.extract_lecture_text.download_lecture_pdf",
    return_value=b"%PDF-1.4 broken",
)
@patch(
    "app.exams.extract_lecture_text.get_course_or_404",
    return_value=make_course(),
)
@patch(
    "app.exams.extract_lecture_text.get_lecture_or_404",
    return_value=make_lecture(),
)
def test_corrupted_pdf_returns_422(
    mock_get_lecture,
    mock_get_course,
    mock_download,
):
    fake_client = MagicMock()
    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.post(f"/lectures/{LECTURE_ID}/extract-text")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 422


@patch(
    "app.exams.extract_lecture_text.download_lecture_pdf",
    return_value=make_text_pdf("Hello Lecture"),
)
@patch(
    "app.exams.extract_lecture_text.get_course_or_404",
    return_value=make_course(),
)
@patch(
    "app.exams.extract_lecture_text.get_lecture_or_404",
    return_value=make_lecture(),
)
def test_long_text_is_truncated(
    mock_get_lecture,
    mock_get_course,
    mock_download,
    monkeypatch,
):
    monkeypatch.setattr(constants, "maximum_extracted_characters", 5)
    fake_client = MagicMock()
    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.post(f"/lectures/{LECTURE_ID}/extract-text")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    body = response.json()
    assert body["text"] == "Hello"
    assert body["character_count"] == 5
    assert body["truncated"] is True


def test_openapi_includes_extract_text_route():
    schema = client.get("/openapi.json").json()

    path = "/lectures/{lecture_id}/extract-text"
    assert path in schema["paths"]
    assert schema["paths"][path]["post"]["security"] == [{"HTTPBearer": []}]
