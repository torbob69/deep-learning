import json
import logging
import secrets
from decimal import Decimal

from sqlalchemy import text

logger = logging.getLogger("volty.worker")

START_CASH = Decimal("100000")
MAX_OPEN_ORDERS = 20


def trigger_price(order, bar):
    """Harga isi sebuah order pada satu bar (ts, open, high, low), atau None kalau belum tersentuh.
    Tanpa slippage; kalau bar dibuka melewati harga order (gap), isi di harga buka."""
    _, open_, high, low = bar
    if order["type"] == "limit":
        price = order["limit_price"]
        if order["side"] == "buy" and low <= price:
            return min(price, open_)
        if order["side"] == "sell" and high >= price:
            return max(price, open_)
    if order["type"] == "stop":
        price = order["stop_price"]
        if order["side"] == "sell" and low <= price:
            return min(price, open_)
        if order["side"] == "buy" and high >= price:
            return max(price, open_)
    return None


def first_fill(order, bars):
    for bar in bars:
        price = trigger_price(order, bar)
        if price is not None:
            return bar[0], price
    return None


def ensure_account(conn, client_id):
    conn.execute(text(
        """insert into paper_accounts (client_id, cash, initial_cash, notify_id)
           values (:c, :cash, :cash, :notify) on conflict do nothing"""),
        {"c": client_id, "cash": START_CASH, "notify": secrets.token_hex(16)})


def lock_account(conn, client_id, create=True):
    if create:
        ensure_account(conn, client_id)
    return conn.execute(text(
        "select cash, notify_id from paper_accounts where client_id = :c for update"), {"c": client_id}).first()


def notify_account(conn, notify_id):
    # the payload is only a random token: account data never travels over the public topic
    event_id = conn.execute(text(
        "insert into events (type, payload) values ('account.updated', cast(:p as jsonb)) returning id"),
        {"p": json.dumps({"account": notify_id})}).scalar()
    conn.execute(text("select pg_notify('events', :id)"), {"id": str(event_id)})


def reject(conn, order, notify_id, reason):
    conn.execute(text("update paper_orders set status = 'rejected', reason = :r where id = :id"),
                 {"r": reason, "id": order["id"]})
    notify_account(conn, notify_id)
    return "rejected"


def apply_fill(conn, order, price, bar_ts):
    """Isi satu order di [price]. Mengunci akun, jadi isi dari api dan worker saling bergantian."""
    locked = lock_account(conn, order["client_id"], create=False)
    if locked is None:
        return None
    cash, notify_id = locked
    status = conn.execute(text("select status from paper_orders where id = :id for update"),
                          {"id": order["id"]}).scalar()
    if status != "open":
        return None
    position = conn.execute(text(
        "select qty, avg_cost from paper_positions where client_id = :c and ticker = :t for update"),
        {"c": order["client_id"], "t": order["ticker"]}).first()
    held, avg_cost = (position[0], position[1]) if position else (0, Decimal(0))
    qty = order["qty"]
    value = price * qty
    realized = None
    if order["side"] == "buy":
        if value > cash:
            return reject(conn, order, notify_id, "not enough cash")
        new_qty = held + qty
        new_avg = (held * avg_cost + value) / new_qty
        conn.execute(text(
            """insert into paper_positions (client_id, ticker, qty, avg_cost) values (:c, :t, :q, :a)
               on conflict (client_id, ticker) do update set qty = excluded.qty, avg_cost = excluded.avg_cost"""),
            {"c": order["client_id"], "t": order["ticker"], "q": new_qty, "a": new_avg})
        cash -= value
    else:
        if qty > held:
            return reject(conn, order, notify_id, "not enough shares")
        realized = (price - avg_cost) * qty
        if held == qty:
            conn.execute(text("delete from paper_positions where client_id = :c and ticker = :t"),
                         {"c": order["client_id"], "t": order["ticker"]})
        else:
            conn.execute(text("update paper_positions set qty = :q where client_id = :c and ticker = :t"),
                         {"q": held - qty, "c": order["client_id"], "t": order["ticker"]})
        cash += value
    conn.execute(text("update paper_accounts set cash = :cash where client_id = :c"),
                 {"cash": cash, "c": order["client_id"]})
    conn.execute(text(
        """update paper_orders set status = 'filled', fill_price = :p, fill_bar_ts = :ts, filled_at = now()
           where id = :id"""), {"p": price, "ts": bar_ts, "id": order["id"]})
    conn.execute(text(
        """insert into paper_trades (client_id, order_id, ticker, side, qty, price, bar_ts, realized_pnl)
           values (:c, :id, :t, :s, :q, :p, :ts, :r)"""),
        {"c": order["client_id"], "id": order["id"], "t": order["ticker"], "s": order["side"], "q": qty,
         "p": price, "ts": bar_ts, "r": realized})
    notify_account(conn, notify_id)
    return "filled"


def match_orders(engine):
    """Cocokkan semua order limit/stop yang menunggu dengan bar yang tersimpan sejak order dibuat.
    Memakai tabel (bukan hanya bar poll terakhir), jadi bar yang terlewat saat worker mati ikut terhitung."""
    with engine.connect() as conn:
        orders = conn.execute(text(
            """select id, client_id, ticker, side, type, qty, limit_price, stop_price, created_at
               from paper_orders where status = 'open' and type <> 'market' order by created_at""")).mappings().all()
    fills = 0
    for order in orders:
        # one transaction per order: its account lock is released right away, and one bad order
        # (rolled back on its own) must not stop everyone else's stop-losses
        try:
            with engine.begin() as conn:
                # a bar that started after the order was placed lies wholly after it
                bars = conn.execute(text(
                    """select ts, open, high, low from prices_intraday
                       where ticker = :t and ts >= :since order by ts"""),
                    {"t": order["ticker"], "since": order["created_at"]}).all()
                found = first_fill(order, bars)
                if found is not None and apply_fill(conn, order, found[1], found[0]) == "filled":
                    fills += 1
        except Exception:
            logger.exception("order %s skipped", order["id"])
    return fills
