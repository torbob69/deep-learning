import json
from datetime import date, datetime, timedelta, timezone

from sqlalchemy import text

from core.forecast import is_first_trading_day_of_week
from db.session import engine
from ml.chronos import CONFIG
from worker.calendar import closed_trading_days
from worker.forecast import forecast_days
from worker.kappa import fit_week
from worker.news import run_fetch_news
from worker.prices import update_prices
from worker.seed import seed_stocks, seed_universe
from worker.sentiment_daily import close_sentiment_day

FIRST_DAY = date(2025, 12, 10)
ALPACA_FROM = date(2026, 4, 29)
CHUNK_DAYS = 14


def utc(day):
    return datetime(day.year, day.month, day.day, tzinfo=timezone.utc)


def step_done(name):
    with engine.connect() as conn:
        return conn.execute(text(
            "select 1 from pipeline_runs where job = 'backfill' and status = 'ok' and stats->>'step' = :n limit 1"),
            {"n": name}).scalar() is not None


def mark_done(name):
    with engine.begin() as conn:
        conn.execute(text(
            """insert into pipeline_runs (job, status, stats, finished_at)
               values ('backfill', 'ok', cast(:s as jsonb), now())"""), {"s": json.dumps({"step": name})})


def backfill_news(provider, first_day, last_day):
    day = first_day
    while day <= last_day:
        chunk_end = min(day + timedelta(days=CHUNK_DAYS), last_day + timedelta(days=1))
        name = f"news_{provider}_{day}"
        if not step_done(name):
            print(name, run_fetch_news(start=utc(day), end=utc(chunk_end), provider=provider,
                                       job="backfill_news"), flush=True)
            mark_done(name)
        day = chunk_end


def main():
    print("stocks:", seed_stocks(), "extended:", seed_universe(), flush=True)
    print("prices:", update_prices(), flush=True)
    today = datetime.now(timezone.utc).date()
    backfill_news("finnhub", FIRST_DAY, ALPACA_FROM - timedelta(days=1))
    backfill_news("alpaca", ALPACA_FROM, today)
    calendar = closed_trading_days(FIRST_DAY - timedelta(days=200), datetime.now(timezone.utc))
    days = [d for d in calendar if d >= FIRST_DAY]
    for day in days:
        close_sentiment_day(day)
    print("sentiment_daily:", len(days), "hari", flush=True)
    with engine.connect() as conn:
        done = {r[0] for r in conn.execute(text(
            "select as_of_day from vol_forecasts where config = :c group by 1 having count(*) = 50 * 21"),
            {"c": CONFIG})}
    todo = [d for d in days if d not in done]
    for start in range(0, len(todo), 10):
        forecast_days(todo[start:start + 10])
        print("forecast sampai", todo[min(start + 9, len(todo) - 1)], flush=True)
    for day in days:
        if is_first_trading_day_of_week(day, calendar[calendar.index(day) - 1]):
            print("kappa", day, fit_week(day, calendar), flush=True)


if __name__ == "__main__":
    main()
