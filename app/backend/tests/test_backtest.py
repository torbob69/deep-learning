import contextlib
import math
import os
from datetime import date, timedelta

import pytest
from sqlalchemy import create_engine, text

from ml.chronos import CONFIG
from worker import backtest
from worker.calendar import trading_days

START = date(2026, 6, 1)
CALENDAR = trading_days(date(2026, 1, 2), date(2026, 9, 30))
INDEX = CALENDAR.index(START)
TICKERS = ["AAA", "BBB"]
TEST_DATABASE_URL = os.environ.get("TEST_DATABASE_URL")


def fake_close(ticker, day):
    """Harga unik per hari supaya baris yang tergeser langsung ketahuan."""
    position = CALENDAR.index(day)
    if ticker == "AAA":
        return 100 + position + 3 * math.sin(position)
    return 50 + 2 * math.cos(position)


def make_params(horizon=5, start=START):
    return {"portfolio": [{"ticker": "AAA", "usd": 6000}, {"ticker": "BBB", "usd": 4000}],
            "horizon_days": horizon, "scenarios": 200, "start_date": start.isoformat(), "seed": 1}


def fake_history(table, start):
    history = {}
    for ticker in TICKERS:
        history[ticker] = {}
        for day in CALENDAR:
            if day < start:
                history[ticker][day] = fake_close(ticker, day) if table == "prices_daily" else 0.02
    return history


@pytest.fixture
def fake_data(monkeypatch):
    class FakeEngine:
        def connect(self):
            return contextlib.nullcontext()

    data = {"last_day": CALENDAR[-1], "fits": [(date(2026, 5, 4), 1.2), (date(2026, 5, 25), 1.5)],
            "q50": {ticker: {h: 0.02 for h in range(1, 22)} for ticker in TICKERS}}

    def actual(conn, tickers, days):
        assert min(days) == START
        return {t: {d: fake_close(t, d) for d in days} for t in tickers}

    monkeypatch.setattr(backtest, "engine", FakeEngine())
    monkeypatch.setattr(backtest, "load_last_price_day", lambda conn, tickers: data["last_day"])
    monkeypatch.setattr(backtest, "load_kappa_fits", lambda conn, start: data["fits"])
    monkeypatch.setattr(backtest, "load_q50", lambda conn, tickers, start: data["q50"])
    monkeypatch.setattr(backtest, "load_history",
                        lambda conn, table, column, tickers, start: fake_history(table, start))
    monkeypatch.setattr(backtest, "load_actual_closes", actual)
    return data


@pytest.mark.parametrize("horizon", [1, 5, 63])
def test_actual_path_starts_at_close_before_start_date(fake_data, horizon):
    percents = []
    result = backtest.run_backtest(make_params(horizon), percents.append)

    days = CALENDAR[INDEX - 1:INDEX + horizon]
    expected = []
    for day in days:
        expected.append(6000 * fake_close("AAA", day) / fake_close("AAA", days[0])
                        + 4000 * fake_close("BBB", day) / fake_close("BBB", days[0]))
    assert result["actual"]["values"] == pytest.approx(expected)
    assert len(result["actual"]["values"]) == horizon + 1
    assert days[1] == START
    assert 0 <= result["actual"]["percentile"] <= 100
    for values in result["fan"].values():
        assert len(values) == horizon + 1
    assert set(result["metrics"]) == {"start_value", "median_final", "prob_loss", "var_95", "cvar_95",
                                      "median_max_drawdown", "risk_contribution"}
    assert percents[0] == 0 and percents[-1] == 100
    assert percents == sorted(percents)


def test_sigma_hat_uses_kappa_then_one_year_mean():
    q50 = {"AAA": {h: 0.01 * h for h in range(1, 22)}}
    sigmas = {"AAA": {}}
    for i in range(300):
        sigmas["AAA"][date(2025, 1, 1) + timedelta(days=i)] = 0.9 if i < 48 else 0.03
    rows = backtest.sigma_hat_matrix(["AAA"], 23, q50, 1.5, sigmas)
    assert rows[0] == [pytest.approx(0.015)]
    assert rows[20] == [pytest.approx(0.315)]
    assert rows[21] == rows[22] == [pytest.approx(0.03)]


def test_latest_kappa_not_after_start_date(fake_data, monkeypatch):
    used = []
    original = backtest.sigma_hat_matrix

    def spy(tickers, horizon, q50, kappa, sigmas):
        used.append(kappa)
        return original(tickers, horizon, q50, kappa, sigmas)

    monkeypatch.setattr(backtest, "sigma_hat_matrix", spy)
    backtest.run_backtest(make_params(), lambda percent: None)
    assert used == [1.5]


def test_rejected_dates(fake_data):
    def fails(params, message):
        with pytest.raises(ValueError, match=message):
            backtest.run_backtest(params, lambda percent: None)

    fails(make_params(start=date(2026, 5, 31)), "bukan hari bursa")
    fails(make_params(horizon=64), "Horizon")
    fake_data["last_day"] = CALENDAR[INDEX + 4]
    fails(make_params(horizon=5), "Harga asli belum cukup")
    fake_data["last_day"] = CALENDAR[INDEX + 5]
    backtest.run_backtest(make_params(horizon=5), lambda percent: None)
    fake_data["q50"] = {}
    fails(make_params(), "Forecast belum tersedia")
    fake_data["fits"] = []
    fails(make_params(), "Kappa belum tersedia")


@pytest.mark.skipif(not TEST_DATABASE_URL, reason="TEST_DATABASE_URL tidak diisi")
def test_sql_ignores_data_from_start_date_on(monkeypatch):
    engine = create_engine(TEST_DATABASE_URL)
    monkeypatch.setattr(backtest, "engine", engine)
    tables = "prices_daily, vol_daily, vol_forecasts, kappa_fits, stocks"
    kappa_sql = text("insert into kappa_fits (valid_from, kappa, n_obs, window_start, window_end) "
                     "values (:d, :k, 1, :d, :d)")
    with engine.begin() as conn:
        conn.execute(text(f"truncate {tables} cascade"))
        for ticker in TICKERS:
            conn.execute(text("insert into stocks (ticker, name, sector) values (:t, :t, 'Tech')"), {"t": ticker})
            for day in CALENDAR:
                close = fake_close(ticker, day)
                conn.execute(text("insert into prices_daily values (:t, :d, :c, :c, :c, :c, 1)"),
                             {"t": ticker, "d": day, "c": close})
                conn.execute(text("insert into vol_daily values (:t, :d, 0.02)"), {"t": ticker, "d": day})
            for h in range(1, 22):
                conn.execute(text("insert into vol_forecasts values (:t, :d, :h, 0.01, 0.02, 0.03, :c)"),
                             {"t": ticker, "d": START, "h": h, "c": CONFIG})
        conn.execute(kappa_sql, {"d": START, "k": 1.3})
    try:
        clean = backtest.run_backtest(make_params(horizon=30), lambda percent: None)
        with engine.begin() as conn:
            conn.execute(text("update vol_daily set sigma = 5 where day >= :d"), {"d": START})
            conn.execute(text("update prices_daily set close = close * 3 where day >= :d"),
                         {"d": CALENDAR[INDEX + 30]})
            conn.execute(text("insert into vol_forecasts select ticker, :d, h, 9, 9, 9, config "
                              "from vol_forecasts"), {"d": CALENDAR[INDEX + 1]})
            conn.execute(kappa_sql, {"d": CALENDAR[INDEX + 1], "k": 9})
        poisoned = backtest.run_backtest(make_params(horizon=30), lambda percent: None)
        assert poisoned == clean
        assert clean["actual"]["values"][1] == pytest.approx(
            6000 * fake_close("AAA", START) / fake_close("AAA", CALENDAR[INDEX - 1])
            + 4000 * fake_close("BBB", START) / fake_close("BBB", CALENDAR[INDEX - 1]), rel=1e-5)
    finally:
        with engine.begin() as conn:
            conn.execute(text(f"truncate {tables} cascade"))
        engine.dispose()
