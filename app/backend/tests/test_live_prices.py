import importlib
import os
from datetime import datetime, timezone

import pytest
from sqlalchemy import create_engine, text

from worker.calendar import poll_window_open

TEST_DATABASE_URL = os.environ.get("TEST_DATABASE_URL")
needs_db = pytest.mark.skipif(not TEST_DATABASE_URL, reason="TEST_DATABASE_URL tidak diisi")


def utc(*args):
    return datetime(*args, tzinfo=timezone.utc)


def test_poll_window_follows_nyse_calendar():
    # winter (EST): open 14:30 UTC, close 21:00 UTC, last poll until 21:06
    assert not poll_window_open(utc(2026, 12, 9, 14, 29))
    assert poll_window_open(utc(2026, 12, 9, 14, 30))
    assert poll_window_open(utc(2026, 12, 9, 21, 5))
    assert not poll_window_open(utc(2026, 12, 9, 21, 7))
    # summer (EDT): open 13:30 UTC
    assert not poll_window_open(utc(2026, 7, 1, 13, 29))
    assert poll_window_open(utc(2026, 7, 1, 13, 30))
    # half-day after Thanksgiving closes 13:00 NY = 18:00 UTC
    assert poll_window_open(utc(2026, 11, 27, 18, 5))
    assert not poll_window_open(utc(2026, 11, 27, 18, 7))
    # holiday and weekend
    assert not poll_window_open(utc(2026, 12, 25, 16, 0))
    assert not poll_window_open(utc(2026, 12, 12, 16, 0))


def test_extended_hours_bars_are_dropped():
    from worker.calendar import regular_session_only

    rows = [bar("AAPL", utc(2026, 12, 9, 14, 25), 1.0),   # 09:25 NY pre-market
            bar("AAPL", utc(2026, 12, 9, 14, 30), 2.0),   # first regular bar
            bar("AAPL", utc(2026, 12, 9, 20, 55), 3.0),   # last regular bar
            bar("AAPL", utc(2026, 12, 9, 21, 0), 4.0),    # 16:00 NY after-hours
            bar("AAPL", utc(2026, 11, 27, 18, 0), 5.0),   # half-day closes 13:00 NY
            bar("AAPL", utc(2026, 11, 27, 17, 55), 6.0),
            bar("AAPL", utc(2026, 12, 12, 15, 0), 7.0)]   # Saturday
    assert [r["close"] for r in regular_session_only(rows)] == [2.0, 3.0, 6.0]
    assert regular_session_only([]) == []


def bar(ticker, ts, close):
    return {"ticker": ticker, "ts": ts, "open": close, "high": close, "low": close,
            "close": close, "volume": 10}


@needs_db
def test_bars_are_overwritten_and_event_written(monkeypatch):
    live = importlib.import_module("worker.live_prices")
    engine = create_engine(TEST_DATABASE_URL)
    for name in ("db.session", "worker.live_prices", "worker.news"):
        monkeypatch.setattr(importlib.import_module(name), "engine", engine)
    with engine.begin() as conn:
        conn.execute(text("truncate prices_intraday, prices_daily, vol_daily, pipeline_runs, events, stocks cascade"))
        conn.execute(text("insert into stocks (ticker, name, sector, aliases) values ('AAPL', 'A', 'T', '{}')"))
    now = utc(2026, 12, 9, 15, 0)
    first = utc(2026, 12, 9, 14, 55)
    calls = []

    def fake_fetch(tickers, start, end):
        calls.append(start)
        return [bar("AAPL", first, 100.0 + len(calls))]

    monkeypatch.setattr(live, "fetch_bars", fake_fetch)
    assert live.run_fetch_prices(now) == 1
    assert live.run_fetch_prices(now) == 1
    assert calls[1] == first
    with engine.connect() as conn:
        rows = conn.execute(text("select close from prices_intraday")).all()
        events = conn.execute(text("select type from events")).all()
        runs = conn.execute(text("select status from pipeline_runs where job = 'fetch_prices'")).all()
    assert [float(r[0]) for r in rows] == [102.0]
    assert len(events) == 2 and events[0][0] == "price.updated"
    assert [r[0] for r in runs] == ["ok", "ok"]
    with engine.begin() as conn:  # stored up to Friday's last bar: a closed market has nothing to fetch
        conn.execute(text("insert into prices_intraday (ticker, ts, open, high, low, close, volume) "
                          "values ('AAPL', :ts, 1, 1, 1, 1, 1)"), {"ts": utc(2026, 12, 11, 20, 55)})
    assert live.run_fetch_prices(utc(2026, 12, 12, 15, 0)) is None
    with engine.connect() as conn:
        assert conn.execute(text("select count(*) from prices_daily")).scalar() == 0
        assert conn.execute(text("select count(*) from vol_daily")).scalar() == 0
    with engine.begin() as conn:
        conn.execute(text("truncate prices_intraday, prices_daily, vol_daily, pipeline_runs, events, stocks cascade"))
    engine.dispose()


@needs_db
def test_live_quotes_uses_last_bar_and_close_before_its_session():
    from api import queries

    engine = create_engine(TEST_DATABASE_URL)
    with engine.begin() as conn:
        conn.execute(text("truncate prices_intraday, prices_daily, vol_daily, pipeline_runs, events, stocks cascade"))
        conn.execute(text("insert into stocks (ticker, name, sector, aliases) values ('AAPL', 'A', 'T', '{}'), "
                          "('MSFT', 'M', 'T', '{}')"))
        for day, close in (("2026-12-07", 100), ("2026-12-08", 110), ("2026-12-09", 999)):
            conn.execute(text("insert into prices_daily (ticker, day, open, high, low, close, volume) "
                              f"values ('AAPL', '{day}', 1, 1, 1, {close}, 1)"))
        for ts, close in (("2026-12-09 14:30+00", 111), ("2026-12-09 14:55+00", 112)):
            conn.execute(text("insert into prices_intraday values ('AAPL', :ts, 1, 1, 1, :c, 1)"),
                         {"ts": ts, "c": close})
        # 2026-12-10 03:00 UTC is still the evening of Dec 9 in New York
        conn.execute(text("insert into prices_intraday values ('MSFT', '2026-12-10 03:00+00', 1, 1, 1, 5, 1)"))
    with engine.connect() as conn:
        rows = queries.live_quotes(conn)
        single = queries.live_quotes(conn, "AAPL")
    engine.dispose()
    assert [r[0] for r in rows] == ["AAPL", "MSFT"]
    aapl = rows[0]
    assert float(aapl[2]) == 112.0 and str(aapl[3]) == "2026-12-09"
    assert str(aapl[4]) == "2026-12-08" and float(aapl[5]) == 110.0
    assert str(rows[1][3]) == "2026-12-09" and rows[1][5] is None
    assert len(single) == 1


def test_prices_behind_after_the_worker_was_down():
    from worker.calendar import prices_behind

    weekend = utc(2026, 12, 12, 16, 0)   # Saturday, Friday 11 Dec closed at 21:00 UTC
    assert prices_behind(weekend, utc(2026, 12, 11, 18, 40))    # stored bars stop at 13:40 NY
    assert prices_behind(weekend, None)                         # nothing stored at all
    assert not prices_behind(weekend, utc(2026, 12, 11, 20, 55))  # the last regular bar is there
    assert not prices_behind(weekend, utc(2026, 12, 11, 20, 45))  # within the 15 minute tolerance
    assert not prices_behind(utc(2026, 12, 9, 15, 0), utc(2026, 12, 9, 14, 30))  # session open: the poll handles it
    assert prices_behind(utc(2026, 12, 10, 14, 0), utc(2026, 12, 8, 20, 55))      # before the open, a whole session missed


@needs_db
def test_fetch_outside_the_poll_window_only_catches_up(monkeypatch):
    live = importlib.import_module("worker.live_prices")
    engine = create_engine(TEST_DATABASE_URL)
    for name in ("db.session", "worker.live_prices", "worker.news"):
        monkeypatch.setattr(importlib.import_module(name), "engine", engine)
    with engine.begin() as conn:
        conn.execute(text("truncate prices_intraday, prices_daily, vol_daily, pipeline_runs, events, stocks cascade"))
        conn.execute(text("insert into stocks (ticker, name, sector, aliases) values ('AAPL', 'A', 'T', '{}')"))
        conn.execute(text("insert into prices_intraday (ticker, ts, open, high, low, close, volume) "
                          "values ('AAPL', :ts, 1, 1, 1, 1, 1)"), {"ts": utc(2026, 12, 11, 18, 40)})
    calls = []

    def fake_fetch(tickers, start, end):
        calls.append(start)
        return [bar("AAPL", utc(2026, 12, 11, 20, 55), 5.0)]

    monkeypatch.setattr(live, "fetch_bars", fake_fetch)
    saturday = utc(2026, 12, 12, 16, 0)
    assert live.run_fetch_prices(saturday) == 1          # behind: fetched although the market is closed
    assert calls == [utc(2026, 12, 11, 18, 40)]          # from the newest stored bar
    assert live.run_fetch_prices(saturday) is None       # caught up: nothing to do on a weekend
    assert len(calls) == 1
