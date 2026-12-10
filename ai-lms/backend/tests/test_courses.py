from types import SimpleNamespace
from unittest.mock import MagicMock, patch

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from postgrest.exceptions import APIError

from app.main import app
from app.courses.check_course_owner import check_course_owner
from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.authentication.require_teacher import require_teacher

client = TestClient(app)

COURSE_ID = "11111111-1111-1111-1111-111111111111"
TEACHER_ID = "22222222-2222-2222-2222-222222222222"
STUDENT_ID = "33333333-3333-3333-3333-333333333333"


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


def override_user(user_id, fake_client):
    app.dependency_overrides[get_current_user] = lambda: {
        "id": user_id,
        "client": fake_client,
    }


def test_teacher_can_create_course():
    fake_client = MagicMock()
    fake_client.table.return_value.insert.return_value.execute.return_value = (
        SimpleNamespace(data=[make_course()])
    )

    override_user(TEACHER_ID, fake_client)
    app.dependency_overrides[require_teacher] = lambda: {
        "id": TEACHER_ID,
        "role": "teacher",
    }

    try:
        response = client.post(
            "/courses",
            json={"title": "Math", "description": "Algebra"},
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 201
    assert response.json()["title"] == "Math"


def test_list_courses_returns_courses():
    fake_client = MagicMock()
    chain = fake_client.table.return_value.select.return_value.order.return_value
    chain.execute.return_value = SimpleNamespace(data=[make_course()])

    override_user(STUDENT_ID, fake_client)

    try:
        response = client.get("/courses")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert len(response.json()) == 1


@patch("app.courses.get_course.get_course_or_404", return_value=make_course())
def test_get_course_detail(mock_get_course):
    fake_client = MagicMock()
    override_user(STUDENT_ID, fake_client)

    try:
        response = client.get(f"/courses/{COURSE_ID}")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json()["id"] == COURSE_ID


@patch("app.courses.update_course.get_course_or_404", return_value=make_course())
def test_teacher_can_update_own_course(mock_get_course):
    updated_course = make_course(title="Advanced Math")
    fake_client = MagicMock()
    fake_client.table.return_value.update.return_value.eq.return_value.execute.return_value = (
        SimpleNamespace(data=[updated_course])
    )

    override_user(TEACHER_ID, fake_client)
    app.dependency_overrides[require_teacher] = lambda: {
        "id": TEACHER_ID,
        "role": "teacher",
    }

    try:
        response = client.put(
            f"/courses/{COURSE_ID}",
            json={"title": "Advanced Math"},
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json()["title"] == "Advanced Math"


@patch("app.enrollment.enroll_student.get_course_or_404", return_value=make_course())
def test_student_can_enroll(mock_get_course):
    enrollment = {
        "id": "44444444-4444-4444-4444-444444444444",
        "course_id": COURSE_ID,
        "student_id": STUDENT_ID,
        "enrolled_at": "2026-01-02T00:00:00+00:00",
    }
    fake_client = MagicMock()
    fake_client.table.return_value.insert.return_value.execute.return_value = (
        SimpleNamespace(data=[enrollment])
    )

    override_user(STUDENT_ID, fake_client)
    app.dependency_overrides[require_student] = lambda: {
        "id": STUDENT_ID,
        "role": "student",
    }

    try:
        response = client.post(f"/courses/{COURSE_ID}/enroll")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 201
    assert response.json()["student_id"] == STUDENT_ID


@patch("app.enrollment.enroll_student.get_course_or_404", return_value=make_course())
def test_duplicate_enrollment_returns_409(mock_get_course):
    duplicate_error = APIError(
        {
            "code": "23505",
            "message": "duplicate key value",
            "details": None,
            "hint": None,
        }
    )
    fake_client = MagicMock()
    fake_client.table.return_value.insert.return_value.execute.side_effect = (
        duplicate_error
    )

    override_user(STUDENT_ID, fake_client)
    app.dependency_overrides[require_student] = lambda: {
        "id": STUDENT_ID,
        "role": "student",
    }

    try:
        response = client.post(f"/courses/{COURSE_ID}/enroll")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 409


@patch("app.enrollment.list_enrolled_students.get_course_or_404", return_value=make_course())
def test_teacher_can_list_enrolled_students(mock_get_course):
    enrollment = {
        "id": "55555555-5555-5555-5555-555555555555",
        "student_id": STUDENT_ID,
        "enrolled_at": "2026-01-02T00:00:00+00:00",
    }

    enrollments_query = MagicMock()
    enrollments_query.select.return_value = enrollments_query
    enrollments_query.eq.return_value = enrollments_query
    enrollments_query.execute.return_value = SimpleNamespace(data=[enrollment])

    student = {
        "id": STUDENT_ID,
        "full_name": "Student One",
        "email": "student@example.com",
    }

    profiles_query = MagicMock()
    profiles_query.select.return_value = profiles_query
    profiles_query.in_.return_value = profiles_query
    profiles_query.execute.return_value = SimpleNamespace(data=[student])

    fake_client = MagicMock()
    fake_client.table.side_effect = (
        lambda name: enrollments_query if name == "enrollments" else profiles_query
    )

    override_user(TEACHER_ID, fake_client)
    app.dependency_overrides[require_teacher] = lambda: {
        "id": TEACHER_ID,
        "role": "teacher",
    }

    try:
        response = client.get(f"/courses/{COURSE_ID}/students")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    body = response.json()
    assert len(body) == 1
    assert body[0]["full_name"] == "Student One"


def test_owner_check_blocks_other_teacher():
    with pytest.raises(HTTPException) as raised:
        check_course_owner(make_course(), {"id": "another-teacher"})

    assert raised.value.status_code == 403


def test_owner_check_allows_owner():
    assert check_course_owner(make_course(), {"id": TEACHER_ID}) is None
