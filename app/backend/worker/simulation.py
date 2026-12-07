import json
import logging
import threading
import time

import psycopg
from sqlalchemy import text

from api import queries
from core.errors import UserError
from core.forecast import kappa_for, sigma_hat
from core.simulator import simulate_log_paths, summarize
from core.z_history import HISTORY_ROWS, z_pool
from db.session import engine, listen_dsn
from worker.news import write_event

logger = logging.getLogger("volty.worker")

POLL_SECONDS = 5
MODEL_DAYS = 21
FAILED_MESSAGE = "simulasi gagal dijalankan"


def requeue_stale_jobs():
    with engine.begin() as conn:
        return conn.execute(text("""
            update sim_jobs set status = 'queued', progress = 0, started_at = null
            where status = 'running' and started_at < now() - interval '5 minutes'
        """)).rowcount


def claim_job():
    with engine.begin() as conn:
        return conn.execute(text("""
            update sim_jobs set status = 'running', started_at = now()
            where id = (select id from sim_jobs where status = 'queued'
                        order by created_at for update skip locked limit 1)
            returning id, type, params
        """)).first()


def set_progress(job_id, percent):
    with engine.begin() as conn:
        conn.execute(text("update sim_jobs set progress = :p where id = :id"), {"p": percent, "id": job_id})
        write_event(conn, "sim.progress", {"job_id": str(job_id), "progress": percent})


def finish_job(job_id, result):
    with engine.begin() as conn:
        conn.execute(text("""
            update sim_jobs set status = 'done', progress = 100, result = cast(:result as jsonb),
                finished_at = now() where id = :id
        """), {"result": json.dumps(result, allow_nan=False), "id": job_id})
        write_event(conn, "sim.done", {"job_id": str(job_id), "status": "done"})


def fail_job(job_id, message):
    with engine.begin() as conn:
        conn.execute(text("""
            update sim_jobs set status = 'failed', error = :error, finished_at = now() where id = :id
        """), {"error": message[:500], "id": job_id})
        write_event(conn, "sim.done", {"job_id": str(job_id), "status": "failed"})


def load_forward_inputs(tickers, horizon):
    """Return (rows histori per saham, sigma_hat horizon x saham)."""
    model_days = min(horizon, MODEL_DAYS)
    with engine.connect() as conn:
        latest = []
        for ticker in tickers:
            day = queries.latest_as_of_day(conn, ticker)
            if day is None:
                raise UserError("forecast belum tersedia untuk " + ticker)
            latest.append(day)
        as_of_day = min(latest)
        kappa = kappa_for(as_of_day, queries.kappa_fits(conn))
        histories = []
        columns = []
        for ticker in tickers:
            q50 = queries.forecast_q50(conn, ticker, as_of_day, model_days)
            column = []
            for h in range(1, model_days + 1):
                if h not in q50:
                    raise UserError("forecast belum lengkap untuk " + ticker)
                column.append(sigma_hat(q50[h], kappa))
            if horizon > MODEL_DAYS:
                last_year = queries.sigma_history(conn, ticker, as_of_day)
                if not last_year:
                    raise UserError("histori volatilitas belum tersedia untuk " + ticker)
                column += [sum(last_year) / len(last_year)] * (horizon - MODEL_DAYS)
            columns.append(column)
            histories.append(queries.history_rows(conn, ticker, as_of_day, HISTORY_ROWS))
    sigma_hats = [list(row) for row in zip(*columns)]
    return histories, sigma_hats


def run_forward(params, progress):
    tickers = [item["ticker"] for item in params["portfolio"]]
    amounts = [item["usd"] for item in params["portfolio"]]
    histories, sigma_hats = load_forward_inputs(tickers, params["horizon_days"])
    z = z_pool(histories)
    progress(10)
    log_paths = simulate_log_paths(z, sigma_hats, params["scenarios"],
                                   progress=lambda percent: progress(10 + percent * 8 // 10))
    metrics = summarize(log_paths, amounts)
    fan = metrics.pop("fan")
    return {"fan": fan, "metrics": metrics}


def run_job(job_id, job_type, params):
    reported = [0]

    def progress(percent):
        percent = min(int(percent), 99)
        if percent > reported[0]:
            reported[0] = percent
            set_progress(job_id, percent)

    try:
        if job_type == "backtest":
            from worker.backtest import run_backtest

            result = run_backtest(params, progress)
        else:
            result = run_forward(params, progress)
        finish_job(job_id, result)
    except Exception as exc:
        logger.exception("simulation job %s failed", job_id)
        fail_job(job_id, str(exc) if isinstance(exc, UserError) else FAILED_MESSAGE)


def run_next_job():
    job = claim_job()
    if job is None:
        return False
    run_job(job[0], job[1], job[2])
    return True


def job_loop():
    while True:
        try:
            with psycopg.connect(listen_dsn(), autocommit=True) as listener:
                listener.execute("listen job_created")
                while True:
                    requeue_stale_jobs()
                    while run_next_job():
                        pass
                    # the timeout doubles as the polling fallback
                    for _ in listener.notifies(timeout=POLL_SECONDS, stop_after=1):
                        pass
        except Exception:
            logger.exception("simulation loop failed, retrying")
            time.sleep(POLL_SECONDS)


def start_job_thread():
    thread = threading.Thread(target=job_loop, name="simulation_jobs", daemon=True)
    thread.start()
    return thread
