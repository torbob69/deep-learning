import time

import numpy as np
import pytest

from core.simulator import (
    realized_result,
    simulate_log_paths,
    standardized_returns,
    stop_touch_probability,
    summarize,
)


def normal_z(days, stocks, seed=1):
    return np.random.default_rng(seed).standard_normal((days, stocks))


def test_standardized_returns_uses_previous_days_only():
    returns = np.full((30, 1), 0.02)
    sigmas = np.full((30, 1), 0.01)
    sigmas[25, 0] = 1.0
    z = standardized_returns(returns, sigmas)
    assert len(z) == 10
    assert z[5, 0] == pytest.approx(z[0, 0])  # t=25 itself is not in its own sigma_ref
    assert z[6, 0] < z[0, 0]


def test_standardized_returns_has_no_drift():
    returns = np.random.default_rng(1).normal(0.01, 0.02, (300, 2))
    z = standardized_returns(returns, np.full((300, 2), 0.02))
    assert z.mean(axis=0) == pytest.approx([0.0, 0.0], abs=1e-12)


def test_standardized_returns_keeps_three_years_at_most():
    z = standardized_returns(np.ones((1500, 2)), np.ones((1500, 2)))
    assert z.shape == (756, 2)


def test_same_seed_same_result():
    z = normal_z(300, 3)
    sigma_hat = np.full((21, 3), 0.02)
    a = simulate_log_paths(z, sigma_hat, 500, seed=7)
    b = simulate_log_paths(z, sigma_hat, 500, seed=7)
    c = simulate_log_paths(z, sigma_hat, 500, seed=8)
    assert np.array_equal(a, b)
    assert not np.array_equal(a, c)
    assert summarize(a, [100, 200, 300]) == summarize(b, [100, 200, 300])


def test_zero_z_gives_flat_fan():
    paths = simulate_log_paths(np.zeros((100, 2)), np.full((10, 2), 0.02), 200, seed=1)
    result = summarize(paths, [1000, 500])
    for values in result["fan"].values():
        assert np.allclose(values, 1500)
    assert result["median_final"] == 1500
    assert result["prob_loss"] == 0
    assert result["median_max_drawdown"] == 0


def test_known_sigma_gives_sensible_spread():
    z = normal_z(700, 1)
    sigma_hat = np.full((21, 1), 0.02)
    paths = simulate_log_paths(z, sigma_hat, 5000, seed=3)
    result = summarize(paths, [10000])
    final_sigma = 0.02 * np.sqrt(21)
    assert abs(result["median_final"] - 10000) < 300
    spread = np.log(result["fan"]["p95"][-1] / result["fan"]["p5"][-1])
    assert abs(spread - 2 * 1.645 * final_sigma) < 0.05
    assert 0.35 < result["prob_loss"] < 0.65
    assert result["var_95"] > 0
    assert result["cvar_95"] >= result["var_95"]
    assert len(result["fan"]["p50"]) == 22


def test_same_dates_for_all_stocks():
    one = normal_z(200, 1)
    z = np.hstack([one, one])
    paths = simulate_log_paths(z, np.full((12, 2), 0.02), 300, seed=2)
    assert np.allclose(paths[:, :, 0], paths[:, :, 1])


def test_blocks_are_five_consecutive_days():
    z = np.arange(100, dtype=float).reshape(100, 1)
    paths = simulate_log_paths(z, np.ones((10, 1)), 50, seed=4)
    daily = np.diff(paths[:, :, 0], axis=1, prepend=0)
    assert np.all(np.diff(daily[:, 0:5], axis=1) == 1)
    assert np.all(np.diff(daily[:, 5:10], axis=1) == 1)


def test_risk_contribution_points_at_riskier_stock():
    z = normal_z(400, 2)
    sigma_hat = np.column_stack([np.full(21, 0.05), np.full(21, 0.005)])
    paths = simulate_log_paths(z, sigma_hat, 2000, seed=5)
    contribution = summarize(paths, [1000, 1000])["risk_contribution"]
    assert contribution[0] > 0.8
    assert abs(sum(contribution) - 1) < 1e-9


def test_stop_touch_probability():
    z = normal_z(300, 1)
    paths = simulate_log_paths(z, np.full((21, 1), 0.02), 1000, seed=6)
    assert stop_touch_probability(paths[:, :, 0], 100, 0) == 0
    assert stop_touch_probability(paths[:, :, 0], 100, 200) == 1
    middle = stop_touch_probability(paths[:, :, 0], 100, 95)
    assert 0 < middle < 1


def test_realized_result():
    paths = simulate_log_paths(normal_z(300, 1), np.full((5, 1), 0.02), 1000, seed=9)
    flat = realized_result(paths, [1000], [[50], [50], [50], [50], [50], [50]])
    assert flat["realized_values"] == [1000] * 6
    assert 30 < flat["percentile"] < 70
    crash = realized_result(paths, [1000], [[50], [40], [30], [20], [10], [5]])
    assert crash["percentile"] == 0
    boom = realized_result(paths, [1000], [[50], [60], [70], [80], [90], [500]])
    assert boom["percentile"] == 100


def test_progress_ends_at_100():
    calls = []
    simulate_log_paths(normal_z(100, 1), np.full((5, 1), 0.02), 1000, seed=1, progress=calls.append)
    assert len(calls) == 10
    assert calls == sorted(calls)
    assert calls[-1] == 100


def test_timing_5000_scenarios_63_days_10_stocks():
    z = normal_z(756, 10)
    sigma_hat = np.full((63, 10), 0.02)
    started = time.perf_counter()
    paths = simulate_log_paths(z, sigma_hat, 5000, seed=1)
    summarize(paths, [1000] * 10)
    elapsed = time.perf_counter() - started
    print(f"5000x63x10 took {elapsed:.2f}s")
    assert elapsed < 10
