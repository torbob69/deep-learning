from datetime import datetime, time, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query

from api import queries, ratelimit
from api.deps import get_conn, ticker_path
from worker.calendar import NEW_YORK, market_state

router = APIRouter()

SOURCE = "IEX"
STALE_AFTER = timedelta(minutes=20)
RETENTION = timedelta(days=30)
MAX_BARS = 5000


def utc_now():
    return datetime.now(timezone.utc)


def quote_item(row, now, is_open, session_day):
    ticker, ts, close, bar_day, prev_day, prev_close = row
    price = float(close)
    change = None
    if prev_close is not None:
        change = price / float(prev_close) - 1
    # market open: the last bar must be recent; closed: it must belong to the last session
    stale = now - ts > STALE_AFTER if is_open else bar_day != session_day
    return {"ticker": ticker, "price": price, "ts": ts, "session_day": bar_day,
            "prev_close": None if prev_close is None else float(prev_close),
            "prev_close_day": prev_day, "change": change, "stale": stale, "source": SOURCE}


def live_for(conn, ticker):
    rows = queries.live_quotes(conn, ticker)
    if not rows:
        return None
    now = utc_now()
    is_open, session_day, _ = market_state(now)
    item = quote_item(rows[0], now, is_open, session_day)
    item["market_open"] = is_open
    return item


@router.get("/stocks/live-prices")
def live_prices(conn=Depends(get_conn)):
    ratelimit.live_global.check("all")
    now = utc_now()
    is_open, session_day, _ = market_state(now)
    volumes = queries.session_volumes(conn)
    items = []
    for row in queries.live_quotes(conn):
        item = quote_item(row, now, is_open, session_day)
        item["volume"] = volumes.get(item["ticker"])
        items.append(item)
    return {"source": SOURCE, "market_open": is_open, "session_day": session_day, "as_of": now,
            "items": items}


@router.get("/stocks/{ticker}/quote")
def stock_quote(ticker: str = Depends(ticker_path), conn=Depends(get_conn)):
    ratelimit.live_global.check("all")
    if not queries.stock_exists(conn, ticker):
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")
    row = queries.latest_quote(conn, ticker)
    if row is None:
        return {"ticker": ticker, "source": SOURCE, "quote": None}
    bid, bid_size, ask, ask_size, ts = row
    now = utc_now()
    is_open, session_day, _ = market_state(now)
    stale = now - ts > STALE_AFTER if is_open else ts.astimezone(NEW_YORK).date() != session_day
    bid = None if bid is None else float(bid)
    ask = None if ask is None else float(ask)
    spread = None
    spread_pct = None
    if bid is not None and ask is not None and ask >= bid:
        spread = round(ask - bid, 4)
        spread_pct = spread / ((ask + bid) / 2)
    return {"ticker": ticker, "source": SOURCE, "market_open": is_open,
            "quote": {"bid": bid, "bid_size": bid_size, "ask": ask, "ask_size": ask_size,
                      "spread": spread, "spread_pct": spread_pct, "ts": ts, "stale": stale, "market_open": is_open}}


@router.get("/stocks/{ticker}/intraday")
def stock_intraday(ticker: str = Depends(ticker_path),
                   start: Optional[datetime] = Query(default=None, alias="from"),
                   conn=Depends(get_conn)):
    ratelimit.intraday_global.check("all")
    if not queries.stock_exists(conn, ticker):
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")
    now = utc_now()
    is_open, session_day, _ = market_state(now)
    if start is None:
        last_ts = queries.last_bar_time(conn, ticker)
        if last_ts is None:
            start = now
        else:
            # whole last session that has data, from midnight New York
            last_day = last_ts.astimezone(NEW_YORK).date()
            start = datetime.combine(last_day, time.min, tzinfo=NEW_YORK)
    elif start.tzinfo is None:
        start = start.replace(tzinfo=timezone.utc)
    if start < now - RETENTION:
        raise HTTPException(status_code=400, detail="from maksimal 30 hari ke belakang")
    bars = []
    for ts, open_, high, low, close, volume in queries.intraday_rows(conn, ticker, start, MAX_BARS):
        bars.append({"ts": ts, "open": float(open_), "high": float(high), "low": float(low),
                     "close": float(close), "volume": volume})
    return {"ticker": ticker, "source": SOURCE, "interval": "5m", "market_open": is_open,
            "session_day": session_day, "as_of": now, "bars": bars}
