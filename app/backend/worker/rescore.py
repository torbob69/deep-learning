from sqlalchemy import text

from db.session import engine
from ml.sentiment import model_version, score_texts
from worker.news import INSERT_SCORE
from worker.sentiment_daily import close_sentiment_day

STALE = text(
    """
    select h.id, h.title, h.sentiment_day from headlines h
    join headline_scores s on s.headline_id = h.id
    where s.model_version <> :version
    """
)


def rescore_stale():
    version = model_version()
    with engine.connect() as conn:
        rows = conn.execute(STALE, {"version": version}).all()
    if not rows:
        return 0
    results = score_texts([title for _, title, _ in rows])
    params = [{"headline_id": headline_id, "model_version": version, **result}
              for (headline_id, _, _), result in zip(rows, results)]
    with engine.begin() as conn:
        conn.execute(INSERT_SCORE, params)
    for day in sorted({day for _, _, day in rows}):
        close_sentiment_day(day)
    return len(rows)


if __name__ == "__main__":
    print("rescored:", rescore_stale())
