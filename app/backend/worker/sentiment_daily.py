from datetime import date

from sqlalchemy import text

from core.aggregation import daily_summary
from db.session import engine

DAY_ROWS = text(
    """
    select hs.ticker, s.score, s.confidence
    from headlines h
    join headline_stocks hs on hs.headline_id = h.id and hs.is_relevant
    join headline_scores s on s.headline_id = h.id
    where h.sentiment_day = :day and not h.is_duplicate
    """
)

UPSERT = text(
    """
    insert into sentiment_daily (ticker, day, s, n) values (:ticker, :day, :s, :n)
    on conflict (ticker, day) do update set s = excluded.s, n = excluded.n
    """
)


def close_sentiment_day(day):
    with engine.connect() as conn:
        tickers = [r[0] for r in conn.execute(text("select ticker from stocks where is_active"))]
        rows = conn.execute(DAY_ROWS, {"day": day}).all()
    scores = {ticker: [] for ticker in tickers}
    for ticker, score, confidence in rows:
        if ticker in scores:
            scores[ticker].append((score, confidence))
    params = []
    for ticker, pairs in scores.items():
        s, n = daily_summary(pairs)
        params.append({"ticker": ticker, "day": day, "s": s, "n": n})
    with engine.begin() as conn:
        conn.execute(UPSERT, params)
    return len(params)


if __name__ == "__main__":
    import sys

    print("rows:", close_sentiment_day(date.fromisoformat(sys.argv[1])))
