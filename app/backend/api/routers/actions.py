from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Query

from api import queries, ratelimit
from api.deps import get_conn, ticker_path
from worker.calendar import NEW_YORK, market_notes

router = APIRouter()

HISTORY_DAYS = 400
RECENT_COUNT = 6
CALENDAR_LIMIT = 200


def utc_now():
    return datetime.now(timezone.utc)


def number(value):
    return None if value is None else float(value)


def action_dict(kind, ex_date, pay_date, amount, special, new_rate, old_rate, ticker=None):
    item = {"kind": kind, "ex_date": ex_date, "pay_date": pay_date, "amount": number(amount), "special": special,
            "new_rate": number(new_rate), "old_rate": number(old_rate)}
    if ticker is not None:
        item["ticker"] = ticker
    return item


@router.get("/stocks/{ticker}/dividends")
def stock_dividends(ticker: str = Depends(ticker_path), conn=Depends(get_conn)):
    ratelimit.calendar_global.check("all")
    if not queries.stock_exists(conn, ticker):
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")
    today = utc_now().astimezone(NEW_YORK).date()
    rows = [action_dict(*row) for row in queries.action_rows(conn, ticker, today - timedelta(days=HISTORY_DAYS))]
    upcoming = [row for row in rows if row["ex_date"] >= today]
    recent = [row for row in rows if row["ex_date"] < today][::-1][:RECENT_COUNT]
    year_ago = today - timedelta(days=365)
    trailing = sum(row["amount"] for row in rows
                   if row["kind"] == "dividend" and year_ago < row["ex_date"] < today)
    closes = queries.last_prices(conn, ticker, 1)
    yield_12m = None
    if trailing > 0 and closes:
        yield_12m = trailing / float(closes[0][1])
    return {"ticker": ticker, "upcoming": upcoming, "recent": recent, "trailing_12m": trailing or None,
            "yield_12m": yield_12m}


@router.get("/calendar/events")
def calendar_events(days: int = Query(default=30, ge=1, le=90), conn=Depends(get_conn)):
    """Ex-dividend dates, splits, earnings dates, market holidays and early closes, in date order."""
    ratelimit.calendar_global.check("all")
    today = utc_now().astimezone(NEW_YORK).date()
    end = today + timedelta(days=days)
    events = []
    for day, kind, label in market_notes(today, end):
        events.append({"day": day, "type": kind, "label": label})
    for row in queries.upcoming_actions(conn, today, end, CALENDAR_LIMIT):
        ticker, kind, ex_date, pay_date, amount, special, new_rate, old_rate, name = row
        events.append({"day": ex_date, "type": kind, "ticker": ticker, "name": name, "pay_date": pay_date,
                       "amount": number(amount), "special": special, "new_rate": number(new_rate),
                       "old_rate": number(old_rate)})
    for ticker, name, day, hour, quarter, year, eps, revenue in queries.upcoming_earnings(conn, today, end, CALENDAR_LIMIT):
        events.append({"day": day, "type": "earnings", "ticker": ticker, "name": name, "hour": hour,
                       "quarter": quarter, "year": year, "eps_estimate": number(eps), "revenue_estimate": number(revenue)})
    order = {"closed": 0, "early_close": 1, "earnings": 2, "dividend": 3, "split": 4}
    events.sort(key=lambda event: (event["day"], order[event["type"]], event.get("ticker", "")))
    return {"from": today, "to": end, "events": events}
