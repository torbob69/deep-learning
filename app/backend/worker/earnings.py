import json
import os
import time
from datetime import datetime, timedelta, timezone

from sqlalchemy import text

from db.session import engine
from worker.calendar import NEW_YORK
from worker.news_sources import FINNHUB_PAUSE, get_json

EARNINGS_URL = "https://finnhub.io/api/v1/calendar/earnings"
LOOK_AHEAD = timedelta(days=120)

INSERT_EARNINGS = text(
    """
    insert into earnings_calendar (ticker, day, hour, quarter, year, eps_estimate, revenue_estimate)
    values (:ticker, :day, :hour, :quarter, :year, :eps_estimate, :revenue_estimate)
    on conflict (ticker, day) do update
    set hour = excluded.hour, quarter = excluded.quarter, year = excluded.year,
        eps_estimate = excluded.eps_estimate, revenue_estimate = excluded.revenue_estimate
    """
)


def parse_earnings(payload):
    rows = []
    for item in payload.get("earningsCalendar") or []:
        rows.append({"ticker": item["symbol"], "day": item["date"], "hour": item.get("hour") or "",
                     "quarter": item.get("quarter"), "year": item.get("year"),
                     "eps_estimate": item.get("epsEstimate"), "revenue_estimate": item.get("revenueEstimate")})
    return rows


def run_earnings(now=None):
    """One request per stock: the range query without a symbol is capped at 1500 rows for the whole market."""
    now = now or datetime.now(timezone.utc)
    today = now.astimezone(NEW_YORK).date()
    headers = {"X-Finnhub-Token": os.environ["FINNHUB_API_KEY"]}
    with engine.connect() as conn:
        tickers = [r[0] for r in conn.execute(text("select ticker from stocks where is_active order by 1"))]
    status, error, count = "ok", None, 0
    try:
        for ticker in tickers:
            params = {"symbol": ticker, "from": today.isoformat(), "to": (today + LOOK_AHEAD).isoformat()}
            rows = [row for row in parse_earnings(get_json(EARNINGS_URL, params, headers)) if row["ticker"] == ticker]
            with engine.begin() as conn:
                # dates move, so the stock's upcoming rows are replaced rather than merged
                conn.execute(text("delete from earnings_calendar where ticker = :t and day >= :d"),
                             {"t": ticker, "d": today})
                if rows:
                    conn.execute(INSERT_EARNINGS, rows)
            count += len(rows)
            time.sleep(FINNHUB_PAUSE)
    except Exception as exc:
        status, error = "failed", str(exc)[:500]
    with engine.begin() as conn:
        conn.execute(text(
            """insert into pipeline_runs (job, status, stats, error, started_at, finished_at)
               values ('earnings', :status, cast(:stats as jsonb), :error, :started, now())"""),
            {"status": status, "stats": json.dumps({"dates": count}), "error": error, "started": now})
    if status == "failed":
        raise RuntimeError(error)
    return count
