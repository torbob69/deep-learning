import logging

from sqlalchemy import text

from worker.calendar import next_session
from worker.trading import apply_fill

logger = logging.getLogger("volty.worker")


def fill_queued_market_orders(engine):
    """Isi order market yang dibuat saat pasar tutup di harga buka bar 5 menit pertama sesi berikutnya.
    Bar sebelum sesi itu tidak pernah dipakai, dan kalau bar pertama belum tersimpan order tetap menunggu."""
    with engine.connect() as conn:
        orders = conn.execute(text(
            """select id, client_id, ticker, side, qty, created_at from paper_orders
               where status = 'open' and type = 'market' and queued order by created_at""")).mappings().all()
    fills = 0
    for order in orders:
        try:
            session_open, session_close = next_session(order["created_at"])
            with engine.begin() as conn:
                bar = conn.execute(text(
                    """select ts, open from prices_intraday
                       where ticker = :t and ts >= :start and ts < :end order by ts limit 1"""),
                    {"t": order["ticker"], "start": session_open, "end": session_close}).first()
                if bar is not None and apply_fill(conn, order, bar[1], bar[0]) == "filled":
                    fills += 1
        except Exception:
            logger.exception("queued order %s skipped", order["id"])
    return fills
