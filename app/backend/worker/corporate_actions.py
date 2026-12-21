import json
from datetime import datetime, timedelta, timezone

from sqlalchemy import text

from db.session import engine
from worker.calendar import NEW_YORK
from worker.news_sources import alpaca_headers, get_json

ACTIONS_URL = "https://data.alpaca.markets/v1/corporate-actions"
LOOK_BACK = timedelta(days=400)
LOOK_AHEAD = timedelta(days=180)
CHUNK = 100

UPSERT_ACTION = text(
    """
    insert into corporate_actions (ticker, kind, ex_date, special, pay_date, amount, new_rate, old_rate)
    values (:ticker, :kind, :ex_date, :special, :pay_date, :amount, :new_rate, :old_rate)
    on conflict (ticker, kind, ex_date, special) do update
    set pay_date = excluded.pay_date, amount = excluded.amount,
        new_rate = excluded.new_rate, old_rate = excluded.old_rate
    """
)


def parse_actions(payload):
    rows = []
    for item in payload.get("cash_dividends", []):
        rows.append({"ticker": item["symbol"], "kind": "dividend", "ex_date": item["ex_date"],
                     "special": bool(item.get("special")), "pay_date": item.get("payable_date"),
                     "amount": item["rate"], "new_rate": None, "old_rate": None})
    for key in ("forward_splits", "reverse_splits"):
        for item in payload.get(key, []):
            rows.append({"ticker": item["symbol"], "kind": "split", "ex_date": item["ex_date"],
                         "special": False, "pay_date": item.get("payable_date"), "amount": None,
                         "new_rate": item["new_rate"], "old_rate": item["old_rate"]})
    return rows


def fetch_actions(tickers, start, end):
    params = {"symbols": ",".join(tickers), "types": "cash_dividend,forward_split,reverse_split",
              "start": start.isoformat(), "end": end.isoformat(), "limit": 1000}
    headers = alpaca_headers()
    rows = []
    while True:
        data = get_json(ACTIONS_URL, params, headers)
        rows.extend(parse_actions(data.get("corporate_actions") or {}))
        token = data.get("next_page_token")
        if not token:
            return rows
        params["page_token"] = token


def run_corporate_actions(now=None):
    now = now or datetime.now(timezone.utc)
    today = now.astimezone(NEW_YORK).date()
    with engine.connect() as conn:
        tickers = [r[0] for r in conn.execute(text("select ticker from stocks where is_active or extended order by 1"))]
    status, error, rows = "ok", None, []
    try:
        for i in range(0, len(tickers), CHUNK):
            rows.extend(fetch_actions(tickers[i:i + CHUNK], today - LOOK_BACK, today + LOOK_AHEAD))
        if rows:
            with engine.begin() as conn:
                conn.execute(UPSERT_ACTION, rows)
    except Exception as exc:
        status, error = "failed", str(exc)[:500]
    with engine.begin() as conn:
        conn.execute(text(
            """insert into pipeline_runs (job, status, stats, error, started_at, finished_at)
               values ('corporate_actions', :status, cast(:stats as jsonb), :error, :started, now())"""),
            {"status": status, "stats": json.dumps({"actions": len(rows)}), "error": error, "started": now})
    if status == "failed":
        raise RuntimeError(error)
    return len(rows)
