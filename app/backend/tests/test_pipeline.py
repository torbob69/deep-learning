import importlib
import os
from datetime import date, datetime, timezone
from zoneinfo import ZoneInfo

import pytest
from sqlalchemy import create_engine, text

from core.sentiment_day import sentiment_day
from ml.chronos import CONFIG
from worker.calendar import trading_days

TEST_DATABASE_URL = os.environ.get("TEST_DATABASE_URL")
needs_db = pytest.mark.skipif(not TEST_DATABASE_URL, reason="TEST_DATABASE_URL tidak diisi")

TABLES = ("headline_scores, headline_stocks, headlines, sentiment_daily, vol_daily, "
          "vol_forecasts, kappa_fits, pipeline_runs, events, stocks")


def article(source_id, title, symbols, published_at, summary=""):
    return {"provider": "alpaca", "source_id": source_id, "url": f"https://example.com/{source_id}",
            "title": title, "summary": summary, "source": "fiscal.ai",
            "published_at": published_at, "symbols": symbols}


def fake_scores(texts):
    return [{"p_neg": 0.1, "p_neu": 0.2, "p_pos": 0.7, "score": 0.6, "label": "positive",
             "confidence": 0.7} for _ in texts]


@pytest.fixture
def db(monkeypatch):
    engine = create_engine(TEST_DATABASE_URL)
    for name in ("db.session", "worker.news", "worker.sentiment_daily", "worker.kappa", "worker.daily"):
        monkeypatch.setattr(importlib.import_module(name), "engine", engine)
    news = importlib.import_module("worker.news")
    monkeypatch.setattr(news, "score_texts", fake_scores)
    monkeypatch.setattr(news, "model_version", lambda: "test-model")
    with engine.begin() as conn:
        conn.execute(text(f"truncate {TABLES} cascade"))
    yield engine
    with engine.begin() as conn:
        conn.execute(text(f"truncate {TABLES} cascade"))
    engine.dispose()


def seed_stocks(engine, extra=0):
    rows = [("AAPL", ["Apple"]), ("MSFT", ["Microsoft"])]
    for i in range(extra):
        rows.append((f"ZZ{i:02d}", [f"Zeta{i:02d} Corp"]))
    with engine.begin() as conn:
        for ticker, aliases in rows:
            conn.execute(text("insert into stocks (ticker, name, sector, aliases) values (:t, :t, 'Tech', :a)"),
                         {"t": ticker, "a": aliases})


def count(engine, sql):
    with engine.connect() as conn:
        return conn.execute(text(sql)).scalar()


def test_wednesday_0900_new_york_goes_to_thursday():
    days = trading_days(date(2026, 11, 25), date(2026, 12, 15))
    published = datetime(2026, 12, 2, 9, 0, tzinfo=ZoneInfo("America/New_York"))
    assert sentiment_day(published.astimezone(timezone.utc), days) == date(2026, 12, 3)
    before = datetime(2026, 12, 2, 8, 59, tzinfo=ZoneInfo("America/New_York"))
    assert sentiment_day(before.astimezone(timezone.utc), days) == date(2026, 12, 2)


@needs_db
def test_store_articles_is_idempotent(db):
    from worker.news import store_articles

    seed_stocks(db)
    published = datetime(2026, 12, 2, 15, 0, tzinfo=timezone.utc)
    articles = [article("1", "Apple unveils new chip", ["AAPL"], published),
                article("2", "Microsoft raises dividend", ["MSFT"], published)]
    new_first, _ = store_articles(articles)
    rows_after_first = count(db, "select count(*) from headlines")
    links_after_first = count(db, "select count(*) from headline_stocks")
    new_second, _ = store_articles(articles)
    assert (new_first, new_second) == (2, 0)
    assert count(db, "select count(*) from headlines") == rows_after_first == 2
    assert count(db, "select count(*) from headline_stocks") == links_after_first


@needs_db
def test_articles_sharing_a_url_are_both_stored(db):
    from worker.news import store_articles

    seed_stocks(db)
    published = datetime(2026, 12, 2, 15, 0, tzinfo=timezone.utc)
    first = article("1", "Apple unveils new chip", ["AAPL"], published)
    second = article("2", "Microsoft raises dividend", ["MSFT"], published)
    second["url"] = first["url"]
    new_count, _ = store_articles([first, second])
    assert new_count == 2
    assert count(db, "select count(*) from headlines") == 2


@needs_db
def test_wednesday_article_is_stored_with_thursday_sentiment_day(db):
    from worker.news import store_articles

    seed_stocks(db)
    published = datetime(2026, 12, 2, 14, 0, tzinfo=timezone.utc)
    store_articles([article("1", "Apple unveils new chip", ["AAPL"], published)])
    assert count(db, "select sentiment_day from headlines") == date(2026, 12, 3)


@needs_db
def test_article_without_alias_is_not_relevant(db):
    from worker.news import store_articles

    seed_stocks(db)
    published = datetime(2026, 12, 2, 15, 0, tzinfo=timezone.utc)
    store_articles([article("1", "Markets drift sideways on thin volume", ["AAPL"], published)])
    assert count(db, "select count(*) from headline_stocks where is_relevant") == 0
    assert count(db, "select count(*) from headline_stocks where ticker = 'AAPL' and not is_relevant") == 1


@needs_db
def test_headline_with_two_companies_gets_two_links(db):
    from worker.news import store_articles

    seed_stocks(db)
    published = datetime(2026, 12, 2, 15, 0, tzinfo=timezone.utc)
    store_articles([article("1", "Apple and Microsoft team up on AI", ["AAPL", "MSFT"], published)])
    assert count(db, "select count(*) from headline_stocks where is_relevant") == 2


@needs_db
def test_sentiment_daily_has_one_row_per_active_stock(db):
    from worker.news import score_new_headlines, store_articles
    from worker.sentiment_daily import close_sentiment_day

    seed_stocks(db, extra=48)
    published = datetime(2026, 12, 2, 15, 0, tzinfo=timezone.utc)
    store_articles([article("1", "Apple unveils new chip", ["AAPL"], published),
                    article("2", "Zeta07 Corp beats estimates", ["ZZ07"], published)])
    assert score_new_headlines() == 2
    assert close_sentiment_day(date(2026, 12, 3)) == 50
    assert close_sentiment_day(date(2026, 12, 3)) == 50
    assert count(db, "select count(*) from sentiment_daily where day = '2026-12-03'") == 50
    assert count(db, "select count(*) from sentiment_daily where n = 0 and s = 0") == 48
    assert count(db, "select n from sentiment_daily where ticker = 'AAPL'") == 1
    assert count(db, "select s from sentiment_daily where ticker = 'ZZ07'") == pytest.approx(0.6)


def seed_kappa_inputs(engine, calendar, first, last, sigma=2.0, q50=1.0):
    with engine.begin() as conn:
        conn.execute(text("insert into stocks (ticker, name, sector) values ('AAPL', 'Apple', 'Tech')"))
        for target in calendar[first:last]:
            conn.execute(text("insert into vol_daily (ticker, day, sigma) values ('AAPL', :d, :s)"),
                         {"d": target, "s": sigma})
            conn.execute(text(
                """insert into vol_forecasts (ticker, as_of_day, h, q10, q50, q90, config)
                   values ('AAPL', :d, 1, :q, :q, :q, :c)"""), {"d": target, "q": q50, "c": CONFIG})


@needs_db
def test_fit_week_skips_with_fewer_than_20_target_days(db):
    from worker.kappa import fit_week

    calendar = trading_days(date(2026, 1, 1), date(2026, 8, 31))
    index = 120
    seed_kappa_inputs(db, calendar, index - 19, index)
    assert fit_week(calendar[index], calendar) is None
    assert count(db, "select count(*) from kappa_fits") == 0


@needs_db
def test_fit_week_ignores_forecasts_whose_target_is_not_in_the_past(db):
    from worker.kappa import fit_week

    calendar = trading_days(date(2026, 1, 1), date(2026, 8, 31))
    index = 120
    seed_kappa_inputs(db, calendar, index - 25, index)
    with db.begin() as conn:
        for as_of_index, h in ((index - 1, 2), (index - 2, 3), (index - 3, 5)):
            conn.execute(text(
                """insert into vol_forecasts (ticker, as_of_day, h, q10, q50, q90, config)
                   values ('AAPL', :d, :h, 100, 100, 100, :c)"""),
                {"d": calendar[as_of_index], "h": h, "c": CONFIG})
        conn.execute(text("insert into vol_daily (ticker, day, sigma) values ('AAPL', :d, 2)"),
                     {"d": calendar[index]})
    kappa = fit_week(calendar[index], calendar)
    assert kappa == pytest.approx(2.0)
    assert count(db, "select n_obs from kappa_fits") == 25
    assert count(db, "select valid_from from kappa_fits") == calendar[index]


@needs_db
def test_missing_forecast_days_returns_both_missing_days_in_order(db):
    from worker.daily import missing_forecast_days

    with db.begin() as conn:
        conn.execute(text("insert into stocks (ticker, name, sector) values ('AAPL', 'Apple', 'Tech')"))
        conn.execute(text(
            """insert into vol_forecasts (ticker, as_of_day, h, q10, q50, q90, config)
               values ('AAPL', '2026-03-02', 1, 1, 1, 1, :c)"""), {"c": CONFIG})
    now = datetime(2026, 3, 4, 12, 0, tzinfo=ZoneInfo("America/New_York"))
    pending, _ = missing_forecast_days(now)
    assert pending == [date(2026, 3, 3), date(2026, 3, 4)]


def test_day_not_closed_before_0900_new_york():
    from datetime import date, datetime, timezone

    from worker.calendar import closed_trading_days

    start = date(2026, 3, 2)
    before = datetime(2026, 3, 4, 13, 59, tzinfo=timezone.utc)  # 08:59 New York
    after = datetime(2026, 3, 4, 14, 0, tzinfo=timezone.utc)
    assert closed_trading_days(start, before)[-1] == date(2026, 3, 3)
    assert closed_trading_days(start, after)[-1] == date(2026, 3, 4)


def test_finnhub_token_not_in_url(monkeypatch):
    from datetime import date

    from worker import news_sources

    seen = {}

    def fake_get_json(url, params, headers=None):
        seen.update(url=url, params=params, headers=headers)
        return []

    monkeypatch.setenv("FINNHUB_API_KEY", "rahasia123")
    monkeypatch.setattr(news_sources, "get_json", fake_get_json)
    monkeypatch.setattr(news_sources, "FINNHUB_PAUSE", 0)
    news_sources.fetch_finnhub_window("NVDA", date(2026, 3, 2), date(2026, 3, 3))
    assert "rahasia123" not in seen["url"] + str(seen["params"])
    assert seen["headers"] == {"X-Finnhub-Token": "rahasia123"}
