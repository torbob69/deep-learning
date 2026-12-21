from datetime import date, datetime, timezone
from decimal import Decimal

import pytest

from api import queries, ratelimit
from api.auth import paper_account_id
from api.main import app
from api.routers import actions, live, paper
from core.equity import equity_curve
from core.performance import day_stats, trade_stats
from tests.test_api import client, data  # noqa: F401
from tests.test_live_api import FRESH, OPEN_NOW, quote
from worker.corporate_actions import parse_actions
from worker.earnings import parse_earnings
from worker.live_prices import parse_quotes

D = Decimal
TODAY = datetime(2026, 12, 21, 15, 0, tzinfo=timezone.utc)


@pytest.fixture(autouse=True)
def reset_limiters():
    ratelimit.live_global.reset()
    ratelimit.calendar_global.reset()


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


def test_calendar_merges_dividends_earnings_and_market_days_in_date_order(client, data, monkeypatch):
    monkeypatch.setattr(actions, "utc_now", lambda: TODAY)
    data.upcoming = [
        ("AAPL", "dividend", date(2026, 12, 22), date(2026, 12, 26), D("0.26"), False, None, None, "Apple"),
        ("NFLX", "split", date(2027, 3, 1), None, None, False, D("10"), D("1"), "Netflix")]
    data.earnings = [("NVDA", "NVIDIA", date(2026, 12, 22), "amc", 4, 2026, D("1.25"), D("45000000000")),
                     ("AAPL", "Apple", date(2027, 1, 10), "", 1, 2027, None, None)]
    body = client.get("/calendar/events?days=30").json()
    assert body["from"] == "2026-12-21" and body["to"] == "2027-01-20"
    kinds = [(event["day"], event["type"], event.get("ticker")) for event in body["events"]]
    assert kinds == [
        ("2026-12-22", "earnings", "NVDA"), ("2026-12-22", "dividend", "AAPL"),
        ("2026-12-24", "early_close", None), ("2026-12-25", "closed", None),
        ("2027-01-01", "closed", None), ("2027-01-10", "earnings", "AAPL"), ("2027-01-18", "closed", None)]
    by_day = {event["day"]: event for event in body["events"] if event["type"] in ("closed", "early_close")}
    assert by_day["2026-12-24"]["label"] == "13:00" and by_day["2026-12-25"]["label"] == "Christmas"
    assert by_day["2027-01-01"]["label"] == "New Years Day"
    earnings = body["events"][0]
    assert earnings["hour"] == "amc" and earnings["eps_estimate"] == 1.25 and earnings["name"] == "NVIDIA"
    dividend = body["events"][1]
    assert dividend["amount"] == 0.26 and dividend["pay_date"] == "2026-12-26" and dividend["name"] == "Apple"
    assert len(client.get("/calendar/events?days=90").json()["events"]) == 9
    assert client.get("/calendar/events?days=0").status_code == 422
    assert client.get("/calendar/events?days=91").status_code == 422


def test_parse_earnings_keeps_the_estimates_and_the_session():
    rows = parse_earnings({"earningsCalendar": [
        {"symbol": "JPM", "date": "2027-01-14", "hour": "amc", "quarter": 4, "year": 2026, "epsEstimate": 5.87,
         "revenueEstimate": 51738039668, "epsActual": None},
        {"symbol": "COST", "date": "2027-03-03", "hour": "", "quarter": 2, "year": 2027, "epsEstimate": None}]})
    assert rows[0]["hour"] == "amc" and rows[0]["eps_estimate"] == 5.87 and rows[0]["revenue_estimate"] == 51738039668
    assert rows[1]["hour"] == "" and rows[1]["revenue_estimate"] is None
    assert parse_earnings({}) == []


def test_trade_stats_count_wins_losses_and_the_best_and_worst_sell():
    closed = [(date(2026, 12, 1), "NVDA", 50.0), (date(2026, 12, 2), "AMD", -20.0),
              (date(2026, 12, 3), "NVDA", 30.0), (date(2026, 12, 4), "KO", 0.0)]
    stats = trade_stats(closed)
    assert (stats["closed"], stats["wins"], stats["losses"]) == (4, 2, 1)
    assert stats["win_rate"] == 0.5 and stats["avg_win"] == 40.0 and stats["avg_loss"] == -20.0
    assert stats["profit_factor"] == 4.0
    assert stats["best"][1] == "NVDA" and stats["worst"][1] == "AMD"
    empty = trade_stats([])
    assert empty["win_rate"] is None and empty["best"] is None and empty["profit_factor"] is None
    assert trade_stats([(date(2026, 12, 1), "KO", 5.0)])["profit_factor"] is None


def test_day_stats_find_best_worst_day_and_the_deepest_drawdown():
    points = [(date(2026, 12, 1), 100.0), (date(2026, 12, 2), 110.0), (date(2026, 12, 3), 99.0),
              (date(2026, 12, 4), 104.5), (date(2026, 12, 5), 90.0), (date(2026, 12, 8), 120.0)]
    stats = day_stats(points)
    assert stats["days"] == 6
    assert stats["best"] == (date(2026, 12, 8), pytest.approx(120 / 90 - 1))
    assert stats["worst"][0] == date(2026, 12, 5) and stats["worst"][1] == pytest.approx(90 / 104.5 - 1)
    # from the 110 peak on 2 Dec down to 90 on 5 Dec
    assert stats["drawdown"]["depth"] == pytest.approx(20 / 110)
    assert (stats["drawdown"]["peak_day"], stats["drawdown"]["trough_day"]) == (date(2026, 12, 2), date(2026, 12, 5))
    assert day_stats([])["best"] is None and day_stats([(date(2026, 12, 1), 5.0)])["drawdown"]["depth"] == 0.0


def test_performance_endpoint_combines_trades_and_days(client, data, monkeypatch):
    app.dependency_overrides[paper_account_id] = lambda: "client-abcdef12"
    ratelimit.paper_read_client.reset()
    ratelimit.paper_global.reset()
    monkeypatch.setattr(paper, "equity_points", lambda conn, client_id: (D("1000"), [(date(2026, 12, 1), 1000.0), (date(2026, 12, 2), 1100.0)]))
    monkeypatch.setattr(queries, "paper_closed_rows", lambda conn, client_id, limit: [
        (datetime(2026, 12, 1, 15, 0, tzinfo=timezone.utc), "NVDA", D("50")),
        (datetime(2026, 12, 2, 15, 0, tzinfo=timezone.utc), "NVDA", D("-10")),
        (datetime(2026, 12, 2, 16, 0, tzinfo=timezone.utc), "AMD", D("5"))])
    monkeypatch.setattr(queries, "paper_trade_count", lambda conn, client_id: 7)
    body = client.get("/paper/performance").json()
    assert body["trade_count"] == 7 and body["trades"]["closed"] == 3 and body["trades"]["win_rate"] == pytest.approx(2 / 3)
    assert body["trades"]["best"] == {"day": "2026-12-01", "ticker": "NVDA", "pnl": 50.0}
    assert body["days"]["best"]["change"] == pytest.approx(0.1) and body["days"]["drawdown"]["depth"] == 0.0
    assert [entry["ticker"] for entry in body["by_ticker"]] == ["NVDA", "AMD"]
    assert body["by_ticker"][0] == {"ticker": "NVDA", "realized": 40.0, "closed": 2, "wins": 1}
    monkeypatch.setattr(paper, "equity_points", lambda conn, client_id: None)
    monkeypatch.setattr(queries, "paper_closed_rows", lambda conn, client_id, limit: [])
    empty = client.get("/paper/performance").json()
    assert empty["trades"]["closed"] == 0 and empty["days"]["days"] == 0 and empty["by_ticker"] == []
