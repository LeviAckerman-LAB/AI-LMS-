from types import SimpleNamespace
from unittest.mock import MagicMock, patch

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from supabase_auth.errors import AuthApiError

from app.main import app
from app.authentication.get_current_profile import (
    get_current_profile,
)
from app.authentication.get_current_user import get_current_user
from app.authentication.require_student import require_student
from app.authentication.require_teacher import require_teacher

client = TestClient(app)


def make_user(user_id="user-1", email="student@example.com"):
    return SimpleNamespace(id=user_id, email=email)


def test_register_success():
    fake_response = SimpleNamespace(
        user=make_user(),
        session=None,
    )

    with patch("app.authentication.register_student.get_supabase_client") as get_client:
        get_client.return_value.auth.sign_up.return_value = fake_response

        response = client.post(
            "/auth/register",
            json={
                "email": "student@example.com",
                "password": "secret123",
                "full_name": "Test Student",
            },
        )

    assert response.status_code == 201
    body = response.json()
    assert body["needs_email_confirmation"] is True
    assert body["user"]["full_name"] == "Test Student"


def test_login_success():
    fake_session = SimpleNamespace(
        access_token="access-token",
        refresh_token="refresh-token",
        expires_in=3600,
    )
    fake_response = SimpleNamespace(user=make_user(), session=fake_session)

    with patch("app.authentication.login_user.get_supabase_client") as get_client:
        get_client.return_value.auth.sign_in_with_password.return_value = fake_response

        response = client.post(
            "/auth/login",
            json={"email": "student@example.com", "password": "secret123"},
        )

    assert response.status_code == 200
    body = response.json()
    assert body["access_token"] == "access-token"
    assert body["token_type"] == "bearer"


def test_login_with_wrong_password_returns_401():
    error = AuthApiError("Invalid login credentials", 400, "invalid_credentials")

    with patch("app.authentication.login_user.get_supabase_client") as get_client:
        get_client.return_value.auth.sign_in_with_password.side_effect = error

        response = client.post(
            "/auth/login",
            json={"email": "student@example.com", "password": "wrong123"},
        )

    assert response.status_code == 401
    assert response.json()["detail"] == "Incorrect email or password"


def test_me_without_token_returns_401():
    response = client.get("/auth/me")
    assert response.status_code == 401


def test_me_returns_profile():
    fake_profile = {
        "id": "user-1",
        "full_name": "Test Student",
        "email": "student@example.com",
        "role": "student",
        "created_at": None,
    }

    app.dependency_overrides[get_current_profile] = lambda: fake_profile
    try:
        response = client.get("/auth/me")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json()["role"] == "student"


def test_invalid_token_is_rejected():
    error = AuthApiError("Invalid JWT", 401, "invalid_jwt")

    with patch("app.authentication.get_current_user.get_supabase_client") as get_client:
        get_client.return_value.auth.get_user.side_effect = error

        with pytest.raises(HTTPException) as raised:
            get_current_user("bad-token")

    assert raised.value.status_code == 401


def test_malformed_authorization_header_returns_401():
    response = client.get(
        "/auth/me",
        headers={"Authorization": "Token not-a-bearer-token"},
    )
    assert response.status_code == 401


def test_valid_bearer_token_reaches_protected_route():
    fake_user = make_user()
    fake_auth_response = SimpleNamespace(user=fake_user)

    shared_client = MagicMock()
    shared_client.auth.get_user.return_value = fake_auth_response

    profile_query = MagicMock()
    profile_query.select.return_value = profile_query
    profile_query.eq.return_value = profile_query
    profile_query.limit.return_value = profile_query
    profile_query.execute.return_value = SimpleNamespace(
        data=[
            {
                "id": "user-1",
                "full_name": "Test Student",
                "email": "student@example.com",
                "role": "student",
                "created_at": None,
            }
        ]
    )

    fake_user_client = MagicMock()
    fake_user_client.table.return_value = profile_query

    with (
        patch(
            "app.authentication.get_current_user.get_supabase_client",
            return_value=shared_client,
        ),
        patch(
            "app.authentication.get_current_user.get_supabase_client_for_user",
            return_value=fake_user_client,
        ),
    ):
        response = client.get(
            "/auth/me",
            headers={"Authorization": "Bearer test-token"},
        )

    assert response.status_code == 200
    assert response.json()["role"] == "student"


def test_openapi_declares_bearer_security_scheme():
    schema = client.get("/openapi.json").json()

    security_scheme = schema["components"]["securitySchemes"]["HTTPBearer"]
    assert security_scheme["type"] == "http"
    assert security_scheme["scheme"] == "bearer"

    assert schema["paths"]["/courses"]["post"]["security"] == [
        {"HTTPBearer": []}
    ]

    assert "security" not in schema["paths"]["/auth/register"]["post"]
    assert "security" not in schema["paths"]["/auth/login"]["post"]


def test_require_teacher_blocks_student():
    with pytest.raises(HTTPException) as raised:
        require_teacher({"role": "student"})

    assert raised.value.status_code == 403


def test_require_teacher_allows_teacher():
    profile = {"role": "teacher"}
    assert require_teacher(profile) == profile


def test_require_student_blocks_teacher():
    with pytest.raises(HTTPException) as raised:
        require_student({"role": "teacher"})

    assert raised.value.status_code == 403


def test_forgot_password_returns_generic_message():
    with patch(
        "app.authentication.forgot_password.get_supabase_client"
    ) as get_client:
        response = client.post(
            "/auth/forgot-password",
            json={"email": "student@example.com"},
        )

    assert response.status_code == 200
    assert response.json()["message"] == (
        "If an account exists for this email, a password reset link has been sent."
    )
    get_client.return_value.auth.reset_password_for_email.assert_called_once_with(
        "student@example.com",
        {},
    )


def test_forgot_password_passes_redirect_to():
    with patch(
        "app.authentication.forgot_password.get_supabase_client"
    ) as get_client:
        response = client.post(
            "/auth/forgot-password",
            json={
                "email": "student@example.com",
                "redirect_to": "http://localhost:8080/",
            },
        )

    assert response.status_code == 200
    get_client.return_value.auth.reset_password_for_email.assert_called_once_with(
        "student@example.com",
        {"redirect_to": "http://localhost:8080/"},
    )


def test_forgot_password_rejects_invalid_email():
    response = client.post(
        "/auth/forgot-password",
        json={"email": "not-an-email"},
    )

    assert response.status_code == 422


def test_forgot_password_hides_auth_errors():
    error = AuthApiError("User not found", 400, "user_not_found")

    with patch(
        "app.authentication.forgot_password.get_supabase_client"
    ) as get_client:
        get_client.return_value.auth.reset_password_for_email.side_effect = error

        response = client.post(
            "/auth/forgot-password",
            json={"email": "missing@example.com"},
        )

    assert response.status_code == 200
    assert response.json()["message"] == (
        "If an account exists for this email, a password reset link has been sent."
    )


def test_forgot_password_unexpected_error_returns_502():
    with patch(
        "app.authentication.forgot_password.get_supabase_client"
    ) as get_client:
        get_client.return_value.auth.reset_password_for_email.side_effect = (
            RuntimeError("boom")
        )

        response = client.post(
            "/auth/forgot-password",
            json={"email": "student@example.com"},
        )

    assert response.status_code == 502


def test_reset_password_success():
    recovery_user = make_user("11111111-1111-1111-1111-111111111111")
    shared_client = MagicMock()
    shared_client.auth.get_user.return_value = SimpleNamespace(user=recovery_user)

    with patch(
        "app.authentication.reset_password.get_supabase_admin_client",
        return_value=shared_client,
    ):
        response = client.post(
            "/auth/reset-password",
            json={
                "access_token": "recovery-token",
                "new_password": "newsecret1",
            },
        )

    assert response.status_code == 200
    assert response.json()["message"] == (
        "Your password has been updated. You can now sign in."
    )
    shared_client.auth.admin.update_user_by_id.assert_called_once_with(
        "11111111-1111-1111-1111-111111111111",
        {"password": "newsecret1"},
    )


def test_reset_password_invalid_token_returns_401():
    error = AuthApiError("Invalid JWT", 401, "invalid_jwt")

    with patch(
        "app.authentication.reset_password.get_supabase_admin_client"
    ) as get_client:
        get_client.return_value.auth.get_user.side_effect = error

        response = client.post(
            "/auth/reset-password",
            json={
                "access_token": "expired-token",
                "new_password": "newsecret1",
            },
        )

    assert response.status_code == 401
    assert "invalid or has expired" in response.json()["detail"]


def test_reset_password_missing_user_returns_401():
    shared_client = MagicMock()
    shared_client.auth.get_user.return_value = SimpleNamespace(user=None)

    with patch(
        "app.authentication.reset_password.get_supabase_admin_client",
        return_value=shared_client,
    ):
        response = client.post(
            "/auth/reset-password",
            json={
                "access_token": "recovery-token",
                "new_password": "newsecret1",
            },
        )

    assert response.status_code == 401


def test_reset_password_short_password_returns_422():
    response = client.post(
        "/auth/reset-password",
        json={"access_token": "recovery-token", "new_password": "123"},
    )

    assert response.status_code == 422


def test_reset_password_update_failure_returns_502():
    recovery_user = make_user("11111111-1111-1111-1111-111111111111")
    shared_client = MagicMock()
    shared_client.auth.get_user.return_value = SimpleNamespace(user=recovery_user)
    shared_client.auth.admin.update_user_by_id.side_effect = RuntimeError("boom")

    with patch(
        "app.authentication.reset_password.get_supabase_admin_client",
        return_value=shared_client,
    ):
        response = client.post(
            "/auth/reset-password",
            json={
                "access_token": "recovery-token",
                "new_password": "newsecret1",
            },
        )

    assert response.status_code == 502
