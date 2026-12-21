import json
from datetime import datetime, timedelta, timezone

from sqlalchemy import text

from core.forecast import is_first_trading_day_of_week
from db.session import engine
from ml.chronos import CONFIG
from worker.calendar import NEW_YORK, closed_trading_days, trading_days
from worker.forecast import forecast_days
from worker.kappa import fit_week
from worker.news import run_fetch_news, write_event
from worker.prices import update_prices
from worker.sentiment_daily import close_sentiment_day


def fetch_news_with_fallback():
    try:
        return run_fetch_news(provider="alpaca")
    except Exception:
        return run_fetch_news(provider="finnhub")


def missing_forecast_days(now):
    days = closed_trading_days(now.astimezone(NEW_YORK).date() - timedelta(days=400), now)
    with engine.connect() as conn:
        last = conn.execute(text("select max(as_of_day) from vol_forecasts where config = :c"),
                            {"c": CONFIG}).scalar()
    return [d for d in days if last is None or d > last], days


def purge_old_rows():
    with engine.begin() as conn:
        conn.execute(text("delete from events where created_at < now() - interval '7 days'"))
        conn.execute(text("delete from events where type in ('price.updated', 'account.updated') and created_at < now() - interval '1 day'"))
        conn.execute(text("delete from prices_intraday where ts < now() - interval '30 days'"))
        conn.execute(text("""delete from prices_intraday p using stocks s
                             where s.ticker = p.ticker and s.extended and p.ts < now() - interval '7 days'"""))
        conn.execute(text("""delete from pipeline_runs where job = 'fetch_prices'
                             and started_at < now() - interval '7 days'"""))
        conn.execute(text("""delete from sim_jobs where status in ('done', 'failed')
                             and created_at < now() - interval '30 days'"""))


def run_daily(now=None):
    now = now or datetime.now(timezone.utc)
    pending, _ = missing_forecast_days(now)
    if not pending:
        return []
    started = datetime.now(timezone.utc)
    purge_old_rows()
    fetch_news_with_fallback()
    update_prices((pending[0] - timedelta(days=14)).isoformat())
    calendar = trading_days(pending[0] - timedelta(days=200), pending[-1])
    for day in pending:
        close_sentiment_day(day)
        previous = calendar[calendar.index(day) - 1]
        kappa = None
        if is_first_trading_day_of_week(day, previous):
            kappa = fit_week(day, calendar)
        forecast_days([day])
        with engine.begin() as conn:
            conn.execute(text(
                """insert into pipeline_runs (job, target_day, status, stats, started_at, finished_at)
                   values ('daily_close', :d, 'ok', cast(:s as jsonb), :t, now())"""),
                {"d": day, "s": json.dumps({"kappa": kappa}), "t": started})
            write_event(conn, "forecast.updated", {"as_of_day": day.isoformat()})
    return pending
