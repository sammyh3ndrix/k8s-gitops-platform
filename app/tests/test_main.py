import main
import pytest


@pytest.fixture
def client():
    return main.app.test_client()


@pytest.mark.parametrize("path", ["/", "/healthz", "/metrics"])
def test_endpoints_respond(client, path):
    assert client.get(path).status_code == 200


def test_error_rate_controls_work(client, monkeypatch):
    monkeypatch.setattr(main, "MAX_LATENCY_MS", 0)
    monkeypatch.setattr(main, "ERROR_RATE", 0)
    assert client.get("/work").status_code == 200
    monkeypatch.setattr(main, "ERROR_RATE", 1)
    assert client.get("/work").status_code == 500


def test_requests_are_counted_with_the_labels_the_alerts_use(client):
    client.get("/healthz")
    metrics = client.get("/metrics").text
    assert 'http_requests_total{method="GET",path="/healthz",status="200"}' in metrics
    assert "http_request_duration_seconds_bucket" in metrics


def test_unknown_urls_do_not_create_metrics(client):
    client.get("/random-url")
    assert "random-url" not in client.get("/metrics").text
