from sqlalchemy import text

from ml.chronos import CONFIG

LIVE_HOURS = 8
NEWS_LIMIT = 300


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
    row = conn.execute(text("select ticker, name, sector from stocks where ticker = :ticker"),
                       {"ticker": ticker}).first()
    if row is None:
        return None
    return {"ticker": row[0], "name": row[1], "sector": row[2]}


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
