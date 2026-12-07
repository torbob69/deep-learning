import numpy as np

BLOCK_DAYS = 5
SIGMA_REF_DAYS = 20
MAX_HISTORY_DAYS = 756
PROGRESS_STEPS = 10


def standardized_returns(returns_days_by_stock, sigmas_days_by_stock):
    returns = np.asarray(returns_days_by_stock, dtype=float)
    sigmas = np.asarray(sigmas_days_by_stock, dtype=float)
    z_rows = []
    for t in range(SIGMA_REF_DAYS, len(returns)):
        sigma_ref = sigmas[t - SIGMA_REF_DAYS:t].mean(axis=0)
        z_rows.append(returns[t] / sigma_ref)
    z = np.array(z_rows)[-MAX_HISTORY_DAYS:]
    # arah harga tidak diprediksi: tanpa ini tren historis ikut terbawa ke simulasi
    finite = z[np.isfinite(z).all(axis=1)]
    return z - finite.mean(axis=0)


def simulate_log_paths(z_days_by_stock, sigma_hat_horizon_by_stock, n_scenarios=5000, seed=None, progress=None):
    z = np.asarray(z_days_by_stock, dtype=float)
    sigma_hat = np.asarray(sigma_hat_horizon_by_stock, dtype=float)
    horizon, n_stocks = sigma_hat.shape
    n_blocks = -(-horizon // BLOCK_DAYS)
    block_offsets = np.arange(BLOCK_DAYS)
    last_start = len(z) - BLOCK_DAYS

    rng = np.random.default_rng(seed)
    log_paths = np.empty((n_scenarios, horizon, n_stocks))
    chunk_size = -(-n_scenarios // PROGRESS_STEPS)
    for first in range(0, n_scenarios, chunk_size):
        size = min(chunk_size, n_scenarios - first)
        starts = rng.integers(0, last_start + 1, size=(size, n_blocks))
        day_index = (starts[:, :, None] + block_offsets).reshape(size, n_blocks * BLOCK_DAYS)[:, :horizon]
        daily_returns = z[day_index] * sigma_hat
        log_paths[first:first + size] = daily_returns.cumsum(axis=1)
        if progress:
            progress(round(100 * (first + size) / n_scenarios))
    return log_paths


def portfolio_values(log_paths_scenarios_by_horizon_by_stock, amounts_by_stock):
    amounts = np.asarray(amounts_by_stock, dtype=float)
    stock_values = amounts * np.exp(log_paths_scenarios_by_horizon_by_stock)
    values = stock_values.sum(axis=2)
    start = np.full((len(values), 1), amounts.sum())
    return np.hstack([start, values])


def summarize(log_paths_scenarios_by_horizon_by_stock, amounts_by_stock):
    log_paths = log_paths_scenarios_by_horizon_by_stock
    amounts = np.asarray(amounts_by_stock, dtype=float)
    start_value = amounts.sum()
    values = portfolio_values(log_paths, amounts)
    final = values[:, -1]
    returns = final / start_value - 1

    p5_return = np.percentile(returns, 5)
    worst = final <= np.percentile(final, 5)
    running_peak = np.maximum.accumulate(values, axis=1)
    max_drawdowns = (1 - values / running_peak).max(axis=1)

    fan = {}
    for name, q in [("p5", 5), ("p25", 25), ("p50", 50), ("p75", 75), ("p95", 95)]:
        fan[name] = np.percentile(values, q, axis=0).tolist()

    worst_stock_losses = amounts - amounts * np.exp(log_paths[worst, -1, :])
    mean_stock_losses = worst_stock_losses.mean(axis=0)
    total_loss = mean_stock_losses.sum()
    if total_loss > 0:
        risk_contribution = (mean_stock_losses / total_loss).tolist()
    else:
        risk_contribution = [0.0] * len(amounts)

    return {
        "start_value": float(start_value),
        "fan": fan,
        "median_final": float(np.median(final)),
        "prob_loss": float((final < start_value).mean()),
        "var_95": float(-p5_return),
        "cvar_95": float(-returns[returns <= p5_return].mean()),
        "median_max_drawdown": float(np.median(max_drawdowns)),
        "risk_contribution": risk_contribution,
    }


def stop_touch_probability(log_paths_scenarios_by_horizon_one_stock, p0, stop_price):
    prices = p0 * np.exp(log_paths_scenarios_by_horizon_one_stock)
    touched = prices.min(axis=1) <= stop_price
    return float(touched.mean())


def realized_result(log_paths_scenarios_by_horizon_by_stock, amounts_by_stock, actual_prices_days_by_stock):
    amounts = np.asarray(amounts_by_stock, dtype=float)
    prices = np.asarray(actual_prices_days_by_stock, dtype=float)
    realized_values = (amounts * prices / prices[0]).sum(axis=1)
    values = portfolio_values(log_paths_scenarios_by_horizon_by_stock, amounts)
    percentile = 100 * (values[:, -1] < realized_values[-1]).mean()
    return {"realized_values": realized_values.tolist(), "percentile": float(percentile)}
