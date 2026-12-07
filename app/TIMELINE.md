# Timeline 14 hari: volty

Periode: **Senin 7 Des – Minggu 20 Des 2026**. Eksperimen sentimen dan volatilitas sudah selesai (`experiment/REPORT.md`), jadi 14 hari ini untuk aplikasi, laporan, dan demo.

Peran (sesuaikan dengan nama anggota tim):
- **BE**: backend (FastAPI, worker, PostgreSQL)
- **FE**: Flutter
- **ML**: model, laporan, evaluasi

Setiap bab punya target akhir yang harus tercapai sebelum bab berikutnya dianggap aman. Kalau satu bab terlambat lebih dari 1 hari, potong scope sesuai bagian "Kalau terlambat".

---

## Bab 1. Fondasi (H1–H2, 7–8 Des)

| Peran | Pekerjaan |
|---|---|
| BE | `docker-compose.yaml` (db, api, worker), skema dan migrasi Alembic (ARCH 7, termasuk `kappa_fits` dan `headlines.provider`), `.env.example`. Modul `core/` (6.1, 6.2, 6.4, 6.6, 6.7 κ, 6.8, 6.9) beserta unit test dari contoh angka di PLAN. |
| FE | Proyek Flutter (web + Android), routing 4 halaman, tema dari `DESIGN.md`, banner disclaimer, API client dengan data mock sesuai kontrak `PRD.md` §5. |
| ML | Siapkan folder model DeBERTa untuk `MODEL_DIR`, catat revisi Chronos-2 untuk `CHRONOS_REVISION`. Lengkapi bahan rubrik model sentimen: kurva loss per epoch, error analysis, biaya komputasi. |

**Target akhir:** `docker compose up` menyalakan db + api kosong; `pytest` untuk `core/` lolos; Flutter tampil dengan data mock.

## Bab 2. Pipeline data (H3–H5, 9–11 Des)

| Peran | Pekerjaan |
|---|---|
| BE | Fetch berita Alpaca (+ cadangan Finnhub Benzinga), skor DeBERTa, `sentiment_daily`, sentimen live 8 jam. Job harian 09:00 NY (harga → σ → κ → Chronos-2). Catch-up. Backfill (ARCH 4.7) lalu jalankan sekali. |
| FE | Halaman Cek Headline lengkap (mock), komponen badge sentimen, kartu sektor. |
| ML | Cek kewajaran hasil backfill: QLIKE `chronos2+s` × κ vs EWMA, κ di kisaran 1,1–1,5, bandingkan dengan REPORT 9.12. Labeli 100 headline Alpaca untuk mengukur akurasi model di data aplikasi (PLAN §10). |

**Target akhir:** database terisi sejak 10 Des 2025 (berita, S, harga, forecast, κ); job harian berjalan sendiri.

## Bab 3. API baca dan Cek Headline (H5–H6, 11–12 Des)

| Peran | Pekerjaan |
|---|---|
| BE | Endpoint baca (ARCH 8): `/stocks`, `/news/today`, `/sectors/today`, `/stocks/{ticker}`, sentimen, `/headline/check`, `/feedback/label`, `/health`. Rate limit dan batas input. `security-audit` untuk `/headline/check`. |
| FE | Sambungkan Cek Headline dan Berita Hari Ini ke API asli. |
| ML | Mulai bab laporan: metodologi dan hasil eksperimen (REPORT §1–9 diringkas). |

**Target akhir:** Cek Headline dan Berita Hari Ini jalan end-to-end di localhost.

## Bab 4. Detail Saham: rentang harga dan stop-loss (H7–H8, 13–14 Des)

| Peran | Pekerjaan |
|---|---|
| BE | `/stocks/{ticker}/range`, `/stocks/{ticker}/prices`, meter volatilitas, `POST /stoploss` (peluang tersentuh menyusul di Bab 5). |
| FE | Halaman Detail Saham: grafik harga + rentang, badge harian dan live, grafik sentimen 30 hari, meter volatilitas, kalkulator stop-loss, keterangan waktu forecast. |
| ML | Bagian laporan Chronos-2 (arsitektur, pretraining, keterbatasan: REPORT 9.9), tabel QLIKE/MSE/coverage. |

**Target akhir:** fitur 1–4 bisa didemokan di localhost.

## Bab 5. Simulator dan WebSocket (H9–H10, 15–16 Des)

| Peran | Pekerjaan |
|---|---|
| BE | `core/simulator.py` (block bootstrap), `sim_jobs` + worker, tabel `events` + `LISTEN/NOTIFY` + `/ws`, peluang stop tersentuh. `security-audit` untuk `/simulations` dan `/ws`. |
| FE | Halaman Simulator: input portofolio, progress bar, fan chart, metrik. Fallback polling. |
| ML | Draf slide demo dan AI Usage Log. |

**Target akhir:** simulasi forward 5.000 skenario jalan dari Flutter dengan progress real-time.

## Bab 6. Backtest dan deploy (H11–H12, 17–18 Des)

| Peran | Pekerjaan |
|---|---|
| BE | Mode backtest (forecast + κ pada tanggal mulai, jalur nilai sebenarnya). Cloudflare Tunnel, `pg_dump` cadangan. |
| FE | Toggle backtest, garis hasil sebenarnya. Deploy Flutter web ke Vercel, build APK. |
| ML | Jalankan backtest dari banyak tanggal mulai untuk coverage rentang 80% (evaluasi dunia nyata, PLAN 8). |

**Target akhir:** aplikasi bisa dibuka dari HP lewat data seluler (web dan APK).

## Bab 7. Uji, laporan, demo (H13–H14, 19–20 Des)

| Peran | Pekerjaan |
|---|---|
| Semua | Uji end-to-end lewat tunnel (ARCH 13), user testing singkat 3–5 orang, perbaikan bug. |
| ML | Finalisasi laporan (hasil, limitasi PLAN §10, biaya komputasi), slide, atau skrip demo. |
| BE/FE | Bekukan kode H14 siang; sisanya hanya perbaikan bug kritis. |

**Target akhir:** laporan, slide, dan demo siap; backup database dibuat sebelum demo.

---

## Kalau terlambat

Potong dari atas, satu per satu:
1. Mode backtest → hilangkan garis "hasil sebenarnya", atau tunda seluruhnya.
2. Peluang stop tersentuh → sembunyikan.
3. WebSocket → polling saja.
4. APK → cukup Flutter web.
5. Cloudflare named tunnel → quick tunnel, frontend disajikan dari laptop (ARCH 10).

Jangan dipotong: Cek Headline, Berita Hari Ini, rentang harga dengan κ, laporan eksperimen.
