import math
from datetime import date, timedelta

from sqlalchemy import bindparam, text

from core.errors import UserError
from core.forecast import kappa_for, sigma_hat
from core.simulator import (BLOCK_DAYS, MAX_HISTORY_DAYS, SIGMA_REF_DAYS, realized_result,
                            simulate_log_paths, standardized_returns, summarize)
from db.session import engine
from ml.chronos import CONFIG
from worker.calendar import trading_days

MODEL_DAYS = 21
MAX_HORIZON = 63
MAX_STOCKS = 10
MAX_SCENARIOS = 10_000
YEAR_DAYS = 252


def query(conn, sql, tickers, **params):
    statement = text(sql).bindparams(bindparam("tickers", expanding=True))
    return conn.execute(statement, {"tickers": tickers, **params}).all()


def load_kappa_fits(conn, start):
    rows = conn.execute(text("select valid_from, kappa from kappa_fits where valid_from <= :start"),
                        {"start": start}).all()
    return [(r[0], float(r[1])) for r in rows]


def load_q50(conn, tickers, start):
    q50 = {}
    for ticker, h, value in query(conn, """select ticker, h, q50 from vol_forecasts
                                  where ticker in :tickers and as_of_day = :start and config = :config""",
                                  tickers, start=start, config=CONFIG):
        q50.setdefault(ticker, {})[h] = float(value)
    return q50


def load_history(conn, table, column, tickers, start):
    """{ticker: {day: value}}, hanya hari sebelum start."""
    history = {ticker: {} for ticker in tickers}
    sql = f"select ticker, day, {column} from {table} where ticker in :tickers and day < :start"
    for ticker, day, value in query(conn, sql, tickers, start=start):
        history[ticker][day] = float(value)
    return history


def load_last_price_day(conn, tickers):
    rows = query(conn, "select ticker, max(day) from prices_daily where ticker in :tickers group by ticker",
                 tickers)
    if len(rows) < len(set(tickers)):
        return None
    return min(row[1] for row in rows)


def load_actual_closes(conn, tickers, days):
    """Satu-satunya pembacaan data >= tanggal mulai."""
    closes = {ticker: {} for ticker in tickers}
    for ticker, day, close in query(conn, """select ticker, day, close from prices_daily
                                    where ticker in :tickers and day >= :first and day <= :last""",
                                    tickers, first=days[0], last=days[-1]):
        closes[ticker][day] = float(close)
    return closes


def z_pool(tickers, closes, sigmas):
    common = set(closes[tickers[0]])
    for ticker in tickers:
        common &= set(closes[ticker]) & set(sigmas[ticker])
    days = sorted(common)[-(MAX_HISTORY_DAYS + SIGMA_REF_DAYS + 1):]
    returns = []
    day_sigmas = []
    for previous, day in zip(days, days[1:]):
        returns.append([math.log(closes[t][day] / closes[t][previous]) for t in tickers])
        day_sigmas.append([sigmas[t][day] for t in tickers])
    if len(returns) < SIGMA_REF_DAYS + BLOCK_DAYS:
        raise UserError("Histori harga belum cukup untuk tanggal mulai ini")
    return standardized_returns(returns, day_sigmas)


def sigma_hat_matrix(tickers, horizon, q50, kappa, sigmas):
    """Baris = hari ke-1..horizon, kolom = saham."""
    columns = []
    for ticker in tickers:
        column = []
        for h in range(1, min(horizon, MODEL_DAYS) + 1):
            if h not in q50.get(ticker, {}):
                raise UserError("Forecast belum tersedia untuk tanggal mulai ini")
            column.append(sigma_hat(q50[ticker][h], kappa))
        if horizon > MODEL_DAYS:
            last_year = [sigmas[ticker][day] for day in sorted(sigmas[ticker])[-YEAR_DAYS:]]
            if not last_year:
                raise UserError("Histori volatilitas belum tersedia")
            column += [sum(last_year) / len(last_year)] * (horizon - MODEL_DAYS)
        columns.append(column)
    return [list(row) for row in zip(*columns)]


def price_path(tickers, days, closes, actual_closes):
    """days[0] = hari bursa sebelum tanggal mulai (harga beli), sisanya mulai tanggal mulai."""
    rows = []
    for index, day in enumerate(days):
        source = closes if index == 0 else actual_closes
        row = []
        for ticker in tickers:
            if day not in source[ticker]:
                raise UserError(f"Harga {ticker} tanggal {day} tidak tersedia")
            row.append(source[ticker][day])
        rows.append(row)
    return rows


def run_backtest(params, progress):
    tickers = [item["ticker"] for item in params["portfolio"]]
    amounts = [float(item["usd"]) for item in params["portfolio"]]
    horizon = int(params["horizon_days"])
    scenarios = int(params["scenarios"])
    start = date.fromisoformat(params["start_date"])
    if not 1 <= len(tickers) <= MAX_STOCKS or min(amounts) <= 0:
        raise UserError("Portofolio harus berisi 1 sampai 10 saham dengan nominal positif")
    if not 1 <= scenarios <= MAX_SCENARIOS:
        raise UserError("Jumlah skenario harus 1 sampai 10000")
    if not 1 <= horizon <= MAX_HORIZON:
        raise UserError("Horizon harus 1 sampai 63 hari bursa")
    progress(0)

    calendar = trading_days(start - timedelta(days=14), start + timedelta(days=130))
    if start not in calendar:
        raise UserError("Tanggal mulai bukan hari bursa")
    index = calendar.index(start)

    with engine.connect() as conn:
        last_price_day = load_last_price_day(conn, tickers)
        if last_price_day is None or calendar[index + horizon] > last_price_day:
            raise UserError("Harga asli belum cukup untuk horizon ini, pilih tanggal lebih awal")
        fits = load_kappa_fits(conn, start)
        if not fits:
            raise UserError("Kappa belum tersedia, pilih tanggal mulai yang lebih baru")
        q50 = load_q50(conn, tickers, start)
        closes = load_history(conn, "prices_daily", "close", tickers, start)
        sigmas = load_history(conn, "vol_daily", "sigma", tickers, start)
        days = calendar[index - 1:index + horizon]
        actual_closes = load_actual_closes(conn, tickers, days[1:])

    sigma_hats = sigma_hat_matrix(tickers, horizon, q50, kappa_for(start, fits), sigmas)
    z = z_pool(tickers, closes, sigmas)
    path = price_path(tickers, days, closes, actual_closes)
    progress(10)

    log_paths = simulate_log_paths(z, sigma_hats, scenarios, seed=params.get("seed"),
                                   progress=lambda percent: progress(10 + percent * 8 // 10))
    metrics = summarize(log_paths, amounts)
    fan = metrics.pop("fan")
    realized = realized_result(log_paths, amounts, path)
    progress(100)
    return {"fan": fan, "metrics": metrics,
            "actual": {"values": realized["realized_values"], "percentile": realized["percentile"]}}
