import json
import threading
from datetime import datetime, timedelta, timezone

from sqlalchemy import text

from db.session import engine
from worker.calendar import poll_window_open, prices_behind, regular_session_only
from worker.news import write_event
from worker.news_sources import alpaca_headers, get_json, parse_time
from worker.queued import fill_queued_market_orders
from worker.trading import match_orders

BARS_URL = "https://data.alpaca.markets/v2/stocks/bars"
QUOTES_URL = "https://data.alpaca.markets/v2/stocks/quotes/latest"
QUOTE_CHUNK = 300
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


UPSERT_QUOTE = text(
    """
    insert into quotes_latest (ticker, bid, bid_size, ask, ask_size, ts)
    values (:ticker, :bid, :bid_size, :ask, :ask_size, :ts)
    on conflict (ticker) do update
    set bid = excluded.bid, bid_size = excluded.bid_size, ask = excluded.ask,
        ask_size = excluded.ask_size, ts = excluded.ts
    """
)


def parse_quotes(payload):
    rows = []
    for ticker, quote in (payload.get("quotes") or {}).items():
        # Alpaca sends 0 for a side that has no order
        bid, ask = quote.get("bp") or None, quote.get("ap") or None
        rows.append({"ticker": ticker, "bid": bid, "bid_size": quote.get("bs") if bid else None,
                     "ask": ask, "ask_size": quote.get("as") if ask else None, "ts": parse_time(quote["t"])})
    return rows


def store_quotes(tickers):
    headers = alpaca_headers()
    for i in range(0, len(tickers), QUOTE_CHUNK):
        data = get_json(QUOTES_URL, {"symbols": ",".join(tickers[i:i + QUOTE_CHUNK]), "feed": "iex"}, headers)
        rows = parse_quotes(data)
        if rows:
            with engine.begin() as conn:
                conn.execute(UPSERT_QUOTE, rows)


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


_running = threading.Lock()


def run_fetch_prices(now=None):
    # the minute poll, the startup catch-up and the half-hourly catch-up share this; one at a time
    if not _running.acquire(blocking=False):
        return None
    try:
        return _fetch_prices(now or datetime.now(timezone.utc))
    finally:
        _running.release()


def _fetch_prices(now):
    with engine.connect() as conn:
        tickers = [r[0] for r in conn.execute(text("select ticker from stocks where is_active or extended order by 1"))]
        core = {r[0] for r in conn.execute(text("select ticker from stocks where is_active"))}
        last_ts = conn.execute(text("select max(ts) from prices_intraday")).scalar()
    # inside the poll window always; outside it only to catch up bars missed while the worker was down
    if not poll_window_open(now) and not prices_behind(now, last_ts):
        return None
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
        # a matching or quote failure must not mark the price fetch as failed
        try:
            fills = match_orders(engine) + fill_queued_market_orders(engine)
        except Exception as exc:
            error = ("orders: " + str(exc))[:500]
        try:
            store_quotes(tickers)
        except Exception as exc:
            error = ("quotes: " + str(exc))[:500]
    with engine.begin() as conn:
        conn.execute(text(
            """insert into pipeline_runs (job, status, stats, error, started_at, finished_at)
               values ('fetch_prices', :status, cast(:stats as jsonb), :error, :started, now())"""),
            {"status": status, "stats": json.dumps({"bars": len(rows), "fills": fills}), "error": error,
             "started": now})
        if status == "ok" and rows:
            # the event feeds the app's live strip, which only follows the core stocks
            core_rows = [row for row in rows if row["ticker"] in core]
            if core_rows:
                write_event(conn, "price.updated", {"bars": event_bars(core_rows)})
    if status == "failed":
        raise RuntimeError(error)
    return len(rows)
