from sqlalchemy import text

from core.forecast import MIN_TARGET_DAYS, fit_kappa
from db.session import engine
from ml.chronos import CONFIG
from worker.calendar import trading_days

WINDOW = 60
MAX_H = 21


def fit_week(day, calendar):
    index = calendar.index(day)
    window_start, window_end = calendar[index - WINDOW], calendar[index - 1]
    position = {d: i for i, d in enumerate(calendar)}
    with engine.connect() as conn:
        sigma = {}
        for ticker, d, value in conn.execute(text(
                "select ticker, day, sigma from vol_daily where day between :a and :b"),
                {"a": window_start, "b": window_end}):
            sigma[(ticker, d)] = float(value)
        forecasts = conn.execute(text(
            """select ticker, as_of_day, h, q50 from vol_forecasts
               where config = :c and as_of_day >= :a and as_of_day < :d"""),
            {"c": CONFIG, "a": calendar[index - WINDOW - MAX_H], "d": day}).all()
    pairs = []
    target_days = set()
    for ticker, as_of_day, h, q50 in forecasts:
        target_index = position[as_of_day] + h - 1
        if target_index >= index:
            continue
        target = calendar[target_index]
        if window_start <= target <= window_end and (ticker, target) in sigma:
            pairs.append((sigma[(ticker, target)], float(q50)))
            target_days.add(target)
    if len(target_days) < MIN_TARGET_DAYS:
        return None
    kappa = fit_kappa(pairs)
    with engine.begin() as conn:
        conn.execute(text(
            """insert into kappa_fits (valid_from, kappa, n_obs, window_start, window_end)
               values (:d, :k, :n, :a, :b)
               on conflict (valid_from) do update set kappa = excluded.kappa, n_obs = excluded.n_obs,
                   window_start = excluded.window_start, window_end = excluded.window_end"""),
            {"d": day, "k": kappa, "n": len(pairs), "a": window_start, "b": window_end})
    return kappa
