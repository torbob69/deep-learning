from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException

from api import queries, ratelimit
from api.deps import get_conn
from api.schemas import SimulationRequest

router = APIRouter()

MAX_QUEUED = 100
FAILED_MESSAGE = "simulasi gagal dijalankan"


@router.post("/simulations", status_code=201)
def create_simulation(body: SimulationRequest, conn=Depends(get_conn)):
    ratelimit.simulation_client.check(body.client_id)
    ratelimit.simulation_global.check("all")

    for item in body.portfolio:
        if not queries.stock_exists(conn, item.ticker):
            raise HTTPException(status_code=404, detail="saham tidak ditemukan: " + item.ticker)
    if queries.count_queued_jobs(conn) >= MAX_QUEUED:
        raise HTTPException(status_code=429, detail="antrean simulasi penuh, coba lagi nanti")

    portfolio = []
    for item in body.portfolio:
        portfolio.append({"ticker": item.ticker, "usd": item.usd})
    start_date = None
    if body.type == "backtest":
        start_date = body.start_date.isoformat()
    params = {"portfolio": portfolio, "horizon_days": body.horizon_days, "scenarios": body.scenarios,
              "start_date": start_date}
    return {"job_id": queries.insert_sim_job(conn, body.client_id, body.type, params)}


# no client_id check: the random uuid4 job id is the only secret, as in the PRD contract
@router.get("/simulations/{job_id}")
def get_simulation(job_id: UUID, conn=Depends(get_conn)):
    job = queries.get_sim_job(conn, job_id)
    if job is None:
        raise HTTPException(status_code=404, detail="simulasi tidak ditemukan")
    status, progress, result, error = job
    if status == "failed":
        # the worker only stores UserError text or the generic message
        error = error or FAILED_MESSAGE
    else:
        error = None
    return {"job_id": str(job_id), "status": status, "progress": progress, "result": result, "error": error}
