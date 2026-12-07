from apscheduler.schedulers.blocking import BlockingScheduler
from apscheduler.triggers.cron import CronTrigger

from worker.daily import fetch_news_with_fallback, run_daily
from worker.simulation import start_job_thread

scheduler = BlockingScheduler(timezone="America/New_York")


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
    safe(run_daily)()
    scheduler.add_job(safe(fetch_news_with_fallback), "interval", minutes=30)
    scheduler.add_job(safe(run_daily), CronTrigger(day_of_week="mon-fri", hour=9, minute=0))
    scheduler.start()
