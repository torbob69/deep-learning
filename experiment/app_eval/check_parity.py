"""Cek apakah kode inference aplikasi menghasilkan prediksi yang sama dengan eksperimen (Twitter test set).

Jalankan dari folder app:
docker compose run --rm --no-deps -v ../experiment:/experiment -e PYTHONPATH=/app api python /experiment/app_eval/check_parity.py
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

from core.cleaning import clean_text
from ml.sentiment import score_texts

EXPERIMENT = Path(__file__).resolve().parent.parent
PREDICTIONS = EXPERIMENT / "preds" / "deberta-v3-base_E_combined_seed45_cw_ls0.1_tw_test.npy"
LABELS = ["negative", "positive", "neutral"]

data = pd.read_csv(EXPERIMENT / "dataset" / "TwitterFinancialNews" / "sent_valid.csv")
texts = []
for text in data["text"]:
    if clean_text(text) != "":
        texts.append(text)

expected = np.load(PREDICTIONS)
if len(texts) != len(expected):
    sys.exit(f"jumlah baris beda: {len(texts)} teks, {len(expected)} prediksi")

actual = []
for result in score_texts(texts):
    actual.append([result["p_neg"], result["p_pos"], result["p_neu"]])
actual = np.array(actual)

different = np.flatnonzero(actual.argmax(1) != expected.argmax(1))
gap = np.abs(actual - expected)
print(f"n={len(texts)} label berbeda={len(different)} selisih prob rata-rata={gap.mean():.5f} maks={gap.max():.4f}")
for index in different[:10]:
    print(f"  {LABELS[expected[index].argmax()]} -> {LABELS[actual[index].argmax()]}: {texts[index]}")

if len(different) > len(texts) * 0.005 or gap.mean() > 0.01:
    sys.exit("GAGAL: aplikasi tidak mereproduksi eksperimen")
print("LOLOS: aplikasi mereproduksi eksperimen")
