"""Grafik laporan dari CSV keluaran evaluate_app.py. Jalankan dari folder ini dengan venv experiment."""
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

BLUE, INK, MUTED, GRID = "#2a78d6", "#0b0b0b", "#52514e", "#e5e4e0"
plt.rcParams.update({"axes.edgecolor": GRID, "axes.labelcolor": MUTED, "xtick.color": MUTED, "ytick.color": MUTED,
                     "text.color": INK, "axes.spines.top": False, "axes.spines.right": False,
                     "axes.grid": True, "grid.color": GRID, "axes.axisbelow": True, "figure.facecolor": "#fcfcfb",
                     "axes.facecolor": "#fcfcfb"})

kappa = pd.read_csv("kappa.csv", parse_dates=["valid_from"])
fig, ax = plt.subplots(figsize=(9, 3.6))
ax.step(kappa.valid_from, kappa.kappa, where="post", color=BLUE, linewidth=2)
ax.axhline(1.37, color=MUTED, linewidth=1, linestyle="--")
ax.annotate("nilai awal 1,37", (kappa.valid_from.iloc[-1], 1.37), ha="right", va="bottom", color=MUTED, fontsize=9)
ax.set_title("Faktor koreksi κ per minggu (jendela 60 hari bursa)", loc="left")
ax.set_ylabel("κ")
fig.tight_layout()
fig.savefig("kappa.png", dpi=160)

sentiment = pd.read_csv("sentiment_daily.csv")
sentiment = sentiment[sentiment.n > 0]
names = {"backfill_benzinga": "Backfill: Finnhub Benzinga (10 Des 2025 – 28 Apr 2026)",
         "live_alpaca": "Alpaca (sejak 29 Apr 2026)"}
fig, axes = plt.subplots(2, 1, figsize=(9, 5.4), sharex=True, sharey=True)
bins = np.linspace(-1, 1, 41)
for ax, (source, title) in zip(axes, names.items()):
    values = sentiment[sentiment.source == source].s
    ax.hist(values, bins=bins, weights=np.full(len(values), 100 / len(values)), color=BLUE, edgecolor="#fcfcfb")
    for threshold in (-0.15, 0.15):
        ax.axvline(threshold, color=INK, linewidth=1, linestyle="--")
    ax.set_title(f"{title}, n = {len(values):,}", loc="left", fontsize=10)
    ax.set_ylabel("% saham-hari")
axes[1].set_xlabel("S harian (hanya hari ber-berita); garis putus-putus = ambang badge ±0,15")
fig.tight_layout()
fig.savefig("sentiment_distribution.png", dpi=160)
