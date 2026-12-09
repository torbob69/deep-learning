from datetime import date, datetime, timezone

import pytest

from api import ratelimit
from api.routers import live
from api.ws import REPLAY_TYPES, TOPIC_TYPES, load_replay, parse_subscribe, topic_of
from tests.test_api import client, data, fill_forecast  # noqa: F401

OPEN_NOW = datetime(2026, 12, 9, 15, 0, tzinfo=timezone.utc)
CLOSED_NOW = datetime(2026, 12, 9, 23, 0, tzinfo=timezone.utc)
FRESH = datetime(2026, 12, 9, 14, 55, tzinfo=timezone.utc)
OLD = datetime(2026, 12, 9, 14, 20, tzinfo=timezone.utc)


def quote(ts, close=190.0):
    return ("NVDA", ts, close, date(2026, 12, 9), date(2026, 12, 8), 185.0)


@pytest.fixture(autouse=True)
def reset_limiters():
    ratelimit.live_global.reset()
    ratelimit.intraday_global.reset()
    ratelimit.stoploss_global.reset()


def set_now(monkeypatch, now):
    monkeypatch.setattr(live, "utc_now", lambda: now)


def test_live_prices_one_row_per_stock_with_change_vs_previous_close(client, data, monkeypatch):
    set_now(monkeypatch, OPEN_NOW)
    data.quotes = [quote(FRESH)]
    body = client.get("/stocks/live-prices").json()
    assert body["market_open"] is True and body["source"] == "IEX"
    item = body["items"][0]
    assert item["price"] == 190.0 and item["prev_close"] == 185.0 and item["prev_close_day"] == "2026-12-08"
    assert item["change"] == pytest.approx(190 / 185 - 1) and item["stale"] is False


def test_live_prices_after_close_shows_last_session_not_stale(client, data, monkeypatch):
    set_now(monkeypatch, CLOSED_NOW)
    data.quotes = [quote(datetime(2026, 12, 9, 20, 55, tzinfo=timezone.utc))]
    body = client.get("/stocks/live-prices").json()
    assert body["market_open"] is False and body["items"][0]["stale"] is False
    set_now(monkeypatch, datetime(2026, 12, 10, 23, 0, tzinfo=timezone.utc))
    assert client.get("/stocks/live-prices").json()["items"][0]["stale"] is True


def test_stock_detail_keeps_price_and_adds_live(client, data, monkeypatch):
    set_now(monkeypatch, OPEN_NOW)
    data.quotes = [quote(FRESH)]
    body = client.get("/stocks/NVDA").json()
    assert body["price"]["close"] == 185.0 and body["price"]["day"] == "2026-12-04"
    assert body["live"]["price"] == 190.0 and body["live"]["market_open"] is True
    data.quotes = []
    assert client.get("/stocks/NVDA").json()["live"] is None


def test_intraday_returns_bars_status_and_validates_from(client, data, monkeypatch):
    set_now(monkeypatch, OPEN_NOW)
    data.bars = [(FRESH, 1, 2, 0.5, 1.5, 100)]
    body = client.get("/stocks/nvda/intraday").json()
    assert body["market_open"] is True and body["session_day"] == "2026-12-09"
    assert body["bars"][0]["close"] == 1.5
    assert client.get("/stocks/NVDA/intraday?from=2026-12-09T14:56:00Z").json()["bars"] == []
    assert client.get("/stocks/NVDA/intraday?from=2026-01-01T00:00:00Z").status_code == 400
    assert client.get("/stocks/ZZZ/intraday").status_code == 404
    assert client.get("/stocks/NVDA/intraday?from=bukan-tanggal").status_code == 422


def test_stoploss_uses_live_price_but_entry_price_wins(client, data, monkeypatch):
    set_now(monkeypatch, OPEN_NOW)
    fill_forecast(data)
    data.quotes = [quote(FRESH)]
    body = client.post("/stoploss", json={"ticker": "NVDA"}).json()
    assert body["entry_price"] == 190.0 and body["price_source"] == "live"
    assert body["p0_day"] == "2026-12-09" and body["fallback_reason"] is None
    own = client.post("/stoploss", json={"ticker": "NVDA", "entry_price": 185.0}).json()
    assert own["entry_price"] == 185.0 and own["price_source"] == "live"


def test_stoploss_falls_back_to_close_when_live_is_stale_or_missing(client, data, monkeypatch):
    set_now(monkeypatch, OPEN_NOW)
    fill_forecast(data)
    data.quotes = [quote(OLD)]
    stale = client.post("/stoploss", json={"ticker": "NVDA"}).json()
    assert stale["entry_price"] == 185.0 and stale["price_source"] == "close"
    assert stale["fallback_reason"] == "stale" and stale["p0_day"] == "2026-12-04"
    data.quotes = []
    assert client.post("/stoploss", json={"ticker": "NVDA"}).json()["fallback_reason"] == "none"


def test_new_endpoints_have_rate_limits(client, data, monkeypatch):
    set_now(monkeypatch, OPEN_NOW)
    for _ in range(300):
        assert client.get("/stocks/live-prices").status_code == 200
    assert client.get("/stocks/live-prices").status_code == 429


def test_price_topic_is_live_only_never_replayed():
    assert parse_subscribe('{"action": "subscribe", "topics": ["price"], "last_event_id": 5}') == ({"price"}, 5)
    assert "price" not in REPLAY_TYPES and TOPIC_TYPES["price"] == "price.updated"
    assert topic_of({"type": "price.updated", "data": {}}) == "price"
    assert load_replay({"price"}, 5) == []
