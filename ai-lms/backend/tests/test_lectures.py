from types import SimpleNamespace
from unittest.mock import MagicMock, patch

from fastapi import HTTPException
from fastapi.testclient import TestClient

from app.main import app
from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher

client = TestClient(app)

COURSE_ID = "11111111-1111-1111-1111-111111111111"
LECTURE_ID = "66666666-6666-6666-6666-666666666666"
TEACHER_ID = "22222222-2222-2222-2222-222222222222"
STUDENT_ID = "33333333-3333-3333-3333-333333333333"
OTHER_TEACHER_ID = "77777777-7777-7777-7777-777777777777"
FILE_PATH = f"{COURSE_ID}/abc123_week1.pdf"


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


@patch("app.lectures.create_lecture.upload_pdf")
@patch("app.lectures.create_lecture.get_course_or_404", return_value=make_course())
def test_teacher_can_upload_lecture(mock_get_course, mock_upload):
    fake_client = MagicMock()
    fake_client.table.return_value.insert.return_value.execute.return_value = (
        SimpleNamespace(data=[make_lecture()])
    )

    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.post(
            f"/courses/{COURSE_ID}/lectures",
            data={"title": "Week 1", "description": "Introduction"},
            files={
                "file": ("week1.pdf", b"%PDF-1.4 fake pdf", "application/pdf")
            },
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 201
    assert response.json()["title"] == "Week 1"
    mock_upload.assert_called_once()
    uploaded_path = mock_upload.call_args.args[1]
    assert uploaded_path.startswith(f"{COURSE_ID}/")


@patch("app.lectures.create_lecture.upload_pdf")
@patch("app.lectures.create_lecture.get_course_or_404", return_value=make_course())
def test_text_file_upload_is_accepted(mock_get_course, mock_upload):
    fake_client = MagicMock()
    fake_client.table.return_value.insert.return_value.execute.return_value = (
        SimpleNamespace(
            data=[make_lecture(file_type="txt", mime_type="text/plain")]
        )
    )

    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.post(
            f"/courses/{COURSE_ID}/lectures",
            data={"title": "Notes"},
            files={"file": ("notes.txt", b"hello", "text/plain")},
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 201
    assert response.json()["file_type"] == "txt"
    mock_upload.assert_called_once()


@patch("app.lectures.create_lecture.upload_pdf")
@patch("app.lectures.create_lecture.get_course_or_404", return_value=make_course())
def test_fake_pdf_content_is_rejected(mock_get_course, mock_upload):
    fake_client = MagicMock()

    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.post(
            f"/courses/{COURSE_ID}/lectures",
            data={"title": "Fake PDF"},
            files={"file": ("fake.pdf", b"not really a pdf", "application/pdf")},
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 400
    mock_upload.assert_not_called()


@patch("app.lectures.create_lecture.get_course_or_404", return_value=make_course())
def test_student_cannot_upload_lecture(mock_get_course):
    fake_client = MagicMock()

    def deny_teacher():
        raise HTTPException(status_code=403, detail="Teacher access required")

    app.dependency_overrides[get_current_user] = lambda: {
        "id": STUDENT_ID,
        "client": fake_client,
    }
    app.dependency_overrides[require_teacher] = deny_teacher

    try:
        response = client.post(
            f"/courses/{COURSE_ID}/lectures",
            data={"title": "Week 1"},
            files={"file": ("week1.pdf", b"%PDF-1.4", "application/pdf")},
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 403


@patch("app.lectures.list_lectures.get_course_or_404", return_value=make_course())
def test_list_lectures_returns_lectures(mock_get_course):
    fake_client = MagicMock()
    chain = (
        fake_client.table.return_value.select.return_value.eq.return_value.order.return_value
    )
    chain.execute.return_value = SimpleNamespace(data=[make_lecture()])

    override_user(STUDENT_ID, fake_client)

    try:
        response = client.get(f"/courses/{COURSE_ID}/lectures")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert len(response.json()) == 1


@patch("app.lectures.get_lecture.get_lecture_or_404", return_value=make_lecture())
def test_get_lecture_detail(mock_get_lecture):
    fake_client = MagicMock()
    override_user(STUDENT_ID, fake_client)

    try:
        response = client.get(f"/lectures/{LECTURE_ID}")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json()["id"] == LECTURE_ID


@patch("app.lectures.update_lecture.get_course_or_404", return_value=make_course())
@patch("app.lectures.update_lecture.get_lecture_or_404", return_value=make_lecture())
def test_teacher_can_update_own_lecture(mock_get_lecture, mock_get_course):
    updated_lecture = make_lecture(title="Week 1 Updated")
    fake_client = MagicMock()
    fake_client.table.return_value.update.return_value.eq.return_value.execute.return_value = (
        SimpleNamespace(data=[updated_lecture])
    )

    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.put(
            f"/lectures/{LECTURE_ID}",
            json={"title": "Week 1 Updated"},
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json()["title"] == "Week 1 Updated"


@patch("app.lectures.update_lecture.get_course_or_404", return_value=make_course())
@patch("app.lectures.update_lecture.get_lecture_or_404", return_value=make_lecture())
def test_other_teacher_cannot_update_lecture(mock_get_lecture, mock_get_course):
    fake_client = MagicMock()

    override_user(OTHER_TEACHER_ID, fake_client)
    override_teacher(OTHER_TEACHER_ID)

    try:
        response = client.put(
            f"/lectures/{LECTURE_ID}",
            json={"title": "Hacked"},
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 403


@patch("app.lectures.delete_lecture.delete_pdf")
@patch("app.lectures.delete_lecture.get_course_or_404", return_value=make_course())
@patch("app.lectures.delete_lecture.get_lecture_or_404", return_value=make_lecture())
def test_teacher_can_delete_lecture(
    mock_get_lecture,
    mock_get_course,
    mock_delete_pdf,
):
    fake_client = MagicMock()
    fake_client.table.return_value.delete.return_value.eq.return_value.execute.return_value = (
        SimpleNamespace(data=[make_lecture()])
    )

    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.delete(f"/lectures/{LECTURE_ID}")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 204
    mock_delete_pdf.assert_called_once_with(fake_client, FILE_PATH)


@patch("app.lectures.download_lecture.create_signed_url", return_value="https://example.com/signed")
@patch("app.lectures.download_lecture.get_lecture_or_404", return_value=make_lecture())
def test_download_returns_signed_url(mock_get_lecture, mock_create_signed_url):
    fake_client = MagicMock()
    override_user(STUDENT_ID, fake_client)

    try:
        response = client.get(f"/lectures/{LECTURE_ID}/download")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    body = response.json()
    assert body["signed_url"] == "https://example.com/signed"
    assert body["expires_in"] == 3600


def test_openapi_includes_lecture_routes():
    schema = client.get("/openapi.json").json()

    assert "/courses/{course_id}/lectures" in schema["paths"]
    assert "/lectures/{lecture_id}" in schema["paths"]
    assert "/lectures/{lecture_id}/download" in schema["paths"]

    assert schema["paths"]["/courses/{course_id}/lectures"]["post"]["security"] == [
        {"HTTPBearer": []}
    ]
