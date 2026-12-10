import os
from datetime import date

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text

from api import queries
from api.deps import get_conn
from api.main import app

TEST_DATABASE_URL = os.environ.get("TEST_DATABASE_URL")
needs_db = pytest.mark.skipif(not TEST_DATABASE_URL, reason="TEST_DATABASE_URL tidak diisi")


def test_news_days_endpoint_shape(monkeypatch):
    rows = [(date(2026, 12, 9), 3), (date(2026, 12, 8), 1)]
    monkeypatch.setattr(queries, "news_days", lambda conn: rows)
    app.dependency_overrides[get_conn] = lambda: None
    try:
        body = TestClient(app).get("/news/days").json()
    finally:
        app.dependency_overrides.clear()
    assert body == {"days": [{"day": "2026-12-09", "count": 3}, {"day": "2026-12-08", "count": 1}]}


def test_news_days_empty(monkeypatch):
    monkeypatch.setattr(queries, "news_days", lambda conn: [])
    app.dependency_overrides[get_conn] = lambda: None
    try:
        assert TestClient(app).get("/news/days").json() == {"days": []}
    finally:
        app.dependency_overrides.clear()


def test_news_limit_covers_busiest_day():
    # busiest day has 304 headlines; each can match several tickers
    assert queries.NEWS_LIMIT >= 1500


def add_headline(conn, headline_id, day, tickers, duplicate=False, scored=True, relevant=True):
    conn.execute(text("""
        insert into headlines (id, provider, source_id, url, title, title_norm, source, published_at,
                               sentiment_day, is_duplicate)
        values (:id, 'p', :sid, :url, 't', 't', 's', '2026-12-09 12:00+00', :day, :dup)
    """), {"id": headline_id, "sid": str(headline_id), "url": f"https://x/{headline_id}", "day": day,
           "dup": duplicate})
    for ticker in tickers:
        conn.execute(text("insert into headline_stocks values (:id, :t, :r)"),
                     {"id": headline_id, "t": ticker, "r": relevant})
    if scored:
        conn.execute(text("insert into headline_scores (headline_id, p_neg, p_neu, p_pos, score, label, "
                          "confidence, model_version) values (:id, 0.1, 0.1, 0.8, 0.7, 'positive', 0.8, 'm')"),
                     {"id": headline_id})


@needs_db
def test_news_days_counts_only_displayable_headlines():
    engine = create_engine(TEST_DATABASE_URL)
    with engine.begin() as conn:
        conn.execute(text("truncate headlines, stocks cascade"))
        conn.execute(text("insert into stocks (ticker, name, sector, aliases) values ('AAPL', 'A', 'T', '{}'), "
                          "('MSFT', 'M', 'T', '{}')"))
        add_headline(conn, 1, "2026-12-09", ["AAPL", "MSFT"])
        add_headline(conn, 2, "2026-12-09", ["AAPL"])
        add_headline(conn, 3, "2026-12-08", ["AAPL"])
        add_headline(conn, 4, "2026-12-09", ["AAPL"], duplicate=True)
        add_headline(conn, 5, "2026-12-07", ["AAPL"], scored=False)
        add_headline(conn, 6, "2026-12-06", ["AAPL"], relevant=False)
    with engine.connect() as conn:
        rows = queries.news_days(conn)
    with engine.begin() as conn:
        conn.execute(text("truncate headlines, stocks cascade"))
    engine.dispose()
    assert [(str(day), count) for day, count in rows] == [("2026-12-09", 2), ("2026-12-08", 1)]


def search_client(monkeypatch, calls):
    from datetime import datetime, timezone

    def fake(conn, q, limit, offset):
        calls.append((q, limit, offset))
        when = datetime(2026, 12, 9, 12, tzinfo=timezone.utc)
        return 41, [(2, "Nvidia up", "https://x/2", "s", when, "AAPL", "positive", 0.7, 0.8, date(2026, 12, 9)),
                    (2, "Nvidia up", "https://x/2", "s", when, "NVDA", "positive", 0.7, 0.8, date(2026, 12, 9)),
                    (1, "Older", "https://x/1", "s", when, "NVDA", "neutral", 0.0, 0.5, date(2026, 12, 8))]

    monkeypatch.setattr(queries, "search_news", fake)
    app.dependency_overrides[get_conn] = lambda: None
    return TestClient(app)


def test_search_groups_tickers_and_paginates(monkeypatch):
    calls = []
    try:
        body = search_client(monkeypatch, calls).get("/news/search?q=%20nvda%20&page=3&page_size=10").json()
    finally:
        app.dependency_overrides.clear()
    assert calls == [("nvda", 10, 20)]
    assert body["query"] == "nvda" and body["total"] == 41 and body["page"] == 3 and body["page_size"] == 10
    assert [item["id"] for item in body["items"]] == [2, 1]
    assert body["items"][0]["tickers"] == ["AAPL", "NVDA"]
    assert body["items"][0]["sentiment_day"] == "2026-12-09"


@pytest.mark.parametrize("query", ["", "q=", "q=a", "q=%20a%20", "q=" + "x" * 101, "q=ab&page=0",
                                   "q=ab&page_size=0", "q=ab&page_size=51"])
def test_search_rejects_bad_params(monkeypatch, query):
    calls = []
    try:
        response = search_client(monkeypatch, calls).get("/news/search?" + query)
    finally:
        app.dependency_overrides.clear()
    assert response.status_code == 422
    assert calls == []


def test_like_pattern_escapes_wildcards():
    assert queries.like_pattern(r"50%_a\b") == r"%50\%\_a\\b%"


@needs_db
def test_search_matches_title_ticker_and_name():
    engine = create_engine(TEST_DATABASE_URL)
    with engine.begin() as conn:
        conn.execute(text("truncate headlines, stocks cascade"))
        conn.execute(text("insert into stocks (ticker, name, sector, aliases) values "
                          "('AAPL', 'Apple Inc.', 'T', '{}'), ('NVDA', 'NVIDIA Corp.', 'T', '{}')"))
        add_headline(conn, 1, "2026-12-09", ["NVDA"])
        add_headline(conn, 2, "2026-12-08", ["AAPL", "NVDA"])
        add_headline(conn, 3, "2026-12-07", ["NVDA"], duplicate=True)
        add_headline(conn, 4, "2026-12-06", ["AAPL"], scored=False)
        add_headline(conn, 5, "2026-12-05", ["AAPL"])
        conn.execute(text("update headlines set title = '100% growth_now' where id = 5"))
    with engine.connect() as conn:
        by_symbol = queries.search_news(conn, "nvda", 20, 0)
        by_name = queries.search_news(conn, "apple", 20, 0)
        by_title = queries.search_news(conn, "GROWTH_now", 20, 0)
        wildcard = queries.search_news(conn, "%", 20, 0)
        underscore = queries.search_news(conn, "h_w", 20, 0)
        paged = queries.search_news(conn, "nvda", 1, 1)
    with engine.begin() as conn:
        conn.execute(text("truncate headlines, stocks cascade"))
    engine.dispose()
    assert by_symbol[0] == 2 and sorted({r[0] for r in by_symbol[1]}) == [1, 2]
    assert [r[5] for r in by_symbol[1] if r[0] == 2] == ["AAPL", "NVDA"]
    assert by_name[0] == 2 and {r[0] for r in by_name[1]} == {2, 5}
    assert by_title[0] == 1 and by_title[1][0][9] == date(2026, 12, 5)
    assert wildcard[0] == 1 and underscore[0] == 0
    assert paged[0] == 2 and {r[0] for r in paged[1]} == {1}
