from fastapi import APIRouter, Depends, HTTPException, Query

from api import queries
from api.deps import get_conn, ticker_path
from api.schemas import StoplossRequest
from core.forecast import kappa_for, sigma_hat
from core.price_range import cumulative_sigma, price_range
from core.stoploss import stop_profiles

router = APIRouter()

MODEL_DAYS = 21
LOW_ACCURACY_FROM = 21
NO_FORECAST = "forecast belum tersedia"


def load_sigmas(conn, ticker, h):
    if not queries.stock_exists(conn, ticker):
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")
    as_of_day = queries.latest_as_of_day(conn, ticker)
    if as_of_day is None:
        raise HTTPException(status_code=404, detail=NO_FORECAST)
    model_h = min(h, MODEL_DAYS)
    q50 = queries.forecast_q50(conn, ticker, as_of_day, model_h)
    for day_h in range(1, model_h + 1):
        if day_h not in q50:
            raise HTTPException(status_code=404, detail=NO_FORECAST)
    kappa = kappa_for(as_of_day, queries.kappa_fits(conn))
    sigmas = []
    for day_h in range(1, model_h + 1):
        sigmas.append(sigma_hat(q50[day_h], kappa))
    if h > MODEL_DAYS:
        history = queries.sigma_history(conn, ticker, as_of_day)
        if not history:
            raise HTTPException(status_code=404, detail="histori volatilitas belum tersedia")
        mean_sigma = sum(history) / len(history)
        for _ in range(h - MODEL_DAYS):
            sigmas.append(mean_sigma)
    return as_of_day, kappa, sigmas


def previous_close(conn, ticker, as_of_day):
    row = queries.close_before(conn, ticker, as_of_day)
    if row is None:
        raise HTTPException(status_code=404, detail="harga belum tersedia")
    return float(row[1])


@router.get("/stocks/{ticker}/range")
def stock_range(ticker: str = Depends(ticker_path), h: int = Query(default=5),
                level: float = Query(default=0.8), conn=Depends(get_conn)):
    if h not in (1, 5, 10, 21, 63):
        raise HTTPException(status_code=422, detail="h harus salah satu dari 1, 5, 10, 21, 63")
    if level not in (0.8, 0.95):
        raise HTTPException(status_code=422, detail="level harus 0.8 atau 0.95")
    as_of_day, kappa, sigmas = load_sigmas(conn, ticker, h)
    p0 = previous_close(conn, ticker, as_of_day)
    low, high = price_range(p0, sigmas, level)
    return {"ticker": ticker, "as_of_day": as_of_day, "p0": p0, "h": h, "level": level,
            "kappa": kappa, "sigma_h": cumulative_sigma(sigmas), "low": round(low, 2),
            "high": round(high, 2), "low_accuracy": h >= LOW_ACCURACY_FROM}


@router.post("/stoploss")
def stoploss(body: StoplossRequest, conn=Depends(get_conn)):
    as_of_day, _, sigmas = load_sigmas(conn, body.ticker, 5)
    p0 = body.entry_price
    if p0 is None:
        p0 = previous_close(conn, body.ticker, as_of_day)
    return {"ticker": body.ticker, "as_of_day": as_of_day, "entry_price": p0,
            "sigma_5": cumulative_sigma(sigmas), "profiles": stop_profiles(p0, sigmas)}
