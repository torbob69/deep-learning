import threading
from datetime import datetime, timezone

from apscheduler.schedulers.background import BackgroundScheduler
from apscheduler.schedulers.blocking import BlockingScheduler
from apscheduler.triggers.cron import CronTrigger

from worker.corporate_actions import run_corporate_actions
from worker.daily import fetch_news_with_fallback, run_daily
from worker.extended import run_extended_prices
from worker.live_prices import run_fetch_prices
from worker.seed import seed_universe
from worker.sessions import delete_stale_sessions
from worker.simulation import start_job_thread

scheduler = BlockingScheduler(timezone="America/New_York")
price_scheduler = BackgroundScheduler(timezone="America/New_York")
# a trigger object keeps its own timezone (the container's UTC), so New York is set on it explicitly
price_trigger = CronTrigger(day_of_week="mon-fri", hour="9-16", minute="*", second=15, timezone="America/New_York")
daily_trigger = CronTrigger(day_of_week="mon-fri", hour=9, minute=0, timezone="America/New_York")
sessions_trigger = CronTrigger(hour=4, minute=0, timezone="America/New_York")
actions_trigger = CronTrigger(hour=6, minute=0, timezone="America/New_York")
extended_trigger = CronTrigger(hour=6, minute=30, timezone="America/New_York")


def safe(job):
    def wrapper():
        try:
            print(job.__name__, "->", job(), flush=True)
        except Exception as exc:
            print(job.__name__, "gagal:", exc, flush=True)
    return wrapper


if __name__ == "__main__":
    print("worker started", flush=True)
    # before the catch-up below, which can take minutes
    start_job_thread()
    # own scheduler so live prices are not blocked by the catch-up; the bar gate lives in run_fetch_prices
    price_scheduler.add_job(safe(run_fetch_prices), price_trigger, max_instances=1, coalesce=True, misfire_grace_time=60)
    # catch up the bars missed while the worker was down, also on weekends and holidays (the cron above only fires in session)
    price_scheduler.add_job(safe(run_fetch_prices), "interval", minutes=30, id="price_catch_up", max_instances=1,
                            coalesce=True, misfire_grace_time=None)
    price_scheduler.start()
    safe(run_fetch_prices)()
    safe(seed_universe)()
    # the first run backfills five years for the whole universe, which takes a while
    threading.Thread(target=safe(run_extended_prices), name="extended_prices", daemon=True).start()
    safe(run_corporate_actions)()
    safe(run_daily)()
    # next_run_time: tanpa ini fetch pertama baru 30 menit setelah worker start
    scheduler.add_job(safe(fetch_news_with_fallback), "interval", minutes=30,
                      next_run_time=datetime.now(timezone.utc))
    # misfire_grace_time=None: job yang terlewat saat laptop sleep tetap dijalankan begitu bangun
    scheduler.add_job(safe(run_daily), daily_trigger,
                      misfire_grace_time=None, coalesce=True)
    scheduler.add_job(safe(delete_stale_sessions), sessions_trigger, misfire_grace_time=None, coalesce=True)
    scheduler.add_job(safe(run_extended_prices), extended_trigger, misfire_grace_time=None, coalesce=True)
    scheduler.add_job(safe(run_corporate_actions), actions_trigger, misfire_grace_time=None, coalesce=True)
    scheduler.start()
