import math

import numpy as np

from core.errors import UserError
from core.simulator import BLOCK_DAYS, MAX_HISTORY_DAYS, SIGMA_REF_DAYS, standardized_returns

HISTORY_ROWS = MAX_HISTORY_DAYS + SIGMA_REF_DAYS + 1


def z_pool(rows_per_stock):
    """rows_per_stock: per saham, list (day, close, sigma) urut naik. Hanya hari yang dimiliki semua saham."""
    returns_by_day = []
    for rows in rows_per_stock:
        by_day = {}
        for previous, current in zip(rows, rows[1:]):
            by_day[current[0]] = (math.log(float(current[1]) / float(previous[1])), float(current[2]))
        returns_by_day.append(by_day)
    common = set(returns_by_day[0])
    for by_day in returns_by_day[1:]:
        common &= set(by_day)
    if len(common) < SIGMA_REF_DAYS + BLOCK_DAYS:
        raise UserError("histori harga belum cukup")
    returns = []
    sigmas = []
    for day in sorted(common):
        returns.append([by_day[day][0] for by_day in returns_by_day])
        sigmas.append([by_day[day][1] for by_day in returns_by_day])
    z = standardized_returns(returns, sigmas)
    z = z[np.isfinite(z).all(axis=1)]
    if len(z) < BLOCK_DAYS:
        raise UserError("histori harga belum cukup")
    return z
