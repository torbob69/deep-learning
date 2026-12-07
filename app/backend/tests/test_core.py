import math
from datetime import date, datetime, timedelta, timezone

import pytest

from core.aggregation import badge, daily_summary, sector_sentiment
from core.cleaning import alias_regex, clean_text, dedup_title, relevant_tickers
from core.forecast import DEFAULT_KAPPA, fit_kappa, kappa_for, sigma_hat
from core.price_range import price_range
from core.sentiment_day import sentiment_day
from core.stoploss import stop_profiles
from core.volatility import daily_sigma

DAYS = [date(2026, 3, 4), date(2026, 3, 5), date(2026, 3, 6), date(2026, 3, 9)]  # Rabu-Senin


def ny(text):
    from zoneinfo import ZoneInfo
    return datetime.fromisoformat(text).replace(tzinfo=ZoneInfo("America/New_York"))


@pytest.mark.parametrize("published, expected", [
    ("2026-03-04 08:59", date(2026, 3, 4)),
    ("2026-03-04 09:00", date(2026, 3, 5)),
    ("2026-03-04 16:20", date(2026, 3, 5)),
    ("2026-03-05 07:00", date(2026, 3, 5)),
    ("2026-03-05 09:15", date(2026, 3, 6)),
    ("2026-03-06 18:00", date(2026, 3, 9)),
    ("2026-03-07 12:00", date(2026, 3, 9)),
    ("2026-03-09 08:00", date(2026, 3, 9)),
])
def test_sentiment_day(published, expected):
    assert sentiment_day(ny(published), DAYS) == expected


def test_sentiment_day_utc_input():
    assert sentiment_day(datetime(2026, 3, 4, 21, 20, tzinfo=timezone.utc), DAYS) == date(2026, 3, 5)


def test_relevance_and_dedup():
    regexes = {"NVDA": alias_regex("NVDA", ["Nvidia"]), "AAPL": alias_regex("AAPL", ["Apple"]),
               "V": alias_regex("V", ["Visa"])}
    assert relevant_tickers("Nvidia unveils chip", "", regexes) == ["NVDA"]
    assert relevant_tickers("5 stocks to watch", "", regexes) == []
    assert relevant_tickers("Apple and Nvidia beat", "", regexes) == ["NVDA", "AAPL"]
    assert relevant_tickers("Voltage rises", "", regexes) == []
    nue = {"NUE": alias_regex("NUE", ["Nucor"])}
    assert relevant_tickers("NUE Power Corp. Upgrades to the OTCQB", "", nue) == []
    assert relevant_tickers("Nucor and NUE Power sign deal", "", nue) == ["NUE"]
    t0 = datetime(2026, 3, 4, 21, 20, tzinfo=timezone.utc)
    items = [{"title": "Nvidia beats earnings", "published_at": t0},
             {"title": "Nvidia beats earnings - Reuters", "published_at": t0 + timedelta(minutes=40)},
             {"title": "Nvidia beats earnings", "published_at": t0 + timedelta(hours=60)}]
    assert len(dedup_title(items)) == 2


def test_daily_summary_and_badge():
    s, n = daily_summary([(0.8, 0.9), (0.4, 0.6), (-0.5, 0.7)])
    assert n == 3 and round(s, 2) == 0.28
    assert badge(s, n) == "positive"
    assert badge(0.0, 0) == "no_news"
    assert daily_summary([]) == (0.0, 0)


def test_sector_sentiment():
    s = sector_sentiment([(0.28, 3), (-0.20, 5), (0.10, 2)])
    assert round(s, 3) == 0.004
    assert sector_sentiment([(0.0, 0)]) is None


def test_daily_sigma():
    sigma = daily_sigma(180, 184, 188, 182, 186)
    assert round(sigma, 3) == 0.031


def test_kappa():
    pairs = [(1.3 * 0.02, 0.02)] * 25
    assert fit_kappa(pairs) == pytest.approx(1.3)
    assert fit_kappa(pairs[:19], previous_kappa=1.4) == 1.4
    fits = [(date(2026, 2, 2), 1.3), (date(2026, 2, 9), 1.4)]
    assert kappa_for(date(2026, 1, 1), fits) == DEFAULT_KAPPA
    assert kappa_for(date(2026, 2, 5), fits) == 1.3
    assert kappa_for(date(2026, 2, 9), fits) == 1.4
    assert sigma_hat(0.0207, 1.21) == pytest.approx(0.025, abs=1e-4)


def test_price_range():
    sigma = sigma_hat(0.0207, 1.21)
    low, high = price_range(185.0, [sigma] * 5, 0.80)
    assert round(low, 1) == 172.2 and round(high, 1) == 198.7


def test_stoploss():
    sigmas = [0.025] * 5
    by_name = {p["profile"]: p for p in stop_profiles(185.0, sigmas)}
    assert by_name["conservative"]["stop_price"] == 169.47
    assert by_name["moderate"]["stop_price"] == 164.31
    assert by_name["aggressive"]["stop_price"] == 159.13
    tight = stop_profiles(100.0, [0.001] * 5)
    assert all(p["distance"] == 0.03 for p in tight)
    wide = stop_profiles(100.0, [0.5] * 5)
    assert all(p["distance"] == 0.25 for p in wide)


def test_shifted_sentiment_and_week():
    from core.forecast import is_first_trading_day_of_week, shifted_sentiment

    days = [date(2026, 3, 4), date(2026, 3, 5), date(2026, 3, 6)]
    sentiment = {date(2026, 3, 5): 0.62}
    assert shifted_sentiment(days, sentiment) == [0.62, 0.0]
    assert is_first_trading_day_of_week(date(2026, 3, 9), date(2026, 3, 6))
    assert not is_first_trading_day_of_week(date(2026, 3, 5), date(2026, 3, 4))


def test_clean_text_matches_training_preprocessing():
    raw = "@john $AAPL falls 5 % ( again ) #Earnings https://t.co/abc  📉"
    assert clean_text(raw) == "@user $ticker falls 5% (again) Earnings chart decreasing"
    assert clean_text("Price Target to $306 From $295") == "Price Target to $306 From $295"
