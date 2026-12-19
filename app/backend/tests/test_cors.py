import sys
import threading
from types import SimpleNamespace

import pytest
from fastapi.testclient import TestClient

from api import queries, ratelimit
from api.deps import get_conn
from api.main import app
from ml import sentiment

ORIGIN = "http://allowed.test"


@pytest.fixture
def client():
    app.dependency_overrides[get_conn] = lambda: None
    ratelimit.headline_client.reset()
    ratelimit.headline_global.reset()
    yield TestClient(app)
    app.dependency_overrides.clear()


def preflight(client, origin, method="POST", headers="content-type,x-client-id"):
    return client.options("/headline/check", headers={
        "Origin": origin, "Access-Control-Request-Method": method,
        "Access-Control-Request-Headers": headers})


def assert_cors(response, status_code):
    assert response.status_code == status_code
    assert response.headers["access-control-allow-origin"] == ORIGIN
    assert "access-control-allow-credentials" not in response.headers


def test_preflight_allowed_origin(client):
    for origin in (ORIGIN, "http://second.test"):
        response = preflight(client, origin)
        assert response.status_code == 200
        assert response.headers["access-control-allow-origin"] == origin
    assert response.headers["access-control-allow-methods"] == "GET, POST, PATCH"
    allowed = response.headers["access-control-allow-headers"].lower()
    assert "content-type" in allowed and "x-client-id" in allowed
    assert "access-control-allow-credentials" not in response.headers


def test_preflight_rejects_unknown_origin_method_and_header(client):
    response = preflight(client, "http://evil.test")
    assert response.status_code == 400
    assert "access-control-allow-origin" not in response.headers
    assert preflight(client, ORIGIN, method="DELETE").status_code == 400
    assert preflight(client, ORIGIN, headers="x-other").status_code == 400


def test_no_cors_header_for_unknown_origin(client):
    response = client.get("/stocks/1;drop/range", headers={"Origin": "http://evil.test"})
    assert "access-control-allow-origin" not in response.headers


def test_error_responses_carry_cors_headers(client, monkeypatch):
    headers = {"Origin": ORIGIN}
    assert_cors(client.get("/does-not-exist", headers=headers), 404)
    assert_cors(client.get("/stocks/1;drop/range", headers=headers), 422)
    too_big = client.post("/headline/check", content=b"x" * 20000,
                          headers={"Origin": ORIGIN, "Content-Type": "application/json"})
    assert_cors(too_big, 413)

    monkeypatch.setattr(ratelimit.headline_client, "max_calls", 1)
    ratelimit.headline_client.check("ip:testclient")
    assert_cors(client.post("/headline/check", json={"text": "a"}, headers=headers), 429)


def test_unexpected_error_is_500_with_cors_headers(client, monkeypatch):
    def boom(conn):
        raise RuntimeError("password=hunter2")

    monkeypatch.setattr(queries, "list_stocks", boom)
    response = client.get("/stocks", headers={"Origin": ORIGIN})
    assert_cors(response, 500)
    assert response.json() == {"detail": "terjadi kesalahan pada server"}


def join_preload_threads():
    for thread in threading.enumerate():
        if thread.name == "preload_model":
            thread.join(timeout=5)


def test_preload_off_by_default(monkeypatch):
    calls = []
    monkeypatch.setattr(sentiment, "score_texts", calls.append)
    with TestClient(app):
        join_preload_threads()
    assert calls == []


def test_preload_does_not_block_startup(monkeypatch):
    release = threading.Event()
    finished = threading.Event()

    def slow_scores(texts):
        release.wait(timeout=5)
        finished.set()

    monkeypatch.setenv("PRELOAD_MODEL", "1")
    monkeypatch.setattr(sentiment, "score_texts", slow_scores)
    with TestClient(app):
        started_before_model = not finished.is_set()
        release.set()
        join_preload_threads()
    assert started_before_model
    assert finished.is_set()


def test_preload_failure_is_only_logged(monkeypatch, caplog):
    def boom(texts):
        raise RuntimeError("no model")

    monkeypatch.setenv("PRELOAD_MODEL", "1")
    monkeypatch.setattr(sentiment, "score_texts", boom)
    with TestClient(app):
        join_preload_threads()
    assert "sentiment model preload failed" in caplog.text


def test_failed_model_load_leaves_no_partial_state(monkeypatch):
    def boom(model_dir):
        raise OSError("model files missing")

    fake_torch = SimpleNamespace(cuda=SimpleNamespace(is_available=lambda: False))
    fake_transformers = SimpleNamespace(
        AutoTokenizer=SimpleNamespace(from_pretrained=lambda model_dir: object()),
        AutoModelForSequenceClassification=SimpleNamespace(from_pretrained=boom))
    monkeypatch.setitem(sys.modules, "torch", fake_torch)
    monkeypatch.setitem(sys.modules, "transformers", fake_transformers)
    monkeypatch.setattr(sentiment, "_state", {})
    with pytest.raises(OSError):
        sentiment._load()
    assert sentiment._state == {}
