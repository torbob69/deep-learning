from datetime import date, datetime, timezone
from decimal import Decimal

import pytest

from api import ratelimit
from api.routers import actions, live
from core.equity import equity_curve
from tests.test_api import client, data  # noqa: F401
from tests.test_live_api import FRESH, OPEN_NOW, quote
from worker.corporate_actions import parse_actions
from worker.extended import parse_daily
from worker.live_prices import parse_quotes

D = Decimal
TODAY = datetime(2026, 12, 21, 15, 0, tzinfo=timezone.utc)


@pytest.fixture(autouse=True)
def reset_limiters():
    ratelimit.live_global.reset()
    ratelimit.calendar_global.reset()
    ratelimit.browse_global.reset()


def test_equity_curve_values_shares_at_the_close_and_cash_at_the_ledger():
    days = [date(2026, 12, 1), date(2026, 12, 2), date(2026, 12, 3), date(2026, 12, 4)]
    trades = [(date(2026, 12, 2), "NVDA", "buy", 10, D("100")), (date(2026, 12, 4), "NVDA", "sell", 10, D("120"))]
    closes = {"NVDA": [(date(2026, 12, 1), D("99")), (date(2026, 12, 2), D("105")), (date(2026, 12, 3), D("110"))]}
    values = [float(value) for _, value in equity_curve(D("1000"), days, trades, closes)]
    # flat, +50 on the buy day (close 105), +100 next day, then the sale books +200 against the cost of 1000
    assert values == [1000, 1050, 1100, 1200]


def test_equity_curve_uses_the_trade_price_until_a_close_exists():
    days = [date(2026, 12, 2), date(2026, 12, 3)]
    trades = [(date(2026, 12, 2), "AMD", "buy", 5, D("20"))]
    points = equity_curve(D("500"), days, trades, {})
    assert [float(value) for _, value in points] == [500, 500]


def test_equity_curve_counts_trades_made_before_the_first_day():
    days = [date(2026, 12, 3)]
    trades = [(date(2026, 11, 1), "KO", "buy", 2, D("50"))]
    closes = {"KO": [(date(2026, 11, 30), D("60"))]}
    assert float(equity_curve(D("1000"), days, trades, closes)[0][1]) == 1020


def test_parse_quotes_turns_an_empty_side_into_null():
    rows = parse_quotes({"quotes": {"AAPL": {"bp": 321.54, "bs": 40, "ap": 0, "as": 0, "t": "2026-12-18T21:00:01.586835081Z"}}})
    assert rows[0]["bid"] == 321.54 and rows[0]["bid_size"] == 40
    assert rows[0]["ask"] is None and rows[0]["ask_size"] is None
    assert rows[0]["ts"].tzinfo is not None


def test_parse_actions_reads_dividends_and_both_split_kinds():
    rows = parse_actions({
        "cash_dividends": [{"symbol": "AAPL", "ex_date": "2026-11-10", "payable_date": "2026-11-13", "rate": 0.26, "special": False}],
        "forward_splits": [{"symbol": "NFLX", "ex_date": "2025-11-17", "new_rate": 10, "old_rate": 1}],
        "reverse_splits": [{"symbol": "XYZ", "ex_date": "2026-01-05", "new_rate": 1, "old_rate": 10}]})
    assert [(r["ticker"], r["kind"]) for r in rows] == [("AAPL", "dividend"), ("NFLX", "split"), ("XYZ", "split")]
    assert rows[0]["amount"] == 0.26 and rows[1]["new_rate"] == 10 and rows[2]["old_rate"] == 10


def test_live_prices_carry_session_volume(client, data, monkeypatch):
    monkeypatch.setattr(live, "utc_now", lambda: OPEN_NOW)
    data.quotes = [quote(FRESH)]
    data.volumes = {"NVDA": 1234567}
    assert client.get("/stocks/live-prices").json()["items"][0]["volume"] == 1234567
    data.volumes = {}
    assert client.get("/stocks/live-prices").json()["items"][0]["volume"] is None


def test_quote_returns_bid_ask_and_spread(client, data, monkeypatch):
    monkeypatch.setattr(live, "utc_now", lambda: OPEN_NOW)
    data.quote = (D("190.00"), 100, D("190.10"), 200, FRESH)
    body = client.get("/stocks/nvda/quote").json()["quote"]
    assert body["bid"] == 190.0 and body["ask"] == 190.1 and body["bid_size"] == 100
    assert body["spread"] == pytest.approx(0.1) and body["spread_pct"] == pytest.approx(0.1 / 190.05)
    assert body["stale"] is False


def test_quote_with_one_side_missing_has_no_spread_and_old_quotes_are_stale(client, data, monkeypatch):
    monkeypatch.setattr(live, "utc_now", lambda: OPEN_NOW)
    data.quote = (D("190.00"), 100, None, None, datetime(2026, 12, 9, 13, 0, tzinfo=timezone.utc))
    body = client.get("/stocks/NVDA/quote").json()["quote"]
    assert body["ask"] is None and body["spread"] is None and body["stale"] is True
    data.quote = None
    assert client.get("/stocks/NVDA/quote").json()["quote"] is None
    assert client.get("/stocks/ZZZ/quote").status_code == 404


def test_dividends_split_into_upcoming_and_recent_with_a_trailing_yield(client, data, monkeypatch):
    monkeypatch.setattr(actions, "utc_now", lambda: TODAY)
    data.close = 200.0
    data.actions = [
        ("split", date(2026, 2, 2), None, None, False, D("4"), D("1")),
        ("dividend", date(2026, 3, 10), date(2026, 3, 13), D("0.25"), False, None, None),
        ("dividend", date(2026, 6, 10), date(2026, 6, 13), D("0.25"), False, None, None),
        ("dividend", date(2026, 9, 10), date(2026, 9, 13), D("0.25"), False, None, None),
        ("dividend", date(2026, 12, 29), date(2027, 1, 3), D("0.26"), False, None, None)]
    body = client.get("/stocks/nvda/dividends").json()
    assert [row["ex_date"] for row in body["upcoming"]] == ["2026-12-29"]
    assert body["upcoming"][0]["amount"] == 0.26
    assert body["recent"][0]["ex_date"] == "2026-09-10" and body["recent"][-1]["kind"] == "split"
    assert body["trailing_12m"] == pytest.approx(0.75) and body["yield_12m"] == pytest.approx(0.75 / 200.0)
    assert client.get("/stocks/ZZZ/dividends").status_code == 404


def test_dividend_calendar_lists_the_window_and_validates_days(client, data, monkeypatch):
    monkeypatch.setattr(actions, "utc_now", lambda: TODAY)
    data.upcoming = [
        ("AAPL", "dividend", date(2026, 12, 22), date(2026, 12, 26), D("0.26"), False, None, None),
        ("NFLX", "split", date(2027, 3, 1), None, None, False, D("10"), D("1"))]
    body = client.get("/calendar/dividends?days=30").json()
    assert [item["ticker"] for item in body["items"]] == ["AAPL"]
    assert body["from"] == "2026-12-21" and body["to"] == "2027-01-20"
    assert len(client.get("/calendar/dividends?days=90").json()["items"]) == 2
    assert client.get("/calendar/dividends?days=0").status_code == 422
    assert client.get("/calendar/dividends?days=91").status_code == 422


def test_parse_daily_uses_the_new_york_date_and_skips_a_bar_still_being_built():
    payload = {"bars": {"SPY": [
        {"t": "2026-12-17T05:00:00Z", "o": 1, "h": 2, "l": 0.5, "c": 1.5, "v": 100},
        {"t": "2026-12-18T05:00:00Z", "o": 1.5, "h": 2, "l": 1, "c": 1.8, "v": 120.0},
        {"t": "2026-12-21T05:00:00Z", "o": 1.8, "h": 2, "l": 1, "c": 1.9, "v": 5}]}}
    rows = parse_daily(payload, date(2026, 12, 21))
    assert [row["day"] for row in rows] == [date(2026, 12, 17), date(2026, 12, 18)]
    assert rows[1]["volume"] == 120 and rows[1]["close"] == 1.8


def browse_row(ticker, kind="stock", extended=True, close=D("100"), prev=D("99")):
    return (ticker, ticker + " Inc", "ETF" if kind == "etf" else "Health Care", kind, extended,
            date(2026, 12, 18), close, prev, 3)


def test_browse_lists_core_and_extended_with_the_daily_change(client, data):
    data.browse = [browse_row("NVDA", extended=False), browse_row("SPY", "etf"), browse_row("ABT", close=None, prev=None)]
    body = client.get("/stocks/browse?page_size=2").json()
    assert body["total"] == 3 and body["page_size"] == 2
    assert [item["ticker"] for item in body["items"]] == ["NVDA", "SPY"]
    assert body["items"][0]["tier"] == "core" and body["items"][1]["tier"] == "extended"
    assert body["items"][1]["change"] == pytest.approx(100 / 99 - 1) and body["items"][1]["kind"] == "etf"
    assert [item["ticker"] for item in client.get("/stocks/browse?kind=etf").json()["items"]] == ["SPY"]
    no_price = client.get("/stocks/browse?tickers=abt").json()["items"][0]
    assert no_price["close"] is None and no_price["change"] is None


def test_browse_validates_its_inputs(client, data):
    assert client.get("/stocks/browse?q=" + "a" * 41).status_code == 422
    assert client.get("/stocks/browse?q=%27%3Bdrop").status_code == 422
    assert client.get("/stocks/browse?kind=crypto").status_code == 422
    assert client.get("/stocks/browse?page_size=51").status_code == 422
    assert client.get("/stocks/browse?page=0").status_code == 422
    assert client.get("/stocks/browse?tickers=" + ",".join(["A"] * 51)).status_code == 422
    assert client.get("/stocks/browse?tickers=AAPL,1BAD").status_code == 422
    assert client.get("/stocks/browse?q=Berkshire%20Hathaway&tickers=BRK.B").status_code == 200


def test_browse_is_not_taken_by_the_ticker_route(client, data):
    # "browse" matches the ticker pattern, so it must be served by its own route
    assert "items" in client.get("/stocks/browse").json()
    assert client.get("/stocks/NVDA").json()["tier"] == "core"
