import json
from datetime import datetime, timedelta, timezone

from sqlalchemy import text

from db.session import engine
from worker.calendar import poll_window_open, regular_session_only
from worker.news import write_event
from worker.news_sources import alpaca_headers, get_json, parse_time
from worker.queued import fill_queued_market_orders
from worker.trading import match_orders

BARS_URL = "https://data.alpaca.markets/v2/stocks/bars"
RETENTION = timedelta(days=30)
FIRST_FETCH = timedelta(days=5)
EVENT_WINDOW = timedelta(minutes=5)

UPSERT_BAR = text(
    """
    insert into prices_intraday (ticker, ts, open, high, low, close, volume)
    values (:ticker, :ts, :open, :high, :low, :close, :volume)
    on conflict (ticker, ts) do update
    set open = excluded.open, high = excluded.high, low = excluded.low,
        close = excluded.close, volume = excluded.volume
    """
)


def fetch_bars(tickers, start, end):
    params = {"symbols": ",".join(tickers), "timeframe": "5Min", "feed": "iex", "adjustment": "raw",
              "start": start.isoformat(), "end": end.isoformat(), "limit": 10000, "sort": "asc"}
    headers = alpaca_headers()
    rows = []
    while True:
        data = get_json(BARS_URL, params, headers)
        for ticker, bars in (data.get("bars") or {}).items():
            for bar in bars:
                rows.append({"ticker": ticker, "ts": parse_time(bar["t"]), "open": bar["o"],
                             "high": bar["h"], "low": bar["l"], "close": bar["c"], "volume": int(bar["v"])})
        token = data.get("next_page_token")
        if not token:
            return rows
        params["page_token"] = token


def event_bars(rows):
    cutoff = max(row["ts"] for row in rows) - EVENT_WINDOW
    bars = []
    for row in rows:
        if row["ts"] >= cutoff:
            bars.append({**row, "ts": row["ts"].isoformat()})
    return bars


def run_fetch_prices(now=None):
    now = now or datetime.now(timezone.utc)
    if not poll_window_open(now):
        return None
    with engine.connect() as conn:
        tickers = [r[0] for r in conn.execute(text("select ticker from stocks where is_active order by 1"))]
        last_ts = conn.execute(text("select max(ts) from prices_intraday")).scalar()
    start = max(last_ts, now - RETENTION) if last_ts else now - FIRST_FETCH
    status, error, rows = "ok", None, []
    try:
        rows = regular_session_only(fetch_bars(tickers, start, now))
        if rows:
            with engine.begin() as conn:
                conn.execute(UPSERT_BAR, rows)
    except Exception as exc:
        status, error = "failed", str(exc)[:500]
    fills = 0
    if status == "ok":
        # a matching failure must not mark the price fetch as failed
        try:
            fills = match_orders(engine) + fill_queued_market_orders(engine)
        except Exception as exc:
            error = ("orders: " + str(exc))[:500]
    with engine.begin() as conn:
        conn.execute(text(
            """insert into pipeline_runs (job, status, stats, error, started_at, finished_at)
               values ('fetch_prices', :status, cast(:stats as jsonb), :error, :started, now())"""),
            {"status": status, "stats": json.dumps({"bars": len(rows), "fills": fills}), "error": error,
             "started": now})
        if status == "ok" and rows:
            write_event(conn, "price.updated", {"bars": event_bars(rows)})
    if status == "failed":
        raise RuntimeError(error)
    return len(rows)
