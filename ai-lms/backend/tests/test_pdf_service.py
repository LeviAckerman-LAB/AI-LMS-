import io
from unittest.mock import MagicMock, patch

import pytest
from fastapi import HTTPException, UploadFile
from starlette.datastructures import Headers
from storage3.exceptions import StorageApiError

from app.configuration.get_supabase_client_for_user import (
    get_supabase_client_for_user,
)
from app.lectures import constants
from app.lectures.validate_pdf import validate_pdf
from app.lectures.build_storage_path import build_storage_path
from app.lectures.upload_pdf import upload_pdf
from app.lectures.create_signed_url import create_signed_url

COURSE_ID = "11111111-1111-1111-1111-111111111111"


def make_upload_file(
    data: bytes,
    filename: str = "lecture.pdf",
    content_type: str = "application/pdf",
) -> UploadFile:
    return UploadFile(
        file=io.BytesIO(data),
        filename=filename,
        headers=Headers({"content-type": content_type}),
    )


def test_non_pdf_content_type_is_rejected():
    upload = make_upload_file(
        b"%PDF-1.4",
        filename="notes.txt",
        content_type="text/plain",
    )

    with pytest.raises(HTTPException) as raised:
        validate_pdf(upload)

    assert raised.value.status_code == 400


def test_fake_pdf_content_is_rejected():
    upload = make_upload_file(b"this is not a pdf")

    with pytest.raises(HTTPException) as raised:
        validate_pdf(upload)

    assert raised.value.status_code == 400


def test_oversized_pdf_is_rejected(monkeypatch):
    monkeypatch.setattr(constants, "maximum_pdf_bytes", 10)
    upload = make_upload_file(b"%PDF-1.4" + b"x" * 20)

    with pytest.raises(HTTPException) as raised:
        validate_pdf(upload)

    assert raised.value.status_code == 413


def test_storage_path_uses_course_folder_and_safe_name():
    path = build_storage_path(COURSE_ID, "../../my notes.pdf")

    assert path.startswith(f"{COURSE_ID}/")
    assert path.count("/") == 1
    assert path.endswith(".pdf")
    assert ".." not in path.split("/", 1)[1]


def test_create_signed_url_returns_storage_url():
    fake_client = MagicMock()
    fake_client.storage.from_.return_value.create_signed_url.return_value = {
        "signedURL": "https://example.com/file.pdf"
    }

    url = create_signed_url(fake_client, "course/file.pdf")

    assert url == "https://example.com/file.pdf"


def test_upload_pdf_maps_storage_error_to_502():
    fake_client = MagicMock()
    fake_client.storage.from_.return_value.upload.side_effect = StorageApiError(
        "upload failed",
        "StorageError",
        500,
    )

    with pytest.raises(HTTPException) as raised:
        upload_pdf(fake_client, "course/file.pdf", b"%PDF-1.4")

    assert raised.value.status_code == 502


@patch("app.configuration.get_supabase_client_for_user.create_client")
def test_user_client_sends_token_to_storage(mock_create_client, monkeypatch):
    fake_client = MagicMock()
    fake_client.options.headers = {"apikey": "test-key"}
    mock_create_client.return_value = fake_client

    monkeypatch.setenv("SUPABASE_URL", "https://example.supabase.co")
    monkeypatch.setenv("SUPABASE_KEY", "test-key")

    result = get_supabase_client_for_user("user-token")

    assert result is fake_client
    fake_client.postgrest.auth.assert_called_once_with("user-token")
    assert fake_client.options.headers["Authorization"] == "Bearer user-token"
