import os
from datetime import datetime, timezone
from decimal import Decimal

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text

from api import ratelimit
from api.auth import paper_account_id
from api.deps import get_conn, required_client_id
from api.main import app
from api.routers import paper
from api.ws import ACCOUNT_TOKEN, load_replay, parse_subscribe, topic_of
from worker import trading
from worker.queued import fill_queued_market_orders
from worker.trading import first_fill, match_orders, trigger_price

TEST_DATABASE_URL = os.environ.get("TEST_DATABASE_URL")
needs_db = pytest.mark.skipif(not TEST_DATABASE_URL, reason="TEST_DATABASE_URL tidak diisi")

OPEN_NOW = datetime(2026, 12, 9, 15, 0, tzinfo=timezone.utc)
D = Decimal


def utc(hour, minute):
    return datetime(2026, 12, 9, hour, minute, tzinfo=timezone.utc)


def order(side, kind, limit=None, stop=None):
    return {"side": side, "type": kind, "limit_price": limit and D(limit), "stop_price": stop and D(stop)}


def bar(ts, open_, high, low):
    return (ts, D(open_), D(high), D(low))


def test_limit_and_stop_trigger_prices():
    # buy limit: touched from above fills at the limit; a bar opening below it fills at the open
    assert trigger_price(order("buy", "limit", limit="100"), bar(utc(15, 0), "102", "103", "99")) == D("100")
    assert trigger_price(order("buy", "limit", limit="100"), bar(utc(15, 0), "98", "103", "97")) == D("98")
    assert trigger_price(order("buy", "limit", limit="100"), bar(utc(15, 0), "102", "103", "100.01")) is None
    # sell limit
    assert trigger_price(order("sell", "limit", limit="110"), bar(utc(15, 0), "108", "111", "107")) == D("110")
    assert trigger_price(order("sell", "limit", limit="110"), bar(utc(15, 0), "112", "113", "111")) == D("112")
    assert trigger_price(order("sell", "limit", limit="110"), bar(utc(15, 0), "108", "109.99", "107")) is None
    # sell stop (stop-loss): gap down fills at the open, not at the stop
    assert trigger_price(order("sell", "stop", stop="95"), bar(utc(15, 0), "99", "100", "94")) == D("95")
    assert trigger_price(order("sell", "stop", stop="95"), bar(utc(15, 0), "93", "96", "92")) == D("93")
    assert trigger_price(order("sell", "stop", stop="95"), bar(utc(15, 0), "99", "100", "95.01")) is None
    # buy stop
    assert trigger_price(order("buy", "stop", stop="105"), bar(utc(15, 0), "100", "105", "99")) == D("105")
    assert trigger_price(order("buy", "stop", stop="105"), bar(utc(15, 0), "107", "108", "106")) == D("107")
    assert trigger_price(order("buy", "market"), bar(utc(15, 0), "1", "1", "1")) is None


def test_first_fill_takes_the_earliest_bar():
    bars = [bar(utc(15, 0), "100", "101", "99"), bar(utc(15, 5), "99", "100", "94"), bar(utc(15, 10), "94", "95", "90")]
    assert first_fill(order("sell", "stop", stop="95"), bars) == (utc(15, 5), D("95"))
    assert first_fill(order("sell", "stop", stop="80"), bars) is None


@pytest.fixture
def clean_limiters():
    for limiter in (ratelimit.paper_read_client, ratelimit.paper_write_client, ratelimit.paper_global):
        limiter.reset()


@pytest.fixture
def db(monkeypatch, clean_limiters):
    engine = create_engine(TEST_DATABASE_URL)
    tables = ("paper_trades, paper_orders, paper_positions, paper_accounts, prices_intraday, prices_daily, "
              "pipeline_runs, events, stocks")
    with engine.begin() as conn:
        conn.execute(text(f"truncate {tables} cascade"))
        for ticker in ("NVDA", "AAPL"):
            conn.execute(text("insert into stocks (ticker, name, sector, aliases) values (:t, :t, 'Tech', '{}')"),
                         {"t": ticker})
        conn.execute(text("insert into prices_intraday values ('NVDA', :ts, 100, 101, 99, 100, 10)"), {"ts": utc(14, 55)})
        conn.execute(text("insert into pipeline_runs (job, status, started_at, finished_at) "
                          "values ('fetch_prices', 'ok', :ts, :ts)"), {"ts": utc(14, 59)})
    monkeypatch.setattr(paper, "utc_now", lambda: OPEN_NOW)

    def connection():
        with engine.connect() as conn:
            yield conn

    app.dependency_overrides[get_conn] = connection
    app.dependency_overrides[paper_account_id] = required_client_id
    yield engine
    app.dependency_overrides.clear()
    with engine.begin() as conn:
        conn.execute(text(f"truncate {tables} cascade"))
    engine.dispose()


ALICE = {"X-Client-Id": "alice-client-0001"}
BOB = {"X-Client-Id": "bob-client-000002"}


def place(client, headers, **body):
    return client.post("/paper/orders", json=body, headers=headers)


def add_bar(engine, ts, open_, high, low, close, ticker="NVDA"):
    with engine.begin() as conn:
        conn.execute(text("insert into prices_intraday values (:t, :ts, :o, :h, :l, :c, 10) "
                          "on conflict (ticker, ts) do update set open = excluded.open, high = excluded.high, "
                          "low = excluded.low, close = excluded.close"),
                     {"t": ticker, "ts": ts, "o": open_, "h": high, "l": low, "c": close})


@needs_db
def test_market_orders_fill_at_last_bar_and_keep_books(db):
    client = TestClient(app)
    account = client.get("/paper/account", headers=ALICE).json()
    assert account["cash"] == 100000 and account["equity"] == 100000 and account["pnl"] == 0
    assert account["notify"] is None
    bought = place(client, ALICE, ticker="nvda", side="buy", type="market", qty=10).json()
    assert bought["status"] == "filled" and bought["fill_price"] == 100.0
    assert bought["fill_bar_ts"].startswith("2026-12-09T14:55")
    account = client.get("/paper/account", headers=ALICE).json()
    assert account["cash"] == 99000 and account["positions"][0]["qty"] == 10
    assert ACCOUNT_TOKEN.fullmatch(account["notify"])
    assert account["positions"][0]["avg_cost"] == 100.0
    # price moves up 5%: the position is marked to the last bar, no trade needed
    add_bar(db, utc(14, 55), 100, 106, 99, 105)
    account = client.get("/paper/account", headers=ALICE).json()
    assert account["equity"] == pytest.approx(99000 + 1050) and account["pnl"] == pytest.approx(50)
    sold = place(client, ALICE, ticker="NVDA", side="sell", type="market", qty=4).json()
    assert sold["fill_price"] == 105.0
    trades = client.get("/paper/trades", headers=ALICE).json()["trades"]
    assert [t["side"] for t in trades] == ["sell", "buy"] and trades[0]["realized_pnl"] == pytest.approx(20)
    account = client.get("/paper/account", headers=ALICE).json()
    assert account["cash"] == pytest.approx(99000 + 420) and account["realized_pnl"] == pytest.approx(20)


@needs_db
def test_order_checks(db):
    client = TestClient(app)
    assert place(client, ALICE, ticker="NVDA", side="sell", type="market", qty=1).status_code == 422
    # 1,001 shares at $100 is more than the $100,000 of cash
    rejected = place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=1001).json()
    assert rejected["status"] == "rejected" and rejected["reason"] == "not enough cash"
    assert place(client, ALICE, ticker="ZZZ", side="buy", type="market", qty=1).status_code == 404
    assert place(client, ALICE, ticker="NVDA", side="buy", type="limit", qty=1).status_code == 422
    assert place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=1, limit_price=5).status_code == 422
    assert place(client, ALICE, ticker="NVDA", side="buy", type="stop", qty=1, limit_price=5).status_code == 422
    assert place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=0).status_code == 422
    assert place(client, ALICE, ticker="NVDA", side="buy", type="limit", qty=1, limit_price=-1).status_code == 422
    assert place(client, ALICE, ticker="NVDA", side="buy", type="limit", qty=2000, limit_price=100).status_code == 422
    assert client.get("/paper/account").status_code == 422
    assert client.get("/paper/account", headers={"X-Client-Id": "x"}).status_code == 422
    # no live price for AAPL
    assert place(client, ALICE, ticker="AAPL", side="buy", type="market", qty=1).status_code == 409


@needs_db
def test_stale_price_blocks_market_orders(db, monkeypatch):
    client = TestClient(app)
    # last successful poll 14:59: 2m59s old still fills, 3m01s old is rejected
    for now, status in ((utc(15, 1) .replace(second=59), 201), (utc(15, 2).replace(second=1), 409)):
        monkeypatch.setattr(paper, "utc_now", lambda now=now: now)
        response = place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=1)
        assert response.status_code == status
        if status == 409:
            assert response.json()["detail"] == "harga live belum tersedia"
    # a recent poll is not enough when the stock's last bar is from an earlier session
    monkeypatch.setattr(paper, "utc_now", lambda: OPEN_NOW)
    with db.begin() as conn:
        conn.execute(text("insert into prices_intraday values ('AAPL', :ts, 50, 51, 49, 50, 10)"),
                     {"ts": datetime(2026, 12, 8, 20, 55, tzinfo=timezone.utc)})
    response = place(client, ALICE, ticker="AAPL", side="buy", type="market", qty=1)
    assert response.status_code == 409 and response.json()["detail"] == "harga live belum tersedia"


@needs_db
def test_stop_loss_waits_then_fills_on_a_later_bar_even_if_the_worker_was_down(db):
    client = TestClient(app)
    place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=10)
    stop = place(client, ALICE, ticker="NVDA", side="sell", type="stop", qty=10, stop_price=95).json()
    assert stop["status"] == "open"
    # a bar from before the order was placed must not trigger it
    with db.begin() as conn:
        conn.execute(text("update paper_orders set created_at = :ts"), {"ts": utc(14, 58)})
    add_bar(db, utc(14, 55), 100, 101, 90, 100)
    assert match_orders(db) == 0
    # two bars arrive together (worker was down): the earliest one that touches the stop decides
    add_bar(db, utc(15, 0), 99, 100, 96, 97)
    add_bar(db, utc(15, 5), 97, 98, 94, 95)
    add_bar(db, utc(15, 10), 95, 96, 80, 85)
    assert match_orders(db) == 1
    assert match_orders(db) == 0
    orders = client.get("/paper/orders", headers=ALICE).json()["orders"]
    filled = [o for o in orders if o["type"] == "stop"][0]
    assert filled["status"] == "filled" and filled["fill_price"] == 95.0
    assert filled["fill_bar_ts"].startswith("2026-12-09T15:05")
    account = client.get("/paper/account", headers=ALICE).json()
    assert account["positions"] == [] and account["cash"] == pytest.approx(99000 + 950)
    assert account["realized_pnl"] == pytest.approx(-50)


@needs_db
def test_limit_buy_filled_then_sell_rejected_without_shares_and_cancel(db):
    client = TestClient(app)
    limit = place(client, ALICE, ticker="NVDA", side="buy", type="limit", qty=5, limit_price=98).json()
    other = place(client, ALICE, ticker="NVDA", side="buy", type="limit", qty=5, limit_price=50).json()
    with db.begin() as conn:
        conn.execute(text("update paper_orders set created_at = :ts"), {"ts": utc(14, 58)})
    assert client.post(f"/paper/orders/{other['id']}/cancel", headers=BOB).status_code == 404
    assert client.post(f"/paper/orders/{other['id']}/cancel", headers=ALICE).json()["status"] == "cancelled"
    assert client.post(f"/paper/orders/{other['id']}/cancel", headers=ALICE).status_code == 404
    # bar opens below the limit: fills at the open, cheaper than the limit
    add_bar(db, utc(15, 0), 97, 99, 96, 98)
    assert match_orders(db) == 1
    account = client.get("/paper/account", headers=ALICE).json()
    assert account["positions"][0]["avg_cost"] == 97.0 and account["cash"] == pytest.approx(100000 - 485)
    # compared by id: both orders share a created_at here, so the list order is not defined
    by_id = {o["id"]: o for o in client.get("/paper/orders", headers=ALICE).json()["orders"]}
    assert by_id[other["id"]]["status"] == "cancelled"
    assert by_id[limit["id"]]["status"] == "filled" and by_id[limit["id"]]["fill_price"] == 97.0
    # the position is sold meanwhile: the waiting stop is rejected at fill time instead of going short
    stop = place(client, ALICE, ticker="NVDA", side="sell", type="stop", qty=5, stop_price=90).json()
    place(client, ALICE, ticker="NVDA", side="sell", type="market", qty=5)
    with db.begin() as conn:
        conn.execute(text("update paper_orders set created_at = :ts where status = 'open'"), {"ts": utc(14, 58)})
    add_bar(db, utc(15, 5), 91, 92, 85, 86)
    assert match_orders(db) == 0
    by_id = {o["id"]: o for o in client.get("/paper/orders", headers=ALICE).json()["orders"]}
    assert by_id[stop["id"]]["status"] == "rejected" and by_id[stop["id"]]["reason"] == "not enough shares"
    assert client.get("/paper/account", headers=ALICE).json()["positions"] == []


@needs_db
def test_accounts_are_separate_and_events_carry_only_a_token(db):
    client = TestClient(app)
    place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=10)
    bob = client.get("/paper/account", headers=BOB).json()
    assert bob["cash"] == 100000 and bob["positions"] == []
    assert client.get("/paper/orders", headers=BOB).json()["orders"] == []
    alice = client.get("/paper/account", headers=ALICE).json()
    assert alice["notify"] != bob["notify"]
    with db.connect() as conn:
        events = conn.execute(text("select type, payload from events where type = 'account.updated'")).all()
    assert events and all(set(payload) == {"account"} for _, payload in events)
    assert topic_of({"type": "account.updated", "data": {"account": alice["notify"]}}) == "account:" + alice["notify"]


def test_account_topic_is_validated_and_never_replayed():
    token = "ab" * 16
    assert parse_subscribe('{"action": "subscribe", "topics": ["account:%s"], "last_event_id": 3}' % token) == (
        {"account:" + token}, 3)
    for bad in ("account:", "account:xyz", "account:" + "AB" * 16, "account:" + "ab" * 17):
        assert parse_subscribe('{"action": "subscribe", "topics": ["%s"]}' % bad) is None
    assert load_replay({"account:" + token}, 3) == []


@needs_db
def test_one_failing_order_does_not_stop_the_others(db, monkeypatch):
    client = TestClient(app)
    place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=10)
    place(client, BOB, ticker="NVDA", side="buy", type="market", qty=10)
    first = place(client, ALICE, ticker="NVDA", side="sell", type="stop", qty=10, stop_price=95).json()
    place(client, BOB, ticker="NVDA", side="sell", type="stop", qty=10, stop_price=95)
    with db.begin() as conn:
        conn.execute(text("update paper_orders set created_at = :ts where status = 'open'"), {"ts": utc(14, 58)})
    add_bar(db, utc(15, 0), 99, 100, 90, 92)
    real = trading.apply_fill

    def flaky(conn, order, price, bar_ts):
        result = real(conn, order, price, bar_ts)
        if str(order["id"]) == first["id"]:
            # fails after the fill was written: that order's whole transaction must roll back
            raise RuntimeError("boom")
        return result

    monkeypatch.setattr(trading, "apply_fill", flaky)
    assert match_orders(db) == 1
    statuses = {o["id"]: o["status"] for o in client.get("/paper/orders", headers=ALICE).json()["orders"]}
    assert statuses[first["id"]] == "open"
    alice = client.get("/paper/account", headers=ALICE).json()
    assert alice["cash"] == 99000 and alice["positions"][0]["qty"] == 10
    assert client.get("/paper/trades", headers=ALICE).json()["trades"][0]["side"] == "buy"
    assert client.get("/paper/account", headers=BOB).json()["positions"] == []


@needs_db
def test_prices_with_more_than_four_decimals_are_rejected_not_rounded(db):
    client = TestClient(app)
    too_fine = place(client, ALICE, ticker="NVDA", side="buy", type="limit", qty=1, limit_price=100.00005)
    assert too_fine.status_code == 422 and "decimal" in too_fine.json()["detail"].lower()
    assert place(client, ALICE, ticker="NVDA", side="buy", type="stop", qty=1, stop_price=100.12345).status_code == 422
    exact = place(client, ALICE, ticker="NVDA", side="buy", type="limit", qty=1, limit_price=100.0001)
    assert exact.status_code == 201 and exact.json()["limit_price"] == 100.0001
    with db.connect() as conn:
        assert conn.execute(text("select limit_price from paper_orders")).scalar() == D("100.0001")


CLOSED_NOW = datetime(2026, 12, 9, 23, 0, tzinfo=timezone.utc)
NEXT_DAY = datetime(2026, 12, 10, 14, 30, tzinfo=timezone.utc)


def close_market(monkeypatch):
    monkeypatch.setattr(paper, "utc_now", lambda: CLOSED_NOW)


def backdate_orders(engine):
    with engine.begin() as conn:
        conn.execute(text("update paper_orders set created_at = :ts"), {"ts": CLOSED_NOW})


@needs_db
def test_orders_are_queued_when_the_market_is_closed(db, monkeypatch):
    client = TestClient(app)
    close_market(monkeypatch)
    queued = place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=5)
    assert queued.status_code == 201
    assert queued.json()["status"] == "open" and queued.json()["queued"] is True
    account = client.get("/paper/account", headers=ALICE).json()
    assert account["market_open"] is False and account["next_open"].startswith("2026-12-10T14:30")
    assert account["cash"] == 100000 and account["open_orders"] == 1
    assert place(client, ALICE, ticker="ZZZ", side="buy", type="market", qty=1).status_code == 404
    assert place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=1001).status_code == 422
    assert place(client, ALICE, ticker="NVDA", side="buy", type="limit", qty=1, limit_price=99).status_code == 201


@needs_db
def test_queued_sells_cannot_oversell(db, monkeypatch):
    client = TestClient(app)
    place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=10)
    close_market(monkeypatch)
    assert place(client, ALICE, ticker="NVDA", side="sell", type="market", qty=6).status_code == 201
    assert place(client, ALICE, ticker="NVDA", side="sell", type="stop", qty=4, stop_price=90).status_code == 201
    assert place(client, ALICE, ticker="NVDA", side="sell", type="limit", qty=1, limit_price=200).status_code == 422
    assert place(client, BOB, ticker="NVDA", side="sell", type="market", qty=1).status_code == 422


@needs_db
def test_queued_market_order_fills_at_next_session_first_bar_not_stale(db, monkeypatch):
    client = TestClient(app)
    close_market(monkeypatch)
    placed = place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=10).json()
    backdate_orders(db)
    add_bar(db, datetime(2026, 12, 9, 20, 55, tzinfo=timezone.utc), 120, 121, 119, 120)
    assert fill_queued_market_orders(db) == 0
    add_bar(db, NEXT_DAY.replace(minute=35), 108, 109, 107, 108)
    assert fill_queued_market_orders(db) == 1
    assert fill_queued_market_orders(db) == 0
    order = client.get("/paper/orders", headers=ALICE).json()["orders"][0]
    assert order["id"] == placed["id"] and order["status"] == "filled" and order["queued"] is False
    assert order["fill_price"] == 108.0 and order["fill_bar_ts"].startswith("2026-12-10T14:35")
    assert client.get("/paper/account", headers=ALICE).json()["cash"] == pytest.approx(100000 - 1080)


@needs_db
def test_queued_market_buy_is_rejected_at_fill_without_cash(db, monkeypatch):
    client = TestClient(app)
    close_market(monkeypatch)
    place(client, ALICE, ticker="NVDA", side="buy", type="market", qty=900)
    backdate_orders(db)
    add_bar(db, NEXT_DAY, 150, 151, 149, 150)
    assert fill_queued_market_orders(db) == 0
    order = client.get("/paper/orders", headers=ALICE).json()["orders"][0]
    assert order["status"] == "rejected" and order["reason"] == "not enough cash"


def test_price_poll_runs_in_new_york_time_not_container_time():
    from worker.main import price_trigger

    afternoon = datetime(2026, 12, 9, 17, 0, 10, tzinfo=timezone.utc)
    assert price_trigger.get_next_fire_time(None, afternoon) == datetime(2026, 12, 9, 17, 0, 15, tzinfo=timezone.utc)


def test_daily_job_runs_at_0900_new_york_across_dst():
    from worker.main import daily_trigger

    winter = datetime(2026, 12, 9, 12, 0, tzinfo=timezone.utc)
    assert str(daily_trigger.timezone) == "America/New_York"
    assert daily_trigger.get_next_fire_time(None, winter) == datetime(2026, 12, 9, 14, 0, tzinfo=timezone.utc)
    summer = datetime(2026, 7, 8, 12, 0, tzinfo=timezone.utc)
    assert daily_trigger.get_next_fire_time(None, summer) == datetime(2026, 7, 8, 13, 0, tzinfo=timezone.utc)
    friday_after = datetime(2026, 12, 11, 15, 0, tzinfo=timezone.utc)
    assert daily_trigger.get_next_fire_time(None, friday_after) == datetime(2026, 12, 14, 14, 0, tzinfo=timezone.utc)
