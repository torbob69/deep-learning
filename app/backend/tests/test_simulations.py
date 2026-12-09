import importlib
import json
import math
import os
import sys
import time
from datetime import date, datetime, timedelta, timezone
from types import SimpleNamespace
from uuid import uuid4

import numpy as np
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text
from starlette.websockets import WebSocketDisconnect

from api import queries, ratelimit, ws
from api.deps import get_conn
from api.main import app
from core.errors import UserError
from core.z_history import z_pool
from ml.chronos import CONFIG
from worker import simulation
from worker.calendar import trading_days

TEST_DATABASE_URL = os.environ.get("TEST_DATABASE_URL")
needs_db = pytest.mark.skipif(not TEST_DATABASE_URL, reason="TEST_DATABASE_URL tidak diisi")

CLIENT = "client-abcdef12"
ORIGIN = "http://allowed.test"
JOB = "11111111-2222-3333-4444-555555555555"


def history(days=120, seed=1):
    rng = np.random.default_rng(seed)
    close = 100.0
    rows = []
    for index in range(days):
        close *= math.exp(rng.normal(0, 0.02))
        rows.append((date(2025, 1, 1) + timedelta(days=index), close, 0.02))
    return rows


def body(**changes):
    data = {"client_id": CLIENT, "type": "forward", "portfolio": [{"ticker": "nvda", "usd": 5000}],
            "horizon_days": 21, "scenarios": 1000}
    data.update(changes)
    return data


def reset_limits():
    ratelimit.simulation_client.reset()
    ratelimit.simulation_global.reset()


@pytest.fixture
def client():
    app.dependency_overrides[get_conn] = lambda: None
    reset_limits()
    yield TestClient(app)
    app.dependency_overrides.clear()
    reset_limits()


@pytest.fixture
def jobs(monkeypatch):
    state = SimpleNamespace(inserted=[], queued=0, row=None)

    def insert(conn, client_id, job_type, params):
        state.inserted.append((client_id, job_type, params))
        return JOB

    monkeypatch.setattr(queries, "stock_exists", lambda conn, t: t in ("NVDA", "AAPL"))
    monkeypatch.setattr(queries, "count_queued_jobs", lambda conn: state.queued)
    monkeypatch.setattr(queries, "insert_sim_job", insert)
    monkeypatch.setattr(queries, "get_sim_job", lambda conn, job_id: state.row)
    return state


def test_create_forward_job(client, jobs):
    response = client.post("/simulations", json=body(start_date="2026-02-02"))
    assert response.status_code == 201
    assert response.json() == {"job_id": JOB}
    assert jobs.inserted == [(CLIENT, "forward", {
        "portfolio": [{"ticker": "NVDA", "usd": 5000.0}], "horizon_days": 21, "scenarios": 1000,
        "start_date": None})]


def test_create_backtest_job_keeps_start_date(client, jobs):
    assert client.post("/simulations", json=body(type="backtest", start_date="2026-02-02")).status_code == 201
    assert jobs.inserted[0][2]["start_date"] == "2026-02-02"


@pytest.mark.parametrize("changes", [
    {"portfolio": []},
    {"portfolio": [{"ticker": "A" + chr(65 + i), "usd": 1} for i in range(11)]},
    {"portfolio": [{"ticker": "NVDA", "usd": 1}, {"ticker": "nvda", "usd": 2}]},
    {"portfolio": [{"ticker": "NVDA", "usd": 0}]},
    {"portfolio": [{"ticker": "NVDA", "usd": 1e12}]},
    {"horizon_days": 64},
    {"horizon_days": 0},
    {"scenarios": 10001},
    {"scenarios": 10},
    {"type": "other"},
    {"type": "backtest"},
    {"type": "backtest", "start_date": "9999-01-01"},
    {"client_id": "x"},
])
def test_create_rejects_bad_input(client, jobs, changes):
    response = client.post("/simulations", json=body(**changes))
    assert response.status_code == 422
    assert isinstance(response.json()["detail"], str)
    assert jobs.inserted == []


def test_create_rejects_non_finite_amount(client, jobs):
    raw = json.dumps(body(portfolio=[{"ticker": "NVDA", "usd": float("inf")}]))
    response = client.post("/simulations", content=raw, headers={"Content-Type": "application/json"})
    assert response.status_code == 422
    assert jobs.inserted == []


def test_unknown_ticker_and_full_queue(client, jobs):
    assert client.post("/simulations", json=body(portfolio=[{"ticker": "ZZZ", "usd": 1}])).status_code == 404
    jobs.queued = 100
    assert client.post("/simulations", json=body()).status_code == 429
    assert jobs.inserted == []


def test_rate_limit_per_client_and_global(client, jobs):
    for _ in range(5):
        assert client.post("/simulations", json=body()).status_code == 201
    assert client.post("/simulations", json=body()).status_code == 429
    codes = []
    for index in range(10):
        codes.append(client.post("/simulations", json=body(client_id=f"other-client-{index}")).status_code)
    assert 429 in codes
    assert len(jobs.inserted) == 10


def test_get_job_returns_stored_error(client, jobs):
    jobs.row = ("failed", 40, None, None)
    response = client.get("/simulations/" + JOB)
    assert response.json() == {"job_id": JOB, "status": "failed", "progress": 40, "result": None,
                               "error": "simulasi gagal dijalankan"}
    jobs.row = ("done", 100, {"fan": {}}, None)
    assert client.get("/simulations/" + JOB).json()["result"] == {"fan": {}}
    jobs.row = None
    assert client.get("/simulations/" + JOB).status_code == 404
    assert client.get("/simulations/not-a-uuid").status_code == 422


def test_chunked_body_without_length_is_limited(client, jobs):
    def chunks():
        for _ in range(40):
            yield b"x" * 1024

    response = client.post("/simulations", content=chunks(), headers={"Content-Type": "application/json"})
    assert response.status_code == 413
    assert jobs.inserted == []


def test_z_pool_uses_common_days_only():
    first = history(100, seed=1)
    second = history(100, seed=2)[30:]
    z = z_pool([first, second])
    assert z.shape == (69 - 20, 2)
    with pytest.raises(ValueError):
        z_pool([history(20)])


@pytest.fixture
def market(monkeypatch):
    class Connection:
        def __enter__(self):
            return None

        def __exit__(self, *args):
            return False

    monkeypatch.setattr(simulation, "engine", SimpleNamespace(connect=lambda: Connection()))
    monkeypatch.setattr(queries, "latest_as_of_day", lambda conn, t: date(2026, 12, 4))
    monkeypatch.setattr(queries, "kappa_fits", lambda conn: [(date(2026, 1, 1), 1.2)])
    monkeypatch.setattr(queries, "forecast_q50", lambda conn, t, d, max_h: {h: 0.02 for h in range(1, max_h + 1)})
    monkeypatch.setattr(queries, "sigma_history", lambda conn, t, d: [0.01, 0.03])
    monkeypatch.setattr(queries, "history_rows", lambda conn, t, d, count: history(seed=len(t)))


def test_forward_sigma_uses_kappa_then_year_mean(market):
    histories, sigma_hats = simulation.load_forward_inputs(["NVDA", "XOM"], 23)
    assert len(histories) == 2
    assert len(sigma_hats) == 23
    assert sigma_hats[0] == pytest.approx([0.024, 0.024])
    assert sigma_hats[20] == pytest.approx([0.024, 0.024])
    assert sigma_hats[21] == pytest.approx([0.02, 0.02])


def test_forward_result_shape(market):
    seen = []
    params = {"portfolio": [{"ticker": "NVDA", "usd": 3000}, {"ticker": "XOM", "usd": 1000}],
              "horizon_days": 63, "scenarios": 500, "start_date": None}
    result = simulation.run_forward(params, seen.append)
    assert set(result) == {"fan", "metrics"}
    assert set(result["fan"]) == {"p5", "p25", "p50", "p75", "p95"}
    assert len(result["fan"]["p50"]) == 64
    assert result["metrics"]["start_value"] == 4000
    assert len(result["metrics"]["risk_contribution"]) == 2
    assert seen == sorted(seen) and seen[-1] == 90
    json.dumps(result, allow_nan=False)


@pytest.fixture
def recorded(monkeypatch):
    log = []
    monkeypatch.setattr(simulation, "set_progress", lambda job_id, p: log.append(("progress", p)))
    monkeypatch.setattr(simulation, "finish_job", lambda job_id, r: log.append(("done", r)))
    monkeypatch.setattr(simulation, "fail_job", lambda job_id, m: log.append(("failed", m)))
    return log


def test_backtest_job_calls_backtest_module(monkeypatch, recorded):
    def run_backtest(params, progress):
        for percent in (0, 10, 10, 100):
            progress(percent)
        return {"fan": {}, "metrics": {}, "actual": {}}

    monkeypatch.setitem(sys.modules, "worker.backtest", SimpleNamespace(run_backtest=run_backtest))
    simulation.run_job(JOB, "backtest", {})
    assert recorded == [("progress", 10), ("progress", 99),
                        ("done", {"fan": {}, "metrics": {}, "actual": {}})]


@pytest.mark.parametrize("error, shown", [
    (UserError("Tanggal mulai bukan hari bursa"), "Tanggal mulai bukan hari bursa"),
    (ValueError("password=hunter2 at db:5432"), "simulasi gagal dijalankan"),
])
def test_failing_job_only_exposes_user_errors(monkeypatch, recorded, error, shown):
    def boom(params, progress):
        raise error

    monkeypatch.setattr(simulation, "run_forward", boom)
    simulation.run_job(JOB, "forward", {})
    assert recorded == [("failed", shown)]


def test_stoploss_hit_probability(client, monkeypatch):
    rows = history(400)
    monkeypatch.setattr(queries, "stock_exists", lambda conn, t: True)
    monkeypatch.setattr(queries, "latest_as_of_day", lambda conn, t: date(2026, 12, 4))
    monkeypatch.setattr(queries, "kappa_fits", lambda conn: [])
    monkeypatch.setattr(queries, "forecast_q50", lambda conn, t, d, max_h: {h: 0.02 for h in range(1, max_h + 1)})
    market = {"close": 100.0}
    history_before = []

    def history_rows(conn, ticker, before_day, count):
        history_before.append(before_day)
        return rows

    # a close newer than the forecast: paths start from it, the z pool still stops before as_of_day
    monkeypatch.setattr(queries, "last_prices", lambda conn, t, c: [(date(2026, 12, 7), market["close"])])
    monkeypatch.setattr(queries, "history_rows", history_rows)
    monkeypatch.setattr(queries, "live_quotes", lambda conn, ticker=None: [])
    first = client.post("/stoploss", json={"ticker": "NVDA"}).json()
    probabilities = [p["hit_prob_1m"] for p in first["profiles"]]
    assert 0 <= probabilities[2] <= probabilities[1] <= probabilities[0] <= 1
    assert probabilities[0] > 0
    assert client.post("/stoploss", json={"ticker": "NVDA"}).json() == first
    above_market = client.post("/stoploss", json={"ticker": "NVDA", "entry_price": 200.0}).json()
    assert above_market["profiles"][0]["hit_prob_1m"] == 1.0
    assert set(history_before) == {date(2026, 12, 4)}
    market["close"] = 50.0
    fallen = client.post("/stoploss", json={"ticker": "NVDA", "entry_price": 100.0}).json()
    assert fallen["profiles"][0]["hit_prob_1m"] == 1.0
    # a fresh live price replaces the close as the start of the paths; entry_price still sets the stop
    from api.routers import live
    now = datetime(2026, 12, 9, 15, 0, tzinfo=timezone.utc)
    market["close"] = 100.0
    monkeypatch.setattr(live, "utc_now", lambda: now)
    monkeypatch.setattr(queries, "live_quotes", lambda conn, ticker=None: [
        ("NVDA", datetime(2026, 12, 9, 14, 55, tzinfo=timezone.utc), 50.0, date(2026, 12, 9), date(2026, 12, 8), 100.0)])
    live_start = client.post("/stoploss", json={"ticker": "NVDA", "entry_price": 100.0}).json()
    assert live_start["price_source"] == "live" and live_start["profiles"][0]["hit_prob_1m"] == 1.0


def event(event_id, event_type, **data):
    return {"id": event_id, "type": event_type, "data": data}


@pytest.fixture
def socket(monkeypatch):
    calls = []
    stored = [event(5, "news.updated", count=1)]

    def events_since(conn, after_id, types, job_ids, limit):
        calls.append((after_id, sorted(types), job_ids))
        return list(stored)

    monkeypatch.setattr(queries, "events_since", events_since)
    monkeypatch.setattr(ws.hub, "start", lambda: None)
    ws.hub.ready.set()
    ws.hub.subscribers.clear()
    yield SimpleNamespace(client=TestClient(app), calls=calls, stored=stored)
    ws.hub.subscribers.clear()
    ws.hub.ready.clear()


def subscribe(topics, **extra):
    return {"action": "subscribe", "topics": topics, **extra}


def test_ws_replays_then_streams_subscribed_topics(socket):
    with socket.client.websocket_connect("/ws", headers={"Origin": ORIGIN}) as connection:
        connection.send_json(subscribe(["news", "sim:" + JOB], last_event_id=4))
        assert connection.receive_json() == event(5, "news.updated", count=1)
        ws.hub.publish(event(5, "news.updated", count=1))
        ws.hub.publish(event(6, "forecast.updated", as_of_day="2026-12-04"))
        ws.hub.publish(event(7, "sim.progress", job_id=str(uuid4()), progress=10))
        ws.hub.publish(event(8, "sim.done", job_id=JOB, status="done"))
        assert connection.receive_json() == event(8, "sim.done", job_id=JOB, status="done")
    assert socket.calls == [(4, ["news.updated"], [JOB])]


def test_ws_without_last_event_id_replays_only_sim_jobs(socket):
    socket.stored.clear()
    with socket.client.websocket_connect("/ws") as connection:
        connection.send_json(subscribe(["news", "sim:" + JOB]))
        time.sleep(0.3)
        ws.hub.publish(event(9, "news.updated", count=2))
        assert connection.receive_json()["id"] == 9
    assert socket.calls == [(0, [], [JOB])]


def test_ws_ping(socket, monkeypatch):
    monkeypatch.setattr(ws, "PING_SECONDS", 0.05)
    with socket.client.websocket_connect("/ws") as connection:
        assert connection.receive_json() == {"type": "ping"}


def close_code(connection):
    with pytest.raises(WebSocketDisconnect) as closed:
        while True:
            connection.receive_json()
    return closed.value.code


@pytest.mark.parametrize("message,code", [
    ("not json", 1008),
    ("[1]", 1008),
    ('{"action": "publish", "topics": ["news"]}', 1008),
    (json.dumps(subscribe([])), 1008),
    (json.dumps(subscribe(["admin"])), 1008),
    (json.dumps(subscribe(["sim:../x"])), 1008),
    (json.dumps(subscribe([5])), 1008),
    (json.dumps(subscribe(["news"] * 21)), 1008),
    (json.dumps(subscribe(["news"], last_event_id=-1)), 1008),
    (json.dumps(subscribe(["news"], last_event_id="1")), 1008),
    ("x" * 3000, 1009),
])
def test_ws_rejects_bad_messages(socket, message, code):
    with socket.client.websocket_connect("/ws") as connection:
        connection.send_text(message)
        assert close_code(connection) == code
    assert ws.hub.subscribers == set()


def test_ws_limits_message_rate(socket):
    with socket.client.websocket_connect("/ws") as connection:
        for _ in range(11):
            connection.send_json(subscribe(["news"]))
        assert close_code(connection) == 1008


def test_ws_closes_silent_connection(socket, monkeypatch):
    monkeypatch.setattr(ws, "SUBSCRIBE_SECONDS", 0.05)
    with socket.client.websocket_connect("/ws") as connection:
        assert close_code(connection) == 1008


def test_ws_checks_origin_and_connection_cap(socket, monkeypatch):
    with pytest.raises(WebSocketDisconnect):
        with socket.client.websocket_connect("/ws", headers={"Origin": "http://evil.test"}):
            pass
    monkeypatch.setattr(ws, "MAX_CONNECTIONS", 1)
    with socket.client.websocket_connect("/ws"):
        with pytest.raises(WebSocketDisconnect) as refused:
            with socket.client.websocket_connect("/ws"):
                pass
        assert refused.value.code == 1013


# --- real PostgreSQL ---------------------------------------------------------

TABLES = "events, sim_jobs, vol_daily, vol_forecasts, kappa_fits, prices_daily, stocks"


@pytest.fixture
def db(monkeypatch):
    engine = create_engine(TEST_DATABASE_URL)
    assert "test" in engine.url.database
    for name in ("db.session", "api.deps", "api.ws", "worker.simulation", "worker.backtest"):
        monkeypatch.setattr(importlib.import_module(name), "engine", engine)
    with engine.begin() as conn:
        conn.execute(text(f"truncate {TABLES} cascade"))
    reset_limits()
    yield engine
    with engine.begin() as conn:
        conn.execute(text(f"truncate {TABLES} cascade"))
    engine.dispose()


def seed_market(engine, tickers=("NVDA", "AAPL")):
    days = trading_days(date(2025, 6, 1), date(2026, 12, 4))
    with engine.begin() as conn:
        for number, ticker in enumerate(tickers):
            conn.execute(text("insert into stocks (ticker, name, sector) values (:t, :t, 'Tech')"), {"t": ticker})
            rows = []
            for index, row in enumerate(history(len(days), seed=number)):
                rows.append({"t": ticker, "d": days[index], "c": round(row[1], 4)})
            conn.execute(text("""insert into prices_daily values (:t, :d, :c, :c, :c, :c, 1000)"""), rows)
            conn.execute(text("insert into vol_daily values (:t, :d, 0.02)"), rows)
            forecasts = []
            for as_of_day in (date(2026, 9, 1), days[-1]):
                for h in range(1, 22):
                    forecasts.append({"t": ticker, "d": as_of_day, "h": h, "c": CONFIG})
            conn.execute(text("insert into vol_forecasts values (:t, :d, :h, 0.01, 0.02, 0.03, :c)"), forecasts)
        conn.execute(text("""insert into kappa_fits (valid_from, kappa, n_obs, window_start, window_end)
                             values ('2026-01-05', 1.2, 100, '2025-10-01', '2026-01-02')"""))


def post_job(client, **changes):
    response = client.post("/simulations", json=body(**changes))
    assert response.status_code == 201, response.text
    return response.json()["job_id"]


def all_events(engine):
    with engine.connect() as conn:
        return conn.execute(text("select id, type, payload from events order by id")).all()


@needs_db
def test_db_job_is_notified_run_and_stored(db):
    import psycopg

    from db.session import listen_dsn

    seed_market(db)
    client = TestClient(app)
    with psycopg.connect(listen_dsn(), autocommit=True) as listener:
        listener.execute("listen job_created")
        listener.execute("listen events")
        job_id = post_job(client, portfolio=[{"ticker": "NVDA", "usd": 5000}, {"ticker": "AAPL", "usd": 1000}],
                          horizon_days=63, scenarios=2000)
        assert client.get("/simulations/" + job_id).json()["status"] == "queued"
        assert simulation.run_next_job() is True
        assert simulation.run_next_job() is False
        received = list(listener.notifies(timeout=1))
    job = client.get("/simulations/" + job_id).json()
    assert (job["status"], job["progress"], job["error"]) == ("done", 100, None)
    assert len(job["result"]["fan"]["p50"]) == 64
    assert job["result"]["metrics"]["start_value"] == 6000
    events = all_events(db)
    assert [n.payload for n in received if n.channel == "job_created"] == [job_id]
    assert [int(n.payload) for n in received if n.channel == "events"] == [e[0] for e in events]
    assert events[-1][1:] == ("sim.done", {"job_id": job_id, "status": "done"})
    assert all(e[1] == "sim.progress" and e[2]["job_id"] == job_id for e in events[:-1])


@needs_db
def test_db_backtest_job(db):
    seed_market(db)
    client = TestClient(app)
    job_id = post_job(client, type="backtest", start_date="2026-09-01")
    assert simulation.run_next_job()
    job = client.get("/simulations/" + job_id).json()
    assert job["status"] == "done"
    assert {"fan", "metrics", "actual"} <= set(job["result"])


@needs_db
def test_db_failed_job(db):
    with db.begin() as conn:
        conn.execute(text("insert into stocks (ticker, name, sector) values ('NVDA', 'n', 'Tech')"))
    client = TestClient(app)
    job_id = post_job(client)
    assert simulation.run_next_job()
    job = client.get("/simulations/" + job_id).json()
    assert (job["status"], job["error"]) == ("failed", "forecast belum tersedia untuk NVDA")
    with db.connect() as conn:
        assert "forecast belum tersedia" in conn.execute(text("select error from sim_jobs")).scalar()
    assert all_events(db)[-1][2] == {"job_id": job_id, "status": "failed"}


def insert_job(engine, status="queued", started_minutes_ago=None, created_minutes_ago=0):
    started = None
    now = datetime.now(timezone.utc)
    if started_minutes_ago is not None:
        started = now - timedelta(minutes=started_minutes_ago)
    with engine.begin() as conn:
        return conn.execute(text("""
            insert into sim_jobs (client_id, type, params, status, started_at, created_at)
            values ('c', 'forward', '{}', :s, :started, :created) returning id
        """), {"s": status, "started": started,
               "created": now - timedelta(minutes=created_minutes_ago)}).scalar()


@needs_db
def test_db_claim_skips_locked_rows(db):
    oldest = insert_job(db, created_minutes_ago=2)
    newer = insert_job(db, created_minutes_ago=1)
    with db.connect() as other:
        other.execute(text("select id from sim_jobs where id = :id for update"), {"id": oldest})
        assert simulation.claim_job()[0] == newer
        assert simulation.claim_job() is None
        other.rollback()
    assert simulation.claim_job()[0] == oldest


@needs_db
def test_db_requeue_only_stale_running_jobs(db):
    stale = insert_job(db, "running", started_minutes_ago=6)
    insert_job(db, "running", started_minutes_ago=1)
    insert_job(db, "done", started_minutes_ago=60)
    assert simulation.requeue_stale_jobs() == 1
    assert simulation.claim_job()[0] == stale
    assert simulation.claim_job() is None


@needs_db
def test_db_stoploss_hit_probability(db):
    seed_market(db)
    response = TestClient(app).post("/stoploss", json={"ticker": "NVDA"})
    for profile in response.json()["profiles"]:
        assert 0 <= profile["hit_prob_1m"] <= 1


@needs_db
def test_db_websocket_replay_and_live_notify(db):
    from worker.news import write_event

    with db.begin() as conn:
        write_event(conn, "news.updated", {"count": 1, "tickers": []})
        write_event(conn, "forecast.updated", {"as_of_day": "2026-12-04"})
        write_event(conn, "sim.progress", {"job_id": JOB, "progress": 50})
        write_event(conn, "sim.progress", {"job_id": str(uuid4()), "progress": 50})
    first_id = all_events(db)[0][0]
    ws.hub.subscribers.clear()
    with TestClient(app).websocket_connect("/ws") as connection:
        connection.send_json(subscribe(["news", "sim:" + JOB], last_event_id=first_id - 1))
        assert connection.receive_json()["type"] == "news.updated"
        assert connection.receive_json()["data"] == {"job_id": JOB, "progress": 50}
        with db.begin() as conn:
            write_event(conn, "sim.done", {"job_id": JOB, "status": "done"})
        message = connection.receive_json()
        assert message["type"] == "sim.done" and message["data"]["job_id"] == JOB
