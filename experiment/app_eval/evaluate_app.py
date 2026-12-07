"""Evaluasi data aplikasi (hanya membaca database). Dijalankan di container worker:
docker compose run --rm --no-deps -v "<repo>/backend:/app:ro" -v "<repo>/experiment/app_eval:/out" worker python /out/evaluate_app.py
"""
import sys
import time
from datetime import date

sys.path.insert(0, "/app")

import numpy as np
import pandas as pd

from core.price_range import Z
from db.session import engine
from worker.backtest import run_backtest

OUT = "/out"
FIRST_START = pd.Timestamp("2026-01-12")
ALPACA_FROM = pd.Timestamp("2026-04-29")

prices = pd.read_sql("select ticker, day, close from prices_daily where day >= '2024-01-01'", engine, parse_dates=["day"])
vol = pd.read_sql("select ticker, day, sigma from vol_daily where day >= '2024-01-01'", engine, parse_dates=["day"])
forecasts = pd.read_sql("select ticker, as_of_day, h, q50 from vol_forecasts", engine, parse_dates=["as_of_day"])
kappa = pd.read_sql("select valid_from, kappa, n_obs from kappa_fits order by 1", engine, parse_dates=["valid_from"])
sentiment = pd.read_sql("select ticker, day, s, n from sentiment_daily", engine, parse_dates=["day"])
kappa.to_csv(f"{OUT}/kappa.csv", index=False)

# 1. coverage rentang harga
rows = []
by_ticker = {t: g.sort_values("day").reset_index(drop=True) for t, g in prices.groupby("ticker")}
sigma_by_ticker = {t: g.set_index("day")["sigma"].sort_index() for t, g in vol.groupby("ticker")}
kappa_days = kappa["valid_from"].values
for (ticker, as_of), group in forecasts[forecasts.as_of_day >= FIRST_START].groupby(["ticker", "as_of_day"]):
    px = by_ticker[ticker]
    index = px.day.searchsorted(as_of)
    factor = kappa["kappa"].iloc[np.searchsorted(kappa_days, as_of.to_datetime64(), side="right") - 1]
    daily = list(factor * group.sort_values("h")["q50"].values)
    past = sigma_by_ticker[ticker]
    long_run = past[past.index < as_of].tail(252).mean()
    p0 = px.close.iloc[index - 1]
    for horizon in [1, 5, 10, 21, 63]:
        if index + horizon - 1 >= len(px):
            continue
        sigmas = (daily + [long_run] * 42)[:horizon]
        sigma_h = np.sqrt(np.sum(np.square(sigmas)))
        move = np.log(float(px.close.iloc[index + horizon - 1]) / float(p0))
        for level, z in Z.items():
            rows.append((horizon, level, abs(move) <= z * sigma_h, move < -z * sigma_h, move > z * sigma_h))
coverage = pd.DataFrame(rows, columns=["horizon", "level", "inside", "below", "above"])
table = coverage.groupby(["horizon", "level"]).agg(n=("inside", "size"), inside=("inside", "mean"),
                                                   below=("below", "mean"), above=("above", "mean")).reset_index()
table.to_csv(f"{OUT}/coverage_range.csv", index=False)
print("COVERAGE RENTANG HARGA\n", table.round(3).to_string(index=False), flush=True)

# 2. coverage simulator lewat backtest, mulai tiap Senin
starts = sorted(forecasts.as_of_day[forecasts.as_of_day >= FIRST_START].unique())
starts = [pd.Timestamp(d) for d in starts]
weekly = [d for i, d in enumerate(starts) if i == 0 or d.isocalendar()[1] != starts[i - 1].isocalendar()[1]]
tickers = sorted(by_ticker)
random = np.random.default_rng(0)
rows = []
for horizon in [21, 63]:
    for start in weekly:
        for number in range(30):
            size = 1 if number < 15 else 5
            chosen = [str(t) for t in random.choice(tickers, size=size, replace=False)]
            params = {"portfolio": [{"ticker": t, "usd": 10000 / size} for t in chosen], "horizon_days": horizon,
                      "scenarios": 2000, "start_date": str(start.date()), "seed": 0}
            try:
                result = run_backtest(params, lambda percent: None)
            except ValueError:
                continue
            rows.append((horizon, size, start.date(), result["actual"]["percentile"]))
    print("backtest horizon", horizon, "selesai", flush=True)
sim = pd.DataFrame(rows, columns=["horizon", "stocks", "start", "percentile"])
sim.to_csv(f"{OUT}/backtest_percentiles.csv", index=False)
summary = sim.groupby(["horizon", "stocks"])["percentile"].agg(
    n="size", inside_90=lambda p: p.between(5, 95).mean(), inside_50=lambda p: p.between(25, 75).mean(),
    below_p5=lambda p: (p < 5).mean(), above_p95=lambda p: (p > 95).mean(), median="median").reset_index()
summary.to_csv(f"{OUT}/coverage_simulator.csv", index=False)
print("COVERAGE SIMULATOR\n", summary.round(3).to_string(index=False), flush=True)

# 3. sebaran S dan ambang badge
news = sentiment[sentiment.n > 0].copy()
news["source"] = np.where(news.day < ALPACA_FROM, "backfill_benzinga", "live_alpaca")
sentiment.assign(source=np.where(sentiment.day < ALPACA_FROM, "backfill_benzinga", "live_alpaca")).to_csv(
    f"{OUT}/sentiment_daily.csv", index=False)
stats = news.groupby("source")["s"].describe().round(3)
print("SEBARAN S (hari ber-berita)\n", stats.to_string())
print("porsi saham-hari tanpa berita", (sentiment.n == 0).mean().round(3), "| rata-rata n", news.groupby("source").n.mean().round(2).to_dict())
for threshold in [0.1, 0.15, 0.2, 0.3]:
    shares = news.groupby("source")["s"].agg(positive=lambda s: (s >= threshold).mean(),
                                             negative=lambda s: (s <= -threshold).mean()).round(3)
    print("ambang", threshold, shares.to_dict("index"))
print("kuantil S 20/40/60/80", news.s.quantile([0.2, 0.4, 0.6, 0.8]).round(3).tolist())

# 4. biaya komputasi
import torch

from ml.sentiment import score_texts
from worker.forecast import forecast_days, load_inputs, build_context
from ml.chronos import predict

texts = pd.read_sql("select title from headlines limit 1000", engine)["title"].tolist()
score_texts(texts[:8])
begin = time.time(); score_texts(texts); deberta = time.time() - begin
vol_inputs, sentiment_inputs = load_inputs()
as_of, previous = date(2026, 12, 4), date(2026, 12, 3)
context = build_context(as_of, previous, vol_inputs, sentiment_inputs)
predict(context)
begin = time.time(); predict(context); chronos = time.time() - begin
cost = pd.DataFrame([("DeBERTa, 1000 headline (detik)", deberta), ("Chronos-2, 50 saham x 21 hari (detik)", chronos),
                     ("VRAM puncak (GB)", torch.cuda.max_memory_allocated() / 1e9)], columns=["ukuran", "nilai"])
cost.to_csv(f"{OUT}/compute_cost.csv", index=False)
print("BIAYA\n", cost.round(3).to_string(index=False))
