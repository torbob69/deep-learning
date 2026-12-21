from datetime import date, datetime, timezone

import pytest
from fastapi.testclient import TestClient

from api import queries, ratelimit
from api.deps import get_conn
from api.main import app
from ml import sentiment

AS_OF = date(2026, 12, 4)
CLIENT = "client-abcdef12"


class FakeData:
    def __init__(self):
        self.stocks = {"NVDA": ("NVIDIA", "Technology"), "AAPL": ("Apple", "Technology"),
                       "XOM": ("Exxon", "Energy")}
        self.q50 = {}
        self.fits = []
        self.close = 185.0
        self.sigmas = [0.02] * 252
        self.day_scores = []
        self.latest_sentiment = (AS_OF, 0.28, 3)
        self.scored = {7: "negative"}
        self.feedback = []
        self.news = []
        self.live = []
        self.sector_rows = []
        self.quotes = []
        self.bars = []
        self.volumes = {}
        self.quote = None
        self.actions = []
        self.upcoming = []
        self.browse = []


@pytest.fixture
def data(monkeypatch):
    fake = FakeData()
    q = queries
    monkeypatch.setattr(q, "stock_exists", lambda conn, t: t in fake.stocks)
    monkeypatch.setattr(q, "list_stocks", lambda conn: [
        {"ticker": t, "name": v[0], "sector": v[1]} for t, v in fake.stocks.items()])
    monkeypatch.setattr(q, "stock_info", lambda conn, t: (
        {"ticker": t, "name": fake.stocks[t][0], "sector": fake.stocks[t][1], "kind": "stock", "tier": "core"}
        if t in fake.stocks else None))
    monkeypatch.setattr(q, "last_fetch_time", lambda conn: datetime(2026, 12, 4, 15, 0, tzinfo=timezone.utc))
    monkeypatch.setattr(q, "last_price_time", lambda conn: datetime(2026, 12, 4, 15, 5, tzinfo=timezone.utc))
    monkeypatch.setattr(q, "current_news_day", lambda conn, now: date(2026, 12, 7))
    monkeypatch.setattr(q, "news_rows", lambda conn, day, sector, ticker: fake.news)
    monkeypatch.setattr(q, "live_rows", lambda conn, since: fake.live)
    monkeypatch.setattr(q, "active_tickers", lambda conn: sorted(fake.stocks))
    monkeypatch.setattr(q, "latest_sentiment_day", lambda conn: AS_OF)
    monkeypatch.setattr(q, "sector_rows", lambda conn, day: fake.sector_rows)
    monkeypatch.setattr(q, "last_prices", lambda conn, t, c: [(AS_OF, fake.close), (date(2026, 12, 3), 180.0)][:c])
    monkeypatch.setattr(q, "price_rows", lambda conn, t, s, e: [(AS_OF, 1, 2, 0.5, 1.5, 100)])
    monkeypatch.setattr(q, "sentiment_rows", lambda conn, t, days: [(AS_OF, 0.1, 2)])
    monkeypatch.setattr(q, "sigma_rows", lambda conn, t, s, e: [(AS_OF, 0.0213)])
    monkeypatch.setattr(q, "latest_sentiment", lambda conn, t: fake.latest_sentiment)
    monkeypatch.setattr(q, "day_scores", lambda conn, t, d: list(fake.day_scores))
    monkeypatch.setattr(q, "latest_as_of_day", lambda conn, t: AS_OF if fake.q50 else None)
    monkeypatch.setattr(q, "forecast_q50", lambda conn, t, d, max_h: {
        h: v for h, v in fake.q50.items() if h <= max_h})
    monkeypatch.setattr(q, "kappa_fits", lambda conn: fake.fits)
    monkeypatch.setattr(q, "close_before", lambda conn, t, d: (date(2026, 12, 3), fake.close))
    monkeypatch.setattr(q, "sigma_history", lambda conn, t, d, count=252: fake.sigmas)
    monkeypatch.setattr(q, "history_rows", lambda conn, t, d, count: [])
    monkeypatch.setattr(q, "live_quotes", lambda conn, ticker=None: [
        r for r in fake.quotes if ticker is None or r[0] == ticker])
    monkeypatch.setattr(q, "last_bar_time", lambda conn, t: fake.bars[-1][0] if fake.bars else None)
    monkeypatch.setattr(q, "intraday_rows", lambda conn, t, start, limit: [b for b in fake.bars if b[0] >= start])
    monkeypatch.setattr(q, "headline_score_label", lambda conn, i: fake.scored.get(i))
    monkeypatch.setattr(q, "session_volumes", lambda conn: fake.volumes)
    monkeypatch.setattr(q, "latest_quote", lambda conn, t: fake.quote)
    monkeypatch.setattr(q, "action_rows", lambda conn, t, since: [r for r in fake.actions if r[1] >= since])
    monkeypatch.setattr(q, "browse_rows", lambda conn, query, kind, tickers, limit, offset: [
        r for r in fake.browse if (kind is None or r[3] == kind) and (tickers is None or r[0] in tickers)][offset:offset + limit])
    monkeypatch.setattr(q, "upcoming_actions", lambda conn, start, end, limit: [
        r for r in fake.upcoming if start <= r[2] <= end][:limit])

    def insert(conn, headline_id, model_label, user_label, client_id):
        fake.feedback.append((headline_id, model_label, user_label, client_id))
        return len(fake.feedback)

    monkeypatch.setattr(q, "insert_feedback", insert)
    return fake


@pytest.fixture
def client(data):
    app.dependency_overrides[get_conn] = lambda: None
    for limiter in (ratelimit.headline_client, ratelimit.headline_global,
                    ratelimit.feedback_client, ratelimit.feedback_global):
        limiter.reset()
    yield TestClient(app)
    app.dependency_overrides.clear()


def fill_forecast(data, q50=0.0207, kappa=1.21):
    for h in range(1, 22):
        data.q50[h] = q50
    data.fits = [(date(2026, 12, 1), kappa)]


def test_range_matches_prd_example(client, data):
    fill_forecast(data)
    body = client.get("/stocks/nvda/range?h=5&level=0.8").json()
    assert body["ticker"] == "NVDA"
    assert body["as_of_day"] == "2026-12-04"
    assert body["p0"] == 185.0
    assert body["kappa"] == 1.21
    assert body["low"] == pytest.approx(172.2, abs=0.1)
    assert body["high"] == pytest.approx(198.7, abs=0.1)
    assert body["sigma_h"] == pytest.approx(0.0559, abs=0.0005)
    assert body["low_accuracy"] is False


def test_range_long_horizon_flags_low_accuracy_and_uses_mean_sigma(client, data):
    fill_forecast(data)
    body = client.get("/stocks/NVDA/range?h=63&level=0.95").json()
    expected = (21 * (1.21 * 0.0207) ** 2 + 42 * 0.02 ** 2) ** 0.5
    assert body["sigma_h"] == pytest.approx(expected, rel=1e-3)
    assert body["low_accuracy"] is True
    assert client.get("/stocks/NVDA/range?h=21").json()["low_accuracy"] is True


def test_range_default_kappa_when_no_fits(client, data):
    fill_forecast(data)
    data.fits = []
    assert client.get("/stocks/NVDA/range?h=1").json()["kappa"] == 1.37


def test_range_without_forecast_is_404(client):
    response = client.get("/stocks/NVDA/range?h=5&level=0.8")
    assert response.status_code == 404
    assert response.json() == {"detail": "forecast belum tersedia"}


@pytest.mark.parametrize("query", ["h=2", "h=abc", "level=0.5", "h=5&level=x"])
def test_range_invalid_params(client, data, query):
    fill_forecast(data)
    response = client.get("/stocks/NVDA/range?" + query)
    assert response.status_code == 422
    assert isinstance(response.json()["detail"], str)


def test_unknown_ticker_404_and_bad_ticker_422(client, data):
    fill_forecast(data)
    assert client.get("/stocks/ZZZZ/range").status_code == 404
    assert client.get("/stocks/ZZZZ").status_code == 404
    assert client.get("/stocks/1;drop/range").status_code == 422


def test_stoploss_prd_example(client, data):
    fill_forecast(data, q50=0.025 / 1.21)
    response = client.post("/stoploss", json={"ticker": "NVDA", "entry_price": 185.0})
    body = response.json()
    prices = {p["profile"]: p["stop_price"] for p in body["profiles"]}
    assert prices == {"conservative": 169.47, "moderate": 164.31, "aggressive": 159.13}
    assert body["profiles"][0]["hit_prob_1m"] is None
    assert body["sigma_5"] == pytest.approx(0.0559, abs=0.0005)


def test_stoploss_defaults_entry_to_last_close_and_validates(client, data):
    fill_forecast(data)
    assert client.post("/stoploss", json={"ticker": "NVDA"}).json()["entry_price"] == 185.0
    assert client.post("/stoploss", json={"ticker": "NVDA", "entry_price": -1}).status_code == 422
    assert client.post("/stoploss", json={"ticker": "NVDA", "entry_price": 0}).status_code == 422
    assert client.post("/stoploss", json={"entry_price": 5}).status_code == 422


@pytest.mark.parametrize("price_day", [date(2026, 12, 1), date(2026, 12, 3), AS_OF, date(2026, 12, 7)])
def test_stoploss_uses_latest_close_and_range_keeps_forecast_close(client, data, monkeypatch, price_day):
    fill_forecast(data)
    monkeypatch.setattr(queries, "last_prices", lambda conn, t, c: [(price_day, 130.87)])
    header = client.get("/stocks/NVDA").json()["price"]
    price_range = client.get("/stocks/NVDA/range").json()
    stop = client.post("/stoploss", json={"ticker": "NVDA"}).json()
    assert (stop["p0_day"], stop["entry_price"]) == (header["day"], header["close"])
    assert stop["p0_day"] == price_day.isoformat()
    # the range ignores newer prices: it starts from the close before the forecast day
    assert (price_range["p0_day"], price_range["p0"]) == ("2026-12-03", data.close)
    assert price_range["as_of_day"] == stop["as_of_day"] == "2026-12-04"


def test_range_and_stoploss_without_prices(client, data, monkeypatch):
    fill_forecast(data)
    monkeypatch.setattr(queries, "last_prices", lambda conn, t, c: [])
    monkeypatch.setattr(queries, "close_before", lambda conn, t, d: None)
    for response in (client.get("/stocks/NVDA/range"), client.post("/stoploss", json={"ticker": "NVDA"})):
        assert response.status_code == 404
        assert response.json() == {"detail": "harga belum tersedia"}
    body = client.post("/stoploss", json={"ticker": "NVDA", "entry_price": 185}).json()
    assert body["p0_day"] is None
    assert body["profiles"][0]["hit_prob_1m"] is None


def test_stoploss_without_forecast_is_404(client):
    response = client.post("/stoploss", json={"ticker": "NVDA", "entry_price": 185})
    assert response.status_code == 404
    assert response.json()["detail"] == "forecast belum tersedia"


def test_stocks_and_detail(client, data):
    assert [s["ticker"] for s in client.get("/stocks").json()] == ["NVDA", "AAPL", "XOM"]
    fill_forecast(data)
    body = client.get("/stocks/NVDA").json()
    assert body["price"]["close"] == 185.0
    assert body["sentiment"]["badge"] == "positive"
    assert body["volatility"]["level"] in ("low", "medium", "high")
    data.q50.clear()
    assert client.get("/stocks/NVDA").json()["volatility"] is None


def test_prices_and_sentiment(client):
    assert client.get("/stocks/NVDA/prices?from=2026-01-01&to=2026-12-31").json()["prices"][0]["close"] == 1.5
    volatility = client.get("/stocks/NVDA/volatility?from=2026-01-01&to=2026-12-31").json()
    assert volatility["series"][0]["sigma"] == 0.0213
    assert client.get("/stocks/NVDA/volatility?from=2026-12-31&to=2026-01-01").status_code == 400
    assert client.get("/stocks/NVDA/prices?from=2026-12-31&to=2026-01-01").status_code == 400
    assert client.get("/stocks/NVDA/prices?from=bad").status_code == 422
    assert client.get("/stocks/NVDA/sentiment?days=30").json()["series"][0]["n"] == 2
    assert client.get("/stocks/NVDA/sentiment?days=0").status_code == 422
    assert client.get("/stocks/NVDA/sentiment?days=366").status_code == 422


def test_live_sentiment(client, data):
    data.live = [("NVDA", 0.8, 0.9), ("NVDA", -0.5, 0.7), ("OTHER", 1.0, 1.0)]
    items = {i["ticker"]: i for i in client.get("/stocks/live-sentiment").json()["items"]}
    assert items["NVDA"]["n_live"] == 2
    assert items["NVDA"]["s_live"] == pytest.approx((0.8 * 0.9 - 0.5 * 0.7) / 1.6)
    assert items["XOM"]["badge"] == "no_news"
    assert "OTHER" not in items


def test_sectors_today(client, data):
    data.sector_rows = [("Technology", "NVDA", 0.28, 3), ("Technology", "AAPL", -0.2, 5),
                        ("Energy", "XOM", 0.0, 0)]
    body = client.get("/sectors/today").json()
    sectors = {s["sector"]: s for s in body["sectors"]}
    assert sectors["Technology"]["s"] == pytest.approx((0.84 - 1.0) / 8)
    assert sectors["Technology"]["most_positive"] == "NVDA"
    assert sectors["Technology"]["most_negative"] == "AAPL"
    assert sectors["Energy"]["badge"] == "no_news"
    assert [s["ticker"] for s in body["most_covered"]] == ["AAPL", "NVDA"]


def test_news_today_groups_tickers(client, data):
    published = datetime(2026, 12, 4, 20, 0, tzinfo=timezone.utc)
    data.news = [(1, "Apple and Nvidia", "http://x", "src", published, "AAPL", "positive", 0.5, 0.8),
                 (1, "Apple and Nvidia", "http://x", "src", published, "NVDA", "positive", 0.5, 0.8)]
    body = client.get("/news/today?sector=Technology").json()
    assert len(body["items"]) == 1
    assert body["items"][0]["tickers"] == ["AAPL", "NVDA"]
    assert client.get("/news/today?ticker=bad;x").status_code == 422


def test_news_today_day_parameter(client, monkeypatch):
    calls = []

    def fake_news_rows(conn, day, sector, ticker):
        calls.append((day, sector, ticker))
        return []

    monkeypatch.setattr(queries, "news_rows", fake_news_rows)
    assert client.get("/news/today").json()["sentiment_day"] == "2026-12-07"
    body = client.get("/news/today?day=2026-12-03&ticker=nvda&sector=Technology").json()
    assert body["sentiment_day"] == "2026-12-03"
    assert body["items"] == []
    assert body["updated_at"].startswith("2026-12-04T15:00")
    assert calls == [(date(2026, 12, 7), None, None), (date(2026, 12, 3), "Technology", "NVDA")]
    for bad in ("bad", "2026-13-01", "2026-02-30", "03-12-2026", "", "2026-12-03;drop"):
        response = client.get("/news/today", params={"day": bad})
        assert response.status_code == 422, bad
    assert len(calls) == 2


def fake_scores(monkeypatch, label="negative", score=-0.84):
    calls = []

    def fake(texts):
        calls.append(texts)
        return [{"p_neg": 0.88, "p_neu": 0.08, "p_pos": 0.04, "score": score,
                 "label": label, "confidence": 0.88}]

    monkeypatch.setattr(sentiment, "score_texts", fake)
    return calls


def test_headline_check_with_ticker(client, data, monkeypatch):
    fake_scores(monkeypatch)
    data.day_scores = [(0.8, 0.9), (0.4, 0.6), (-0.5, 0.7)]
    response = client.post("/headline/check", json={
        "text": "Nvidia shares slump after export restrictions widen", "ticker": "nvda", "client_id": CLIENT})
    body = response.json()
    assert response.status_code == 200
    assert body["label"] == "negative"
    assert body["probs"] == {"negative": 0.88, "neutral": 0.08, "positive": 0.04}
    assert body["score"] == -0.84
    assert body["confidence"] == 0.88
    assert body["inference_ms"] >= 0
    stock = body["stock"]
    assert stock["s_today"] == pytest.approx(0.61 / 2.2)
    assert stock["n_today"] == 3
    assert stock["s_with_headline"] == pytest.approx((0.61 - 0.84 * 0.88) / (2.2 + 0.88))


def test_headline_check_without_ticker_and_validation(client, monkeypatch):
    calls = fake_scores(monkeypatch)
    ok = client.post("/headline/check", json={"text": "x" * 300}, headers={"X-Client-Id": CLIENT})
    assert ok.status_code == 200 and "stock" not in ok.json()
    for bad in ({"text": ""}, {"text": "   "}, {"text": "x" * 301}, {"text": "a", "ticker": "N;DROP"},
                {"text": "a", "client_id": "short"}, {"ticker": "NVDA"}, {"text": 5}):
        response = client.post("/headline/check", json=bad)
        assert response.status_code == 422, bad
        assert isinstance(response.json()["detail"], str)
    assert len(calls) == 1
    assert client.post("/headline/check", json={"text": "a"}, headers={"X-Client-Id": "bad id!"}).status_code == 422


def test_headline_check_unknown_ticker_404(client, monkeypatch):
    calls = fake_scores(monkeypatch)
    response = client.post("/headline/check", json={"text": "a", "ticker": "ZZZZ"})
    assert response.status_code == 404
    assert calls == []


def test_headline_check_rate_limit(client, monkeypatch):
    fake_scores(monkeypatch)
    for _ in range(20):
        assert client.post("/headline/check", json={"text": "a", "client_id": CLIENT}).status_code == 200
    response = client.post("/headline/check", json={"text": "a", "client_id": CLIENT})
    assert response.status_code == 429
    assert "Retry-After" in response.headers
    assert client.post("/headline/check", json={"text": "a", "client_id": "other-client-1"}).status_code == 200


def test_headline_check_model_error_does_not_leak(client, monkeypatch):
    def boom(texts):
        raise RuntimeError("secret path /models/x")

    monkeypatch.setattr(sentiment, "score_texts", boom)
    response = client.post("/headline/check", json={"text": "a", "client_id": CLIENT})
    assert response.status_code == 503
    assert "secret" not in response.text


def test_feedback(client, data):
    response = client.post("/feedback/label", json={
        "headline_id": 7, "user_label": "neutral", "client_id": CLIENT})
    assert response.status_code == 201
    assert response.json()["model_label"] == "negative"
    assert data.feedback == [(7, "negative", "neutral", CLIENT)]
    assert client.post("/feedback/label", json={"headline_id": 99, "user_label": "neutral"}).status_code == 404
    assert client.post("/feedback/label", json={"headline_id": 7, "user_label": "bad"}).status_code == 422
    assert client.post("/feedback/label", json={"headline_id": -1, "user_label": "neutral"}).status_code == 422
    assert client.post("/feedback/label", json={"headline_id": 2**70, "user_label": "neutral"}).status_code == 422


def test_feedback_rate_limit(client):
    payload = {"headline_id": 7, "user_label": "neutral", "client_id": CLIENT}
    for _ in range(30):
        assert client.post("/feedback/label", json=payload).status_code == 201
    assert client.post("/feedback/label", json=payload).status_code == 429


def test_sliding_window_expires(monkeypatch):
    limiter = ratelimit.SlidingWindow(2, 10)
    clock = [100.0]
    monkeypatch.setattr(ratelimit.time, "monotonic", lambda: clock[0])
    limiter.check("a")
    limiter.check("a")
    with pytest.raises(Exception):
        limiter.check("a")
    clock[0] = 111.0
    limiter.check("a")


def test_health_ok_and_down(client, monkeypatch):
    import api.main as main

    class FakeConn:
        def execute(self, *args, **kwargs):
            return None

        def __enter__(self):
            return self

        def __exit__(self, *args):
            return False

    class FakeEngine:
        def connect(self):
            return FakeConn()

    monkeypatch.setattr(main, "engine", FakeEngine())
    body = client.get("/health").json()
    assert body["database"] == "ok" and body["last_update"].startswith("2026-12-04T15:00")
    assert body["last_price_update"].startswith("2026-12-04T15:05")

    class Down:
        def connect(self):
            raise RuntimeError("password=hunter2")

    monkeypatch.setattr(main, "engine", Down())
    response = client.get("/health")
    assert response.status_code == 503
    assert "hunter2" not in response.text


def test_rate_limiter_caps_tracked_keys(monkeypatch):
    monkeypatch.setattr(ratelimit, "MAX_KEYS", 3)
    limiter = ratelimit.SlidingWindow(5, 60)
    for key in ("a", "b", "c"):
        limiter.check(key)
    with pytest.raises(Exception):
        limiter.check("d")
    limiter.check("a")


def test_oversized_body_rejected(client):
    response = client.post("/headline/check", content=b"x" * 20000,
                           headers={"content-type": "application/json"})
    assert response.status_code == 413
    assert response.json() == {"detail": "body terlalu besar"}
