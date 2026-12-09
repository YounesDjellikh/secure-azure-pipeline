from fastapi.testclient import TestClient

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
