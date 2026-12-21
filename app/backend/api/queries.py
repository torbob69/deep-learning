import json

from sqlalchemy import text

from ml.chronos import CONFIG

LIVE_HOURS = 8
NEWS_LIMIT = 1500


def stock_exists(conn, ticker):
    row = conn.execute(text("select 1 from stocks where ticker = :ticker"), {"ticker": ticker}).first()
    return row is not None


def list_stocks(conn):
    rows = conn.execute(text(
        "select ticker, name, sector from stocks where is_active order by ticker")).all()
    return [{"ticker": r[0], "name": r[1], "sector": r[2]} for r in rows]


def last_fetch_time(conn):
    return conn.execute(text(
        "select max(finished_at) from pipeline_runs where job = 'fetch_news' and status = 'ok'")).scalar()


def last_price_time(conn):
    return conn.execute(text(
        "select max(finished_at) from pipeline_runs where job = 'fetch_prices' and status = 'ok'")).scalar()


def live_quotes(conn, ticker=None):
    """Bar terakhir per saham dan close harian terakhir sebelum sesinya, dalam satu query."""
    sql = """
        with last_bar as (
            select distinct on (ticker) ticker, ts, close,
                   cast(ts at time zone 'America/New_York' as date) as session_day
            from prices_intraday
            {where}
            order by ticker, ts desc)
        select b.ticker, b.ts, b.close, b.session_day, p.day, p.close
        from last_bar b
        join stocks s on s.ticker = b.ticker and {listed}
        left join lateral (select day, close from prices_daily
                           where ticker = b.ticker and day < b.session_day
                           order by day desc limit 1) p on true
        order by b.ticker
    """
    params = {}
    # the list of all quotes is the core stocks only; one ticker may also be an extended one
    where = "where ticker in (select ticker from stocks where is_active)"
    listed = "s.is_active"
    if ticker is not None:
        where = "where ticker = :ticker"
        listed = "true"
        params["ticker"] = ticker
    return conn.execute(text(sql.format(where=where, listed=listed)), params).all()


def last_bar_time(conn, ticker):
    return conn.execute(text("select max(ts) from prices_intraday where ticker = :ticker"),
                        {"ticker": ticker}).scalar()


def intraday_rows(conn, ticker, start, limit):
    return conn.execute(text("""
        select ts, open, high, low, close, volume from prices_intraday
        where ticker = :ticker and ts >= :start order by ts limit :limit
    """), {"ticker": ticker, "start": start, "limit": limit}).all()


def current_news_day(conn, now):
    return conn.execute(text(
        "select max(sentiment_day) from headlines where published_at <= :now"), {"now": now}).scalar()


def news_rows(conn, day, sector, ticker):
    sql = """
        select h.id, h.title, h.url, h.source, h.published_at, hs.ticker,
               s.label, s.score, s.confidence
        from headlines h
        join headline_stocks hs on hs.headline_id = h.id and hs.is_relevant
        join stocks st on st.ticker = hs.ticker
        join headline_scores s on s.headline_id = h.id
        where h.sentiment_day = :day and not h.is_duplicate
    """
    params = {"day": day, "limit": NEWS_LIMIT}
    if sector is not None:
        sql += " and st.sector = :sector"
        params["sector"] = sector
    if ticker is not None:
        sql += " and hs.ticker = :ticker"
        params["ticker"] = ticker
    sql += " order by h.published_at desc, h.id desc, hs.ticker limit :limit"
    return conn.execute(text(sql), params).all()


def like_pattern(q):
    escaped = q.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
    return "%" + escaped + "%"


SEARCH_MATCH = """
    from headlines h
    join headline_stocks hs on hs.headline_id = h.id and hs.is_relevant
    join stocks st on st.ticker = hs.ticker
    join headline_scores s on s.headline_id = h.id
    where not h.is_duplicate
      and (h.title ilike :pattern escape '\\'
           or upper(st.ticker) = upper(:q)
           or st.name ilike :pattern escape '\\')
"""


def search_news(conn, q, limit, offset):
    """Seluruh database, bukan satu hari. Mengembalikan (jumlah berita unik, baris berita satu halaman)."""
    params = {"q": q, "pattern": like_pattern(q), "limit": limit, "offset": offset}
    total = conn.execute(text("select count(distinct h.id) " + SEARCH_MATCH), params).scalar()
    rows = conn.execute(text("""
        with page as (
            select h.id, h.published_at
            """ + SEARCH_MATCH + """
            group by h.id, h.published_at
            order by h.published_at desc, h.id desc
            limit :limit offset :offset)
        select h.id, h.title, h.url, h.source, h.published_at, hs2.ticker,
               s.label, s.score, s.confidence, h.sentiment_day
        from page p
        join headlines h on h.id = p.id
        join headline_stocks hs2 on hs2.headline_id = h.id and hs2.is_relevant
        join headline_scores s on s.headline_id = h.id
        order by p.published_at desc, p.id desc, hs2.ticker
    """), params).all()
    return total, rows


def news_days(conn):
    return conn.execute(text("""
        select h.sentiment_day, count(distinct h.id)
        from headlines h
        join headline_stocks hs on hs.headline_id = h.id and hs.is_relevant
        join stocks st on st.ticker = hs.ticker
        join headline_scores s on s.headline_id = h.id
        where not h.is_duplicate
        group by h.sentiment_day
        order by h.sentiment_day desc
    """)).all()


def live_rows(conn, since):
    return conn.execute(text("""
        select hs.ticker, s.score, s.confidence
        from headlines h
        join headline_stocks hs on hs.headline_id = h.id and hs.is_relevant
        join headline_scores s on s.headline_id = h.id
        where h.published_at >= :since and not h.is_duplicate
    """), {"since": since}).all()


def active_tickers(conn):
    rows = conn.execute(text("select ticker from stocks where is_active order by ticker")).all()
    return [r[0] for r in rows]


def latest_sentiment_day(conn):
    return conn.execute(text("select max(day) from sentiment_daily")).scalar()


def sector_rows(conn, day):
    return conn.execute(text("""
        select st.sector, st.ticker, sd.s, sd.n
        from stocks st
        join sentiment_daily sd on sd.ticker = st.ticker and sd.day = :day
        where st.is_active
        order by st.sector, st.ticker
    """), {"day": day}).all()


def stock_info(conn, ticker):
    row = conn.execute(text("select ticker, name, sector, kind, extended from stocks where ticker = :ticker"),
                       {"ticker": ticker}).first()
    if row is None:
        return None
    return {"ticker": row[0], "name": row[1], "sector": row[2], "kind": row[3],
            "tier": "extended" if row[4] else "core"}


def price_rows(conn, ticker, start, end):
    return conn.execute(text("""
        select day, open, high, low, close, volume from prices_daily
        where ticker = :ticker and day >= :start and day <= :end order by day
    """), {"ticker": ticker, "start": start, "end": end}).all()


def last_prices(conn, ticker, count):
    return conn.execute(text(
        "select day, close from prices_daily where ticker = :ticker order by day desc limit :count"),
        {"ticker": ticker, "count": count}).all()


def sentiment_rows(conn, ticker, days):
    rows = conn.execute(text(
        "select day, s, n from sentiment_daily where ticker = :ticker order by day desc limit :days"),
        {"ticker": ticker, "days": days}).all()
    return list(reversed(rows))


def latest_sentiment(conn, ticker):
    return conn.execute(text(
        "select day, s, n from sentiment_daily where ticker = :ticker order by day desc limit 1"),
        {"ticker": ticker}).first()


def day_scores(conn, ticker, day):
    rows = conn.execute(text("""
        select s.score, s.confidence
        from headlines h
        join headline_stocks hs on hs.headline_id = h.id and hs.is_relevant and hs.ticker = :ticker
        join headline_scores s on s.headline_id = h.id
        where h.sentiment_day = :day and not h.is_duplicate
    """), {"ticker": ticker, "day": day}).all()
    return [(r[0], r[1]) for r in rows]


def latest_as_of_day(conn, ticker):
    return conn.execute(text(
        "select max(as_of_day) from vol_forecasts where ticker = :ticker and config = :config"),
        {"ticker": ticker, "config": CONFIG}).scalar()


def forecast_q50(conn, ticker, as_of_day, max_h):
    rows = conn.execute(text("""
        select h, q50 from vol_forecasts
        where ticker = :ticker and as_of_day = :as_of_day and config = :config and h <= :max_h
        order by h
    """), {"ticker": ticker, "as_of_day": as_of_day, "config": CONFIG, "max_h": max_h}).all()
    return {r[0]: r[1] for r in rows}


def kappa_fits(conn):
    rows = conn.execute(text("select valid_from, kappa from kappa_fits order by valid_from")).all()
    return [(r[0], r[1]) for r in rows]


def close_before(conn, ticker, day):
    return conn.execute(text(
        "select day, close from prices_daily where ticker = :ticker and day < :day order by day desc limit 1"),
        {"ticker": ticker, "day": day}).first()


def sigma_rows(conn, ticker, start, end):
    return conn.execute(text(
        "select day, sigma from vol_daily where ticker = :ticker and day between :start and :end order by day"),
        {"ticker": ticker, "start": start, "end": end}).all()


def sigma_history(conn, ticker, before_day, count=252):
    rows = conn.execute(text(
        "select sigma from vol_daily where ticker = :ticker and day < :day order by day desc limit :count"),
        {"ticker": ticker, "day": before_day, "count": count}).all()
    return [r[0] for r in rows]


def headline_score_label(conn, headline_id):
    row = conn.execute(text("select label from headline_scores where headline_id = :id"),
                       {"id": headline_id}).first()
    if row is None:
        return None
    return row[0]


def insert_feedback(conn, headline_id, model_label, user_label, client_id):
    row = conn.execute(text("""
        insert into label_feedback (headline_id, model_label, user_label, client_id)
        values (:headline_id, :model_label, :user_label, :client_id) returning id
    """), {"headline_id": headline_id, "model_label": model_label, "user_label": user_label,
           "client_id": client_id}).first()
    conn.commit()
    return row[0]


def history_rows(conn, ticker, before_day, count):
    rows = conn.execute(text("""
        select p.day, p.close, v.sigma from prices_daily p
        join vol_daily v on v.ticker = p.ticker and v.day = p.day
        where p.ticker = :ticker and p.day < :day order by p.day desc limit :count
    """), {"ticker": ticker, "day": before_day, "count": count}).all()
    return list(reversed(rows))


def count_queued_jobs(conn):
    return conn.execute(text("select count(*) from sim_jobs where status = 'queued'")).scalar()


def insert_sim_job(conn, client_id, job_type, params):
    job_id = conn.execute(text("""
        insert into sim_jobs (client_id, type, params)
        values (:client_id, :type, cast(:params as jsonb)) returning id
    """), {"client_id": client_id, "type": job_type, "params": json.dumps(params)}).scalar()
    conn.execute(text("select pg_notify('job_created', :id)"), {"id": str(job_id)})
    conn.commit()
    return str(job_id)


def get_sim_job(conn, job_id):
    return conn.execute(text("select status, progress, result, error from sim_jobs where id = :id"),
                        {"id": job_id}).first()


def last_event_id(conn):
    return conn.execute(text("select coalesce(max(id), 0) from events")).scalar()


def event_by_id(conn, event_id):
    row = conn.execute(text("select id, type, payload from events where id = :id"), {"id": event_id}).first()
    if row is None:
        return None
    return {"id": row[0], "type": row[1], "data": row[2]}


def events_since(conn, after_id, types, job_ids, limit):
    """Paling banyak `limit` event terbaru, urut naik."""
    rows = conn.execute(text("""
        select id, type, payload from events
        where id > :after_id
          and (type = any(cast(:types as text[])) or payload->>'job_id' = any(cast(:job_ids as text[])))
        order by id desc limit :limit
    """), {"after_id": after_id, "types": types, "job_ids": job_ids, "limit": limit}).all()
    events = []
    for row in reversed(rows):
        events.append({"id": row[0], "type": row[1], "data": row[2]})
    return events


def session_volumes(conn):
    """IEX shares traded in each stock's latest session with bars."""
    rows = conn.execute(text("""
        with recent as (
            select ticker, volume, cast(ts at time zone 'America/New_York' as date) as day
            from prices_intraday
            where ts >= now() - interval '5 days' and ticker in (select ticker from stocks where is_active)),
        last as (select ticker, max(day) as day from recent group by ticker)
        select r.ticker, sum(r.volume) from recent r
        join last l on l.ticker = r.ticker and l.day = r.day
        group by r.ticker
    """)).all()
    return {ticker: int(volume) for ticker, volume in rows}


def latest_quote(conn, ticker):
    return conn.execute(text(
        "select bid, bid_size, ask, ask_size, ts from quotes_latest where ticker = :ticker"),
        {"ticker": ticker}).first()


def action_rows(conn, ticker, since):
    return conn.execute(text("""
        select kind, ex_date, pay_date, amount, special, new_rate, old_rate from corporate_actions
        where ticker = :ticker and ex_date >= :since order by ex_date
    """), {"ticker": ticker, "since": since}).all()


def upcoming_actions(conn, start, end, limit):
    return conn.execute(text("""
        select a.ticker, a.kind, a.ex_date, a.pay_date, a.amount, a.special, a.new_rate, a.old_rate
        from corporate_actions a join stocks s on s.ticker = a.ticker and s.is_active
        where a.ex_date >= :start and a.ex_date <= :end
        order by a.ex_date, a.ticker limit :limit
    """), {"start": start, "end": end, "limit": limit}).all()


def paper_account_start(conn, client_id):
    return conn.execute(text(
        "select created_at, initial_cash from paper_accounts where client_id = :c"), {"c": client_id}).first()


def paper_trade_rows(conn, client_id, limit):
    return conn.execute(text("""
        select bar_ts, ticker, side, qty, price from paper_trades
        where client_id = :c order by bar_ts, id limit :limit
    """), {"c": client_id, "limit": limit}).all()


def daily_closes(conn, tickers, since):
    return conn.execute(text("""
        select ticker, day, close from prices_daily
        where ticker = any(:t) and day >= :since order by ticker, day
    """), {"t": list(tickers), "since": since}).all()


def browse_rows(conn, q, kind, tickers, limit, offset):
    """Core and extended stocks with the latest daily close and the change against the one before."""
    order = "s.ticker"
    params = {"kind": kind, "tickers": tickers, "limit": limit, "offset": offset, "q": q, "pattern": None}
    if q is not None:
        params["pattern"] = like_pattern(q)
        params["prefix"] = like_pattern(q)[1:-1] + "%"
        order = "(upper(s.ticker) = upper(:q)) desc, (s.ticker ilike :prefix escape '\') desc, s.ticker"
    return conn.execute(text(f"""
        select s.ticker, s.name, s.sector, s.kind, s.extended, p.day, p.close, prev.close, count(*) over()
        from stocks s
        left join lateral (select day, close from prices_daily where ticker = s.ticker
                           order by day desc limit 1) p on true
        left join lateral (select close from prices_daily where ticker = s.ticker and day < p.day
                           order by day desc limit 1) prev on true
        where (s.is_active or s.extended)
          and (cast(:kind as text) is null or s.kind = :kind)
          and (cast(:q as text) is null or s.ticker ilike :pattern escape '\' or s.name ilike :pattern escape '\')
          and (cast(:tickers as text[]) is null or s.ticker = any(:tickers))
        order by {order}
        limit :limit offset :offset
    """), params).all()
