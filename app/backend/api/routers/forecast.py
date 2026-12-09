from fastapi import APIRouter, Depends, HTTPException, Query

from api import queries, ratelimit
from api.deps import get_conn, ticker_path
from api.routers.live import live_for
from api.schemas import StoplossRequest
from core.forecast import kappa_for, sigma_hat
from core.price_range import cumulative_sigma, price_range
from core.simulator import simulate_log_paths, stop_touch_probability
from core.stoploss import stop_profiles
from core.z_history import HISTORY_ROWS, z_pool

router = APIRouter()

MODEL_DAYS = 21
LOW_ACCURACY_FROM = 21
NO_FORECAST = "forecast belum tersedia"
HIT_SCENARIOS = 5000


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


def latest_close(conn, ticker):
    # same row as price.close in GET /stocks/{ticker}; it can be on or after as_of_day
    rows = queries.last_prices(conn, ticker, 1)
    if not rows:
        return None, None
    return rows[0][0], float(rows[0][1])


@router.get("/stocks/{ticker}/range")
def stock_range(ticker: str = Depends(ticker_path), h: int = Query(default=5),
                level: float = Query(default=0.8), conn=Depends(get_conn)):
    if h not in (1, 5, 10, 21, 63):
        raise HTTPException(status_code=422, detail="h harus salah satu dari 1, 5, 10, 21, 63")
    if level not in (0.8, 0.95):
        raise HTTPException(status_code=422, detail="level harus 0.8 atau 0.95")
    as_of_day, kappa, sigmas = load_sigmas(conn, ticker, h)
    # the range stays anchored to the close the forecast was made from; its coverage was measured that way
    row = queries.close_before(conn, ticker, as_of_day)
    if row is None:
        raise HTTPException(status_code=404, detail="harga belum tersedia")
    p0_day, p0 = row[0], float(row[1])
    low, high = price_range(p0, sigmas, level)
    return {"ticker": ticker, "as_of_day": as_of_day, "p0": p0, "p0_day": p0_day, "h": h, "level": level,
            "kappa": kappa, "sigma_h": cumulative_sigma(sigmas), "low": round(low, 2),
            "high": round(high, 2), "low_accuracy": h >= LOW_ACCURACY_FROM}


def add_hit_probabilities(conn, ticker, as_of_day, sigmas, market_price, profiles):
    for profile in profiles:
        profile["hit_prob_1m"] = None
    if market_price is None:
        return
    try:
        z = z_pool([queries.history_rows(conn, ticker, as_of_day, HISTORY_ROWS)])
    except ValueError:
        return
    daily_sigmas = [[sigma] for sigma in sigmas]
    log_paths = simulate_log_paths(z, daily_sigmas, HIT_SCENARIOS, seed=0)[:, :, 0]
    # paths start at the market price (last close), which may differ from the user's entry price
    for profile in profiles:
        profile["hit_prob_1m"] = stop_touch_probability(log_paths, market_price, profile["stop_price"])


@router.post("/stoploss")
def stoploss(body: StoplossRequest, conn=Depends(get_conn)):
    ratelimit.stoploss_global.check("all")
    as_of_day, _, sigmas = load_sigmas(conn, body.ticker, MODEL_DAYS)
    p0_day, market_price = latest_close(conn, body.ticker)
    price_source, price_ts, fallback_reason = "close", None, "none"
    live = live_for(conn, body.ticker)
    if live is not None and not live["stale"]:
        market_price, p0_day = live["price"], live["session_day"]
        price_source, price_ts, fallback_reason = "live", live["ts"], None
    elif live is not None:
        fallback_reason = "stale"
    p0 = body.entry_price
    if p0 is None:
        p0 = market_price
    if p0 is None:
        raise HTTPException(status_code=404, detail="harga belum tersedia")
    profiles = stop_profiles(p0, sigmas[:5])
    add_hit_probabilities(conn, body.ticker, as_of_day, sigmas, market_price, profiles)
    return {"ticker": body.ticker, "as_of_day": as_of_day, "p0_day": p0_day, "entry_price": p0,
            "price_source": price_source, "price_ts": price_ts, "fallback_reason": fallback_reason,
            "sigma_5": cumulative_sigma(sigmas[:5]), "profiles": profiles}
