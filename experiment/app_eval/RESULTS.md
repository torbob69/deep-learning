# Evaluasi pada data aplikasi (7 Des 2026)

Sumber: database aplikasi setelah backfill. Skrip: `evaluate_app.py` (angka dan CSV), `plot.py` (grafik).

**Batasan yang harus ikut ditulis:** hanya sekitar 11 bulan (mulai 12 Jan 2026, saat κ pertama tersedia). Jendela antar tanggal mulai tumpang tindih dan 50 saham bergerak bersama, jadi sampel independennya jauh lebih sedikit daripada kolom n. κ dan konfigurasi dipilih dari eksperimen pada periode yang sebagian sama.

## 1. Coverage rentang harga (PLAN 6.8)

| Horizon (hari bursa) | n | Rentang 80% | Rentang 95% | Di bawah / di atas rentang 80% |
|---|---|---|---|---|
| 1 | 11.350 | 86,0% | 95,9% | 6,7% / 7,3% |
| 5 | 11.150 | 84,5% | 95,6% | 7,2% / 8,2% |
| 10 | 10.900 | 83,5% | 95,3% | 7,0% / 9,6% |
| 21 | 10.350 | 81,7% | 94,3% | 6,8% / 11,5% |
| 63 | 8.250 | 83,6% | 96,4% | 5,7% / 10,7% |

- Rentang 95% mendekati nominal. Rentang 80% sedikit terlalu lebar (82–86%).
- PLAN 6.8 menyebut coverage 1 bulan 72% (test 1 Sep – 4 Des 2026). Di periode penuh ini 81,7%. Hasil bergantung pada periode, jadi catatan "kurang akurat" untuk 1 bulan sebaiknya tetap ada.

## 2. Coverage simulator (PLAN 6.10, drift sekitar nol)

Mulai tiap minggu, 30 portofolio acak per tanggal (15 berisi 1 saham, 15 berisi 5 saham), 2.000 skenario, seed 0.

| Horizon | Saham | n | Di dalam p5–p95 (nominal 90%) | Di dalam p25–p75 (nominal 50%) | Di bawah p5 | Di atas p95 |
|---|---|---|---|---|---|---|
| 21 | 1 | 645 | 93,2% | 58,1% | 1,2% | 5,6% |
| 21 | 5 | 645 | 96,6% | 64,8% | 0,5% | 2,9% |
| 63 | 1 | 510 | 96,5% | 59,8% | 1,0% | 2,5% |
| 63 | 5 | 510 | 96,5% | 70,2% | 0,0% | 3,5% |

- Simulator **terlalu lebar (konservatif)**, terutama untuk portofolio dan horizon panjang.
- Hasil asli jauh lebih jarang jatuh di bawah p5 daripada 5%, jadi VaR 95% cenderung melebih-lebihkan risiko di periode ini.

## 3. Akurasi forecast volatilitas (QLIKE, lebih kecil lebih baik)

| | chronos2+s × κ | EWMA (λ = 0,94) |
|---|---|---|
| Semua h (1–21) | 0,480 | 0,502 |
| h = 1 | 0,433 | 0,459 |

Chronos lebih baik di 11 dari 13 bulan (kalah di Mar 2026 dan awal Des 2026).

## 4. Faktor koreksi κ

![kappa](kappa.png)

Rentang 1,17–1,57. Nilai di atas 1,5 hanya pada Feb–Mar 2026.

## 5. Sentimen: backfill vs Alpaca, dan ambang badge

![sentimen](sentiment_distribution.png)

| Hari ber-berita | Backfill (Finnhub Benzinga) | Alpaca |
|---|---|---|
| Rata-rata S | 0,095 | −0,002 |
| Median S | −0,021 | −0,034 |
| Rata-rata jumlah berita | 3,16 | 2,69 |
| Badge positif / netral / negatif (±0,15) | 34% / 50% / 16% | 22% / 59% / 19% |

33% saham-hari tidak punya berita sama sekali.

- Kedua sumber **tidak sebanding**: backfill lebih condong positif.
- **Ambang badge ±0,15 dipertahankan.** Pada data Alpaca (yang dipakai ke depan) hasilnya cukup seimbang, dan menaikkan ke 0,2 atau 0,3 hanya menggeser beberapa persen.

## 6. Biaya komputasi inference (RTX 4060 Laptop)

| Ukuran | Nilai |
|---|---|
| DeBERTa, 1.000 headline | 1,9 detik |
| Chronos-2, 50 saham × 21 hari (setelah model dimuat) | 0,15 detik |
| VRAM puncak, kedua model | 1,4 GB |

Biaya training model sentimen ada di `experiment/REPORT.md`, tidak diukur ulang di sini.
