from datetime import date, datetime, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query

from api import queries
from api.deps import TICKER_PATTERN, get_conn, ticker_path
from api.routers.live import live_for
from core.aggregation import badge, daily_summary, sector_sentiment
from core.forecast import kappa_for, sigma_hat

router = APIRouter()

FEW_NEWS = 2
SECTOR_PATTERN = r"^[A-Za-z &\-]{1,40}$"
MOST_COVERED = 5
METER_LOW = 0.33
METER_HIGH = 0.67


def sentiment_fields(s, n):
    return {"s": s, "n": n, "badge": badge(s, n), "few_news": 0 < n < FEW_NEWS}


def utc_now():
    return datetime.now(timezone.utc)


@router.get("/stocks")
def get_stocks(conn=Depends(get_conn)):
    return queries.list_stocks(conn)


@router.get("/news/today")
def news_today(sector: Optional[str] = Query(default=None, pattern=SECTOR_PATTERN),
               ticker: Optional[str] = Query(default=None, pattern=TICKER_PATTERN),
               day: Optional[date] = Query(default=None),
               conn=Depends(get_conn)):
    if ticker is not None:
        ticker = ticker.upper()
    if day is None:
        day = queries.current_news_day(conn, utc_now())
    items = []
    if day is not None:
        by_id = {}
        for row in queries.news_rows(conn, day, sector, ticker):
            headline_id = row[0]
            if headline_id not in by_id:
                item = {"id": headline_id, "title": row[1], "url": row[2], "source": row[3],
                        "published_at": row[4], "label": row[6], "score": row[7],
                        "confidence": row[8], "tickers": []}
                by_id[headline_id] = item
                items.append(item)
            by_id[headline_id]["tickers"].append(row[5])
    return {"sentiment_day": day, "updated_at": queries.last_fetch_time(conn), "items": items}


@router.get("/news/search")
def news_search(q: str = Query(max_length=200), page: int = Query(default=1, ge=1, le=100000),
                page_size: int = Query(default=20, ge=1, le=50), conn=Depends(get_conn)):
    q = q.strip()
    if not 2 <= len(q) <= 100:
        raise HTTPException(status_code=422, detail="kata kunci harus 2 sampai 100 karakter")
    total, rows = queries.search_news(conn, q, page_size, (page - 1) * page_size)
    items = []
    by_id = {}
    for row in rows:
        if row[0] not in by_id:
            item = {"id": row[0], "title": row[1], "url": row[2], "source": row[3],
                    "published_at": row[4], "label": row[6], "score": row[7],
                    "confidence": row[8], "sentiment_day": row[9], "tickers": []}
            by_id[row[0]] = item
            items.append(item)
        by_id[row[0]]["tickers"].append(row[5])
    return {"query": q, "total": total, "page": page, "page_size": page_size, "items": items}


@router.get("/news/days")
def news_days(conn=Depends(get_conn)):
    return {"days": [{"day": day, "count": count} for day, count in queries.news_days(conn)]}


@router.get("/stocks/live-sentiment")
def live_sentiment(conn=Depends(get_conn)):
    now = utc_now()
    rows = queries.live_rows(conn, now - timedelta(hours=queries.LIVE_HOURS))
    scores = {}
    for ticker in queries.active_tickers(conn):
        scores[ticker] = []
    for ticker, score, confidence in rows:
        if ticker in scores:
            scores[ticker].append((score, confidence))
    items = []
    for ticker, pairs in scores.items():
        s, n = daily_summary(pairs)
        item = {"ticker": ticker, "s_live": s, "n_live": n, "badge": badge(s, n)}
        items.append(item)
    return {"window_hours": queries.LIVE_HOURS, "as_of": now, "items": items}


@router.get("/sectors/today")
def sectors_today(conn=Depends(get_conn)):
    day = queries.latest_sentiment_day(conn)
    if day is None:
        return {"day": None, "sectors": [], "most_covered": []}
    groups = {}
    all_stocks = []
    for sector, ticker, s, n in queries.sector_rows(conn, day):
        groups.setdefault(sector, []).append((ticker, s, n))
        all_stocks.append({"ticker": ticker, "s": s, "n": n})
    sectors = []
    for sector, stocks in groups.items():
        s_sector = sector_sentiment([(s, n) for _, s, n in stocks])
        total_n = 0
        with_news = []
        for ticker, s, n in stocks:
            total_n += n
            if n > 0:
                with_news.append((ticker, s))
        item = {"sector": sector, "n": total_n, "s": s_sector, "stocks": len(stocks),
                "badge": "no_news" if s_sector is None else badge(s_sector, total_n),
                "most_positive": None, "most_negative": None}
        if with_news:
            item["most_positive"] = max(with_news, key=lambda pair: pair[1])[0]
            item["most_negative"] = min(with_news, key=lambda pair: pair[1])[0]
        sectors.append(item)
    all_stocks.sort(key=lambda stock: stock["n"], reverse=True)
    most_covered = []
    for stock in all_stocks[:MOST_COVERED]:
        if stock["n"] > 0:
            most_covered.append(stock)
    return {"day": day, "sectors": sectors, "most_covered": most_covered}


def volatility_meter(conn, ticker):
    as_of_day = queries.latest_as_of_day(conn, ticker)
    if as_of_day is None:
        return None
    q50 = queries.forecast_q50(conn, ticker, as_of_day, 1)
    if 1 not in q50:
        return None
    kappa = kappa_for(as_of_day, queries.kappa_fits(conn))
    sigma_1 = sigma_hat(q50[1], kappa)
    history = queries.sigma_history(conn, ticker, as_of_day)
    if not history:
        return {"as_of_day": as_of_day, "sigma_1": sigma_1, "level": None}
    below = 0
    for sigma in history:
        if sigma <= sigma_1:
            below += 1
    rank = below / len(history)
    level = "medium"
    if rank < METER_LOW:
        level = "low"
    elif rank > METER_HIGH:
        level = "high"
    return {"as_of_day": as_of_day, "sigma_1": sigma_1, "level": level}


@router.get("/stocks/{ticker}")
def stock_detail(ticker: str = Depends(ticker_path), conn=Depends(get_conn)):
    info = queries.stock_info(conn, ticker)
    if info is None:
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")
    closes = queries.last_prices(conn, ticker, 2)
    price = None
    if closes:
        change = None
        if len(closes) == 2:
            change = float(closes[0][1]) / float(closes[1][1]) - 1
        price = {"day": closes[0][0], "close": float(closes[0][1]), "change": change}
    sentiment = None
    latest = queries.latest_sentiment(conn, ticker)
    if latest is not None:
        sentiment = {"day": latest[0]}
        sentiment.update(sentiment_fields(latest[1], latest[2]))
    info["price"] = price
    info["live"] = live_for(conn, ticker)
    info["sentiment"] = sentiment
    info["volatility"] = volatility_meter(conn, ticker)
    return info


@router.get("/stocks/{ticker}/prices")
def stock_prices(ticker: str = Depends(ticker_path),
                 start: Optional[date] = Query(default=None, alias="from"),
                 end: Optional[date] = Query(default=None, alias="to"),
                 conn=Depends(get_conn)):
    if end is None:
        end = utc_now().date()
    if start is None:
        start = end - timedelta(days=365)
    if start > end:
        raise HTTPException(status_code=400, detail="from harus sebelum atau sama dengan to")
    if (end - start).days > 366 * 10:
        raise HTTPException(status_code=400, detail="rentang maksimal 10 tahun")
    if not queries.stock_exists(conn, ticker):
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")
    prices = []
    for day, open_, high, low, close, volume in queries.price_rows(conn, ticker, start, end):
        prices.append({"day": day, "open": float(open_), "high": float(high), "low": float(low),
                       "close": float(close), "volume": volume})
    return {"ticker": ticker, "prices": prices}


@router.get("/stocks/{ticker}/volatility")
def stock_volatility(ticker: str = Depends(ticker_path),
                     start: Optional[date] = Query(default=None, alias="from"),
                     end: Optional[date] = Query(default=None, alias="to"),
                     conn=Depends(get_conn)):
    if end is None:
        end = utc_now().date()
    if start is None:
        start = end - timedelta(days=365)
    if start > end:
        raise HTTPException(status_code=400, detail="from harus sebelum atau sama dengan to")
    if (end - start).days > 366 * 10:
        raise HTTPException(status_code=400, detail="rentang maksimal 10 tahun")
    if not queries.stock_exists(conn, ticker):
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")
    series = [{"day": day, "sigma": float(sigma)} for day, sigma in queries.sigma_rows(conn, ticker, start, end)]
    return {"ticker": ticker, "series": series}


@router.get("/stocks/{ticker}/sentiment")
def stock_sentiment(ticker: str = Depends(ticker_path), days: int = Query(default=30, ge=1, le=365),
                    conn=Depends(get_conn)):
    if not queries.stock_exists(conn, ticker):
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")
    series = []
    for day, s, n in queries.sentiment_rows(conn, ticker, days):
        series.append({"day": day, "s": s, "n": n})
    return {"ticker": ticker, "series": series}
