from unittest.mock import patch

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_home_returns_welcome_message():
    response = client.get("/")
    assert response.status_code == 200
    assert response.json()["status"] == "running"


@patch("app.health.health_check.check_supabase_connection")
def test_health_reports_connected_database(mock_check):
    mock_check.return_value = {"connected": True, "reason": "database_reachable"}

    response = client.get("/health")

    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "healthy"
    assert body["database"] == "connected"


@patch("app.health.health_check.check_supabase_connection")
def test_health_returns_503_when_database_is_unreachable(mock_check):
    mock_check.return_value = {"connected": False, "reason": "network_error"}

    response = client.get("/health")

    assert response.status_code == 503
    body = response.json()
    assert body["status"] == "unhealthy"
    assert body["database"] == "disconnected"
    assert body["reason"] == "network_error"
