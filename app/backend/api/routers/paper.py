from datetime import datetime, timedelta, timezone
from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import text

from api import queries, ratelimit
from api.auth import paper_account_id
from api.deps import get_conn
from api.routers.live import SOURCE
from api.schemas import PaperOrderRequest
from core.equity import equity_curve
from core.performance import day_stats, trade_stats
from worker.calendar import NEW_YORK, market_state, next_session, trading_days
from worker.trading import MAX_OPEN_ORDERS, START_CASH, apply_fill, lock_account, notify_account

router = APIRouter()

LIST_LIMIT = 100
EQUITY_DAYS = 366
# ponytail: trades beyond this are ignored, so cash would drift; precompute daily snapshots if accounts get that busy
EQUITY_TRADE_LIMIT = 20000
# a market order fills at the stored bar price, so the last successful price poll must be recent
MARKET_PRICE_MAX_AGE = timedelta(minutes=3)
NOTE = "Virtual money for education. Not real trading and not investment advice."


def utc_now():
    return datetime.now(timezone.utc)


def number(value):
    return None if value is None else float(value)


def check_limits(client_id, write):
    (ratelimit.paper_write_client if write else ratelimit.paper_read_client).check(client_id)
    ratelimit.paper_global.check("all")


def order_dict(row):
    return {"id": str(row["id"]), "ticker": row["ticker"], "side": row["side"], "type": row["type"],
            "qty": row["qty"], "limit_price": number(row["limit_price"]), "stop_price": number(row["stop_price"]),
            "status": row["status"], "reason": row["reason"], "fill_price": number(row["fill_price"]),
            "fill_bar_ts": row["fill_bar_ts"], "created_at": row["created_at"],
            "queued": row["queued"] and row["status"] == "open"}


def account_view(conn, client_id):
    # a plain read: no row lock, so it never waits behind the worker's fills
    row = conn.execute(text(
        "select cash, initial_cash, notify_id from paper_accounts where client_id = :c"), {"c": client_id}).first()
    if row is None:
        row = (START_CASH, START_CASH, None)
    cash, initial, notify_id = row
    held = conn.execute(text(
        "select ticker, qty, avg_cost from paper_positions where client_id = :c order by ticker"),
        {"c": client_id}).all()
    live = {row[0]: row for row in queries.live_quotes(conn)}
    closes = {}
    missing = [ticker for ticker, _, _ in held if ticker not in live]
    if missing:
        for ticker, close in conn.execute(text(
                """select distinct on (ticker) ticker, close from prices_daily
                   where ticker = any(:t) order by ticker, day desc"""), {"t": missing}):
            closes[ticker] = close
    positions = []
    equity = cash
    for ticker, qty, avg_cost in held:
        if ticker in live:
            price, source = live[ticker][2], SOURCE
        elif ticker in closes:
            price, source = closes[ticker], "daily close"
        else:
            price, source = avg_cost, "cost"
        value = Decimal(price) * qty
        equity += value
        positions.append({"ticker": ticker, "qty": qty, "avg_cost": number(avg_cost), "price": number(price),
                          "price_source": source, "value": number(value),
                          "unrealized": number(value - avg_cost * qty)})
    realized = conn.execute(text("select coalesce(sum(realized_pnl), 0) from paper_trades where client_id = :c"),
                            {"c": client_id}).scalar()
    open_orders = conn.execute(text("select count(*) from paper_orders where client_id = :c and status = 'open'"),
                               {"c": client_id}).scalar()
    now = utc_now()
    is_open, _, _ = market_state(now)
    next_open = None if is_open else next_session(now)[0]
    conn.commit()
    return {"cash": number(cash), "initial_cash": number(initial), "equity": number(equity),
            "pnl": number(equity - initial), "realized_pnl": number(realized), "positions": positions,
            "open_orders": open_orders, "notify": notify_id, "market_open": is_open, "next_open": next_open,
            "note": NOTE}


@router.get("/paper/account")
def get_account(client_id=Depends(paper_account_id), conn=Depends(get_conn)):
    check_limits(client_id, write=False)
    return account_view(conn, client_id)


@router.get("/paper/orders")
def list_orders(client_id=Depends(paper_account_id), conn=Depends(get_conn)):
    check_limits(client_id, write=False)
    rows = conn.execute(text(
        """select * from paper_orders where client_id = :c order by created_at desc limit :n"""),
        {"c": client_id, "n": LIST_LIMIT}).mappings().all()
    return {"orders": [order_dict(row) for row in rows]}


@router.get("/paper/trades")
def list_trades(client_id=Depends(paper_account_id), conn=Depends(get_conn)):
    check_limits(client_id, write=False)
    rows = conn.execute(text(
        """select ticker, side, qty, price, bar_ts, realized_pnl, executed_at from paper_trades
           where client_id = :c order by executed_at desc, id desc limit :n"""),
        {"c": client_id, "n": LIST_LIMIT}).mappings().all()
    trades = []
    for row in rows:
        trades.append({"ticker": row["ticker"], "side": row["side"], "qty": row["qty"], "price": number(row["price"]),
                       "bar_ts": row["bar_ts"], "realized_pnl": number(row["realized_pnl"]),
                       "executed_at": row["executed_at"]})
    return {"trades": trades}


def equity_points(conn, client_id):
    """(initial cash, [(day, equity)]) for the account, or None when it has no row yet."""
    start_row = queries.paper_account_start(conn, client_id)
    if start_row is None:
        return None
    created_at, initial = start_row
    today = utc_now().astimezone(NEW_YORK).date()
    first = max(created_at.astimezone(NEW_YORK).date(), today - timedelta(days=EQUITY_DAYS))
    trades = [(bar_ts.astimezone(NEW_YORK).date(), ticker, side, qty, price)
              for bar_ts, ticker, side, qty, price in queries.paper_trade_rows(conn, client_id, EQUITY_TRADE_LIMIT)]
    closes = {}
    tickers = sorted({trade[1] for trade in trades})
    if tickers:
        for ticker, day, close in queries.daily_closes(conn, tickers, first - timedelta(days=10)):
            closes.setdefault(ticker, []).append((day, close))
    days = trading_days(first, today)
    points = [(day, float(value)) for day, value in equity_curve(initial, days, trades, closes)]
    if points and points[-1][0] == today:
        # today's point follows the live prices, like the portfolio total
        points[-1] = (today, account_view(conn, client_id)["equity"])
    return initial, points


@router.get("/paper/equity")
def get_equity(client_id=Depends(paper_account_id), conn=Depends(get_conn)):
    check_limits(client_id, write=False)
    found = equity_points(conn, client_id)
    if found is None:
        return {"initial_cash": None, "points": []}
    initial, points = found
    return {"initial_cash": number(initial), "points": [{"day": day, "equity": value} for day, value in points]}


@router.get("/paper/performance")
def get_performance(client_id=Depends(paper_account_id), conn=Depends(get_conn)):
    check_limits(client_id, write=False)
    found = equity_points(conn, client_id)
    rows = queries.paper_closed_rows(conn, client_id, EQUITY_TRADE_LIMIT)
    closed = [(bar_ts.astimezone(NEW_YORK).date(), ticker, float(pnl)) for bar_ts, ticker, pnl in rows]
    by_ticker = {}
    for _, ticker, pnl in closed:
        entry = by_ticker.setdefault(ticker, {"ticker": ticker, "realized": 0.0, "closed": 0, "wins": 0})
        entry["realized"] += pnl
        entry["closed"] += 1
        entry["wins"] += 1 if pnl > 0 else 0
    stats = trade_stats(closed)
    for key in ("best", "worst"):
        if stats[key] is not None:
            day, ticker, pnl = stats[key]
            stats[key] = {"day": day, "ticker": ticker, "pnl": pnl}
    days = day_stats(found[1] if found else [])
    for key in ("best", "worst"):
        if days[key] is not None:
            day, change = days[key]
            days[key] = {"day": day, "change": change}
    return {"trades": stats, "days": days,
            "by_ticker": sorted(by_ticker.values(), key=lambda entry: -entry["realized"]),
            "trade_count": queries.paper_trade_count(conn, client_id)}


def estimate_price(conn, body):
    if body.type == "limit":
        return body.limit_price
    if body.type == "stop":
        return body.stop_price
    return conn.execute(text(
        """select coalesce(
               (select close from prices_intraday where ticker = :t order by ts desc limit 1),
               (select close from prices_daily where ticker = :t order by day desc limit 1))"""),
        {"t": body.ticker}).scalar()


def queue_order(conn, client_id, body):
    cash, _ = lock_account(conn, client_id)
    if conn.execute(text("select count(*) from paper_orders where client_id = :c and status = 'open'"),
                    {"c": client_id}).scalar() >= MAX_OPEN_ORDERS:
        raise HTTPException(status_code=429, detail="terlalu banyak order yang menunggu")
    if body.side == "sell":
        held = conn.execute(text("select qty from paper_positions where client_id = :c and ticker = :t"),
                            {"c": client_id, "t": body.ticker}).scalar() or 0
        queued_sells = conn.execute(text(
            """select coalesce(sum(qty), 0) from paper_orders
               where client_id = :c and ticker = :t and side = 'sell' and status = 'open'"""),
            {"c": client_id, "t": body.ticker}).scalar()
        if body.qty + queued_sells > held:
            raise HTTPException(status_code=422, detail="jumlah saham tidak cukup")
    else:
        price = estimate_price(conn, body)
        if price is not None and price * body.qty > cash:
            raise HTTPException(status_code=422, detail="saldo tidak cukup")
    order_id = conn.execute(text(
        """insert into paper_orders (client_id, ticker, side, type, qty, limit_price, stop_price, queued)
           values (:c, :t, :s, :y, :q, :lp, :sp, true) returning id"""),
        {"c": client_id, "t": body.ticker, "s": body.side, "y": body.type, "q": body.qty,
         "lp": body.limit_price, "sp": body.stop_price}).scalar()
    row = conn.execute(text("select * from paper_orders where id = :id"), {"id": order_id}).mappings().one()
    conn.commit()
    return order_dict(row)


@router.post("/paper/orders", status_code=201)
def place_order(body: PaperOrderRequest, client_id=Depends(paper_account_id), conn=Depends(get_conn)):
    check_limits(client_id, write=True)
    now = utc_now()
    is_open, session_day, _ = market_state(now)
    if not queries.stock_exists(conn, body.ticker):
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")
    if not is_open:
        return queue_order(conn, client_id, body)
    cash, _ = lock_account(conn, client_id)
    if body.type != "market":
        if conn.execute(text("select count(*) from paper_orders where client_id = :c and status = 'open'"),
                        {"c": client_id}).scalar() >= MAX_OPEN_ORDERS:
            raise HTTPException(status_code=429, detail="terlalu banyak order yang menunggu")
    held = conn.execute(text("select qty from paper_positions where client_id = :c and ticker = :t"),
                        {"c": client_id, "t": body.ticker}).scalar() or 0
    if body.side == "sell" and body.qty > held:
        raise HTTPException(status_code=422, detail="jumlah saham tidak cukup")
    price = None
    bar_ts = None
    if body.type == "market":
        rows = queries.live_quotes(conn, body.ticker)
        last_poll = queries.last_price_time(conn)
        # the bar must also be from today's session (a stock with no trade yet today has only yesterday's bar)
        if (not rows or rows[0][3] != session_day or last_poll is None
                or now - last_poll > MARKET_PRICE_MAX_AGE):
            raise HTTPException(status_code=409, detail="harga live belum tersedia")
        bar_ts, price = rows[0][1], rows[0][2]
    else:
        reference = body.limit_price if body.type == "limit" else body.stop_price
        if body.side == "buy" and reference * body.qty > cash:
            raise HTTPException(status_code=422, detail="saldo tidak cukup")
    order_id = conn.execute(text(
        """insert into paper_orders (client_id, ticker, side, type, qty, limit_price, stop_price)
           values (:c, :t, :s, :y, :q, :lp, :sp) returning id"""),
        {"c": client_id, "t": body.ticker, "s": body.side, "y": body.type, "q": body.qty,
         "lp": body.limit_price, "sp": body.stop_price}).scalar()
    if body.type == "market":
        order = {"id": order_id, "client_id": client_id, "ticker": body.ticker, "side": body.side, "qty": body.qty}
        apply_fill(conn, order, price, bar_ts)
    row = conn.execute(text("select * from paper_orders where id = :id"), {"id": order_id}).mappings().one()
    conn.commit()
    return order_dict(row)


@router.post("/paper/orders/{order_id}/cancel")
def cancel_order(order_id: UUID, client_id=Depends(paper_account_id), conn=Depends(get_conn)):
    check_limits(client_id, write=True)
    _, notify_id = lock_account(conn, client_id)
    changed = conn.execute(text(
        """update paper_orders set status = 'cancelled' where id = :id and client_id = :c and status = 'open'
           returning id"""), {"id": order_id, "c": client_id}).first()
    if changed is None:
        conn.rollback()
        raise HTTPException(status_code=404, detail="order tidak ditemukan atau sudah selesai")
    notify_account(conn, notify_id)
    conn.commit()
    return {"id": str(order_id), "status": "cancelled"}
