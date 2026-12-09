import os
import time
from datetime import datetime, timedelta, timezone

import httpx

ALPACA_URL = "https://data.alpaca.markets/v1beta1/news"
FINNHUB_URL = "https://finnhub.io/api/v1/company-news"
FINNHUB_CAP = 240
FINNHUB_PAUSE = 1.05


def get_json(url, params, headers=None):
    for attempt in range(5):
        try:
            response = httpx.get(url, params=params, headers=headers, timeout=30)
        except httpx.HTTPError:
            time.sleep(2 ** attempt)
            continue
        if response.status_code == 429 or response.status_code >= 500:
            time.sleep(5 * (attempt + 1))
            continue
        response.raise_for_status()
        return response.json()
    raise RuntimeError(f"gagal memanggil {url} setelah 5 percobaan")


def parse_time(text):
    return datetime.fromisoformat(text.replace("Z", "+00:00")).astimezone(timezone.utc)


def alpaca_headers():
    return {"APCA-API-KEY-ID": os.environ["ALPACA_API_KEY"],
            "APCA-API-SECRET-KEY": os.environ["ALPACA_API_KEY_SECRET"]}


def fetch_alpaca(tickers, start, end):
    headers = alpaca_headers()
    params = {"symbols": ",".join(tickers), "start": start.isoformat(), "end": end.isoformat(),
              "limit": 50, "sort": "asc", "include_content": "false"}
    articles = []
    while True:
        data = get_json(ALPACA_URL, params, headers)
        for item in data["news"]:
            articles.append({"provider": "alpaca", "source_id": str(item["id"]), "url": item["url"],
                             "title": item["headline"], "summary": item.get("summary") or "",
                             "source": item.get("source"), "published_at": parse_time(item["created_at"]),
                             "symbols": item.get("symbols", [])})
        token = data.get("next_page_token")
        if not token:
            return articles
        params["page_token"] = token


def fetch_finnhub_window(ticker, first_day, last_day):
    time.sleep(FINNHUB_PAUSE)
    # token di header, bukan query string: pesan error httpx memuat URL lengkap dan disimpan ke log
    items = get_json(FINNHUB_URL, {"symbol": ticker, "from": first_day.isoformat(), "to": last_day.isoformat()},
                     {"X-Finnhub-Token": os.environ["FINNHUB_API_KEY"]})
    if len(items) >= FINNHUB_CAP and first_day < last_day:
        middle = first_day + (last_day - first_day) // 2
        return (fetch_finnhub_window(ticker, first_day, middle)
                + fetch_finnhub_window(ticker, middle + timedelta(days=1), last_day))
    articles = []
    for item in items:
        if item.get("source") != "Benzinga":
            continue
        articles.append({"provider": "finnhub", "source_id": str(item["id"]), "url": item["url"],
                         "title": item["headline"], "summary": item.get("summary") or "",
                         "source": item["source"],
                         "published_at": datetime.fromtimestamp(item["datetime"], tz=timezone.utc),
                         "symbols": [ticker]})
    return articles


def fetch_finnhub(tickers, first_day, last_day):
    articles = []
    for ticker in tickers:
        day = first_day
        while day <= last_day:
            window_end = min(day + timedelta(days=6), last_day)
            articles += fetch_finnhub_window(ticker, day, window_end)
            day = window_end + timedelta(days=1)
    return articles
