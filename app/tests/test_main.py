from fastapi.testclient import TestClient

import main
from main import app

client = TestClient(app)


def test_health_returns_ok():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_root_reports_version():
    response = client.get("/")
    assert response.status_code == 200
    assert "version" in response.json()


def test_root_links_to_docs():
    response = client.get("/")
    docs_path = response.json()["docs"]
    assert docs_path == "/docs"
    assert client.get(docs_path).status_code == 200


def test_root_reports_environment():
    response = client.get("/")
    assert response.json()["environment"] == "local"


def test_root_fails_when_fault_injection_is_on(monkeypatch):
    monkeypatch.setattr(main, "FAULT_INJECTION", True)
    response = client.get("/")
    assert response.status_code == 500


def test_health_stays_ok_when_fault_injection_is_on(monkeypatch):
    # The drill breaks the main endpoint, not the probe, so the replica keeps running
    # and the errors reach the HTTP 5xx alert instead of a restart loop.
    monkeypatch.setattr(main, "FAULT_INJECTION", True)
    assert client.get("/health").status_code == 200
