import json
from datetime import datetime, timedelta, timezone

from sqlalchemy import text

from core.cleaning import alias_regex, normalize_title, relevant_tickers
from core.sentiment_day import sentiment_day
from db.session import engine
from ml.sentiment import model_version, score_texts
from worker.calendar import trading_days
from worker.news_sources import fetch_alpaca, fetch_finnhub

INSERT_HEADLINE = text(
    """
    insert into headlines (provider, source_id, url, title, title_norm, summary, source,
                           published_at, sentiment_day)
    values (:provider, :source_id, :url, :title, :title_norm, :summary, :source,
            :published_at, :sentiment_day)
    on conflict do nothing
    returning id
    """
)

INSERT_LINK = text(
    """
    insert into headline_stocks (headline_id, ticker, is_relevant)
    values (:headline_id, :ticker, :is_relevant) on conflict do nothing
    """
)

MARK_DUPLICATES = text(
    """
    update headlines h set is_duplicate = exists (
        select 1 from headlines o
        where o.title_norm = h.title_norm and o.id <> h.id
          and (o.published_at, o.id) < (h.published_at, h.id)
          and h.published_at - o.published_at < interval '48 hours')
    where h.title_norm = any(:norms)
    """
)

UNSCORED = text(
    """
    select h.id, h.title from headlines h
    left join headline_scores s on s.headline_id = h.id
    where s.headline_id is null
    """
)

INSERT_SCORE = text(
    """
    insert into headline_scores (headline_id, p_neg, p_neu, p_pos, score, label, confidence, model_version)
    values (:headline_id, :p_neg, :p_neu, :p_pos, :score, :label, :confidence, :model_version)
    on conflict (headline_id) do update set p_neg = excluded.p_neg, p_neu = excluded.p_neu,
        p_pos = excluded.p_pos, score = excluded.score, label = excluded.label,
        confidence = excluded.confidence, model_version = excluded.model_version, scored_at = now()
    """
)


def load_regexes(conn):
    regexes = {}
    for ticker, aliases in conn.execute(text("select ticker, aliases from stocks where is_active")):
        regexes[ticker] = alias_regex(ticker, aliases)
    return regexes


def store_articles(articles):
    if not articles:
        return 0, set()
    first = min(a["published_at"] for a in articles).date() - timedelta(days=7)
    last = max(a["published_at"] for a in articles).date() + timedelta(days=14)
    days = trading_days(first, last)
    new_count = 0
    norms = set()
    touched = set()
    with engine.begin() as conn:
        regexes = load_regexes(conn)
        for article in articles:
            title_norm = normalize_title(article["title"])
            norms.add(title_norm)
            headline_id = conn.execute(INSERT_HEADLINE, {
                "provider": article["provider"], "source_id": article["source_id"],
                "url": article["url"], "title": article["title"], "title_norm": title_norm,
                "summary": article["summary"], "source": article["source"],
                "published_at": article["published_at"],
                "sentiment_day": sentiment_day(article["published_at"], days)}).scalar()
            if headline_id is None:
                continue
            new_count += 1
            relevant = relevant_tickers(article["title"], article["summary"], regexes)
            for ticker in relevant:
                conn.execute(INSERT_LINK, {"headline_id": headline_id, "ticker": ticker, "is_relevant": True})
                touched.add(ticker)
            for ticker in article["symbols"]:
                if ticker in regexes and ticker not in relevant:
                    conn.execute(INSERT_LINK, {"headline_id": headline_id, "ticker": ticker, "is_relevant": False})
        conn.execute(MARK_DUPLICATES, {"norms": list(norms)})
    return new_count, touched


def score_new_headlines():
    with engine.connect() as conn:
        rows = conn.execute(UNSCORED).all()
    if not rows:
        return 0
    results = score_texts([title for _, title in rows])
    version = model_version()
    params = []
    for (headline_id, _), result in zip(rows, results):
        params.append({"headline_id": headline_id, "model_version": version, **result})
    with engine.begin() as conn:
        conn.execute(INSERT_SCORE, params)
    return len(rows)


def write_event(conn, event_type, payload):
    event_id = conn.execute(text("insert into events (type, payload) values (:t, cast(:p as jsonb)) returning id"),
                            {"t": event_type, "p": json.dumps(payload)}).scalar()
    conn.execute(text("select pg_notify('events', :id)"), {"id": str(event_id)})


def last_fetch_time():
    with engine.connect() as conn:
        value = conn.execute(text(
            "select max(started_at) from pipeline_runs where job = 'fetch_news' and status = 'ok'")).scalar()
    return value


def run_fetch_news(tickers=None, start=None, end=None, provider="alpaca", job="fetch_news"):
    started = datetime.now(timezone.utc)
    with engine.connect() as conn:
        if tickers is None:
            tickers = [r[0] for r in conn.execute(text("select ticker from stocks where is_active order by 1"))]
    if start is None:
        previous = last_fetch_time()
        start = (previous - timedelta(hours=1)) if previous else started - timedelta(days=1)
    end = end or started
    try:
        if provider == "alpaca":
            articles = fetch_alpaca(tickers, start, end)
        else:
            articles = fetch_finnhub(tickers, start.date(), end.date())
        new_count, touched = store_articles(articles)
        scored = score_new_headlines()
        status, error = "ok", None
    except Exception as exc:
        new_count, touched, scored, status, error = 0, set(), 0, "failed", str(exc)[:500]
    with engine.begin() as conn:
        conn.execute(text(
            """insert into pipeline_runs (job, status, stats, error, started_at, finished_at)
               values (:job, :status, cast(:stats as jsonb), :error, :started, now())"""),
            {"job": job, "status": status, "stats": json.dumps({"provider": provider, "fetched": len(articles) if status == "ok" else 0,
                                                    "new": new_count, "scored": scored}),
             "error": error, "started": started})
        if new_count:
            write_event(conn, "news.updated", {"count": new_count, "tickers": sorted(touched)})
    if status == "failed":
        raise RuntimeError(error)
    return new_count, scored


if __name__ == "__main__":
    import sys

    provider = sys.argv[1]
    start = datetime.fromisoformat(sys.argv[2]).replace(tzinfo=timezone.utc) if len(sys.argv) > 2 else None
    end = datetime.fromisoformat(sys.argv[3]).replace(tzinfo=timezone.utc) if len(sys.argv) > 3 else None
    print("new headlines, scored:", run_fetch_news(start=start, end=end, provider=provider))
