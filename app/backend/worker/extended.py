import json
from datetime import datetime, timedelta, timezone

from sqlalchemy import text

from db.session import engine
from worker.calendar import NEW_YORK
from worker.news_sources import alpaca_headers, get_json

BARS_URL = "https://data.alpaca.markets/v2/stocks/bars"
FIRST_FETCH = timedelta(days=5 * 366)
OVERLAP = timedelta(days=7)
CHUNK = 100

UPSERT_PRICE = text(
    """
    insert into prices_daily (ticker, day, open, high, low, close, volume)
    values (:ticker, :day, :open, :high, :low, :close, :volume)
    on conflict (ticker, day) do update
    set open = excluded.open, high = excluded.high, low = excluded.low,
        close = excluded.close, volume = excluded.volume
    """
)


def parse_daily(payload, today):
    rows = []
    for ticker, bars in (payload.get("bars") or {}).items():
        for bar in bars:
            # t is midnight New York in UTC, so its date part is the trading day
            day = datetime.fromisoformat(bar["t"][:10]).date()
            # a bar for today is still being built
            if day >= today:
                continue
            rows.append({"ticker": ticker, "day": day, "open": bar["o"], "high": bar["h"], "low": bar["l"],
                         "close": bar["c"], "volume": int(bar["v"])})
    return rows


def fetch_daily(tickers, start, today):
    # SIP daily bars are allowed on the free plan when they are older than 15 minutes, and IEX-only bars would be wrong
    params = {"symbols": ",".join(tickers), "timeframe": "1Day", "feed": "sip", "adjustment": "all",
              "start": start.isoformat(), "limit": 10000, "sort": "asc"}
    headers = alpaca_headers()
    rows = []
    while True:
        data = get_json(BARS_URL, params, headers)
        rows.extend(parse_daily(data, today))
        token = data.get("next_page_token")
        if not token:
            return rows
        params["page_token"] = token


def run_extended_prices(now=None):
    now = now or datetime.now(timezone.utc)
    today = now.astimezone(NEW_YORK).date()
    with engine.connect() as conn:
        tickers = [r[0] for r in conn.execute(text("select ticker from stocks where extended order by 1"))]
        # a ticker with no history yet is filled from scratch, the rest from the last stored day
        empty = [r[0] for r in conn.execute(text(
            """select s.ticker from stocks s where s.extended
               and not exists (select 1 from prices_daily p where p.ticker = s.ticker)"""))]
        last = conn.execute(text(
            "select max(day) from prices_daily p join stocks s on s.ticker = p.ticker and s.extended")).scalar()
    status, error, count = "ok", None, 0
    try:
        groups = []
        if empty:
            groups.append((empty, now - FIRST_FETCH))
        known = [t for t in tickers if t not in set(empty)]
        if known and last is not None:
            groups.append((known, datetime.combine(last, datetime.min.time(), tzinfo=timezone.utc) - OVERLAP))
        for group, start in groups:
            for i in range(0, len(group), CHUNK):
                rows = fetch_daily(group[i:i + CHUNK], start, today)
                if rows:
                    with engine.begin() as conn:
                        conn.execute(UPSERT_PRICE, rows)
                count += len(rows)
    except Exception as exc:
        status, error = "failed", str(exc)[:500]
    with engine.begin() as conn:
        conn.execute(text(
            """insert into pipeline_runs (job, status, stats, error, started_at, finished_at)
               values ('extended_prices', :status, cast(:stats as jsonb), :error, :started, now())"""),
            {"status": status, "stats": json.dumps({"bars": count}), "error": error, "started": now})
    if status == "failed":
        raise RuntimeError(error)
    return count
