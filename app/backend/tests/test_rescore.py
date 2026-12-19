from datetime import datetime, timezone

from sqlalchemy import text

from tests.test_pipeline import article, count, db, needs_db, seed_stocks  # noqa: F401


@needs_db
def test_rescore_updates_only_rows_with_an_old_model_version(db, monkeypatch):
    from worker import rescore
    from worker.news import score_new_headlines, store_articles

    seed_stocks(db)
    published = datetime(2026, 12, 2, 15, 0, tzinfo=timezone.utc)
    store_articles([article("1", "Apple unveils new chip", ["AAPL"], published),
                    article("2", "Microsoft raises dividend", ["MSFT"], published)])
    assert score_new_headlines() == 2
    with db.begin() as conn:
        conn.execute(text(
            "update headline_scores set model_version = 'old-model' "
            "where headline_id = (select id from headlines where source_id = '1')"))
    monkeypatch.setattr(rescore, "engine", db)
    monkeypatch.setattr(rescore, "model_version", lambda: "test-model")
    monkeypatch.setattr(rescore, "score_texts", lambda texts: [
        {"p_neg": 0.8, "p_neu": 0.1, "p_pos": 0.1, "score": -0.7, "label": "negative",
         "confidence": 0.8} for _ in texts])
    assert rescore.rescore_stale() == 1
    assert count(db, "select count(*) from headline_scores where model_version = 'test-model'") == 2
    assert count(db, "select score from headline_scores s join headlines h on h.id = s.headline_id "
                     "where h.source_id = '1'") == -0.7
    assert count(db, "select score from headline_scores s join headlines h on h.id = s.headline_id "
                     "where h.source_id = '2'") == 0.6
    assert rescore.rescore_stale() == 0
