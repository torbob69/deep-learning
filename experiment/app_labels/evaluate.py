"""Bandingkan label pembanding dengan prediksi DeBERTa. Jalankan dari experiment/app_labels."""
import csv
from collections import Counter

LABELS = ["negative", "neutral", "positive"]
rows = list(csv.DictReader(open("labels_100.csv", encoding="utf-8")))
pairs = [(r["label"], r["model_label"]) for r in rows]
confusion = Counter(pairs)
accuracy = sum(a == b for a, b in pairs) / len(pairs)
f1_scores = []
for label in LABELS:
    hit = confusion[(label, label)]
    predicted = sum(1 for _, p in pairs if p == label)
    actual = sum(1 for a, _ in pairs if a == label)
    f1 = 2 * hit / (predicted + actual) if predicted + actual else 0.0
    f1_scores.append(f1)
    print(f"{label:9s} label={actual:3d} model={predicted:3d} f1={f1:.3f}")
print(f"n={len(pairs)} accuracy={accuracy:.3f} macro_f1={sum(f1_scores) / len(f1_scores):.3f}")
print("confusion (label -> model):", {f"{a}->{b}": n for (a, b), n in sorted(confusion.items())})
