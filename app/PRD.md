# PRD: volty (backend)

Dokumen ini untuk **agent atau developer backend**. Isinya: apa yang dibangun, batas scope, kontrak yang harus dipenuhi, dan kapan sebuah bagian dianggap selesai. Rumus dan alasan bisnis **tidak diulang** di sini; ikuti rujukan ke dokumen lain.

| Dokumen | Isi | Kapan dibaca |
|---|---|---|
| `PRD.md` (ini) | Scope, kebutuhan, kontrak API, definisi selesai | Pertama |
| `PLAN.md` | Logika bisnis dan rumus (nomor seperti "6.7" merujuk ke sini) | Saat menulis `core/` |
| `ARCHITECTURE.md` | Proses, alur data, tabel lengkap, deployment | Saat menulis worker, db, api |
| `ERD.md` | Arti bisnis setiap tabel dan kapan barisnya ditulis | Saat menulis query |
| `TIMELINE.md` | Jadwal 14 hari | Untuk urutan kerja |
| `AGENTS.md` | Aturan kerja agent (gaya kode, skill, MEMORY.md) | Wajib diikuti |

---

## 1. Produk dalam satu paragraf

volty membantu investor ritel Indonesia yang membeli saham AS memahami **berita** dan **risiko** 50 saham populer. Backend mengambil headline (Alpaca), memberi skor sentimen dengan **DeBERTa-v3-base hasil fine-tune tim**, merangkum sentimen harian S per saham, lalu memakai S sebagai kovariat **Chronos-2 (zero-shot)** untuk meramal volatilitas harian 1–21 hari ke depan. Dari forecast itu backend menghitung rentang harga, smart stop-loss, dan simulasi portofolio (Monte Carlo block bootstrap, termasuk mode backtest). Aplikasi tidak memberi saran investasi dan tidak mengeksekusi order.

**Pengguna:** investor ritel (tanpa login, dikenali lewat `client_id` dari perangkat) dan dosen/penguji (demo). Ini proyek kuliah 2 minggu; bobot nilai terbesar ada di eksperimen model, jadi backend harus **benar dan sederhana**, bukan lengkap.

---

## 2. Scope

### Wajib (MVP)
| # | Fitur | Bagian backend |
|---|---|---|
| F1 | Cek Headline | `POST /headline/check`, DeBERTa di proses api |
| F2 | Berita Hari Ini | fetch berita tiap 30 menit, skor, `sentiment_daily`, sentimen live 8 jam, sentimen sektor |
| F3 | Volatilitas & Rentang Harga | job harian 09:00 NY: harga → σ → κ → Chronos-2; endpoint range dan meter |
| F4 | Smart Stop-Loss | `POST /stoploss` (+ peluang tersentuh dari simulasi 1 saham) |
| F5 | Simulator Portofolio | `sim_jobs` + worker + WebSocket progress |
| — | Akun latihan uang virtual (Tahap 4 harga live): order market/limit/stop di buku catatan sendiri, dicocokkan worker dengan bar 5 menit | `/paper/*`, `worker/trading.py` |
| — | Login Google (ID token diverifikasi backend, token sesi sendiri; akun latihan perangkat bisa diklaim). Disetujui pemilik, mengubah keputusan awal "tanpa login" | `/auth/*`, `api/auth.py` |
| — | Backfill | sekali saat setup: harga, berita, forecast walk-forward, `kappa_fits` |

### Boleh disederhanakan kalau waktu mepet (urutan dipangkas dari atas)
1. Mode backtest (F5) → tampilkan tanpa garis "hasil sebenarnya".
2. Peluang stop tersentuh (F4) → sembunyikan.
3. WebSocket → polling `GET /simulations/{id}` saja (endpoint tetap sama).

### Di luar scope
Notifikasi, halaman `/eval`, LoRA/fine-tune Chronos-2, tabel `models`, forecast harga, konversi rupiah, Spring Boot, Redis/Kafka. Lihat `PLAN.md` §12.

---

## 3. Keputusan yang sudah final (jangan diubah tanpa persetujuan user)

| Hal | Keputusan | Rujukan |
|---|---|---|
| Model sentimen | DeBERTa-v3-base dilatih di dataset headline, folder `deberta-v3-base_headlines_seed45_cw_ls0.1`. `id2label`: 0 = negative, 1 = positive, 2 = neutral (cek `config.json`, jangan diasumsikan urut neg/neu/pos) | PLAN 3, 6.3 |
| Model forecast | `amazon/chronos-2`, zero-shot, revisi dikunci (`CHRONOS_REVISION`) | PLAN 6.7 |
| Konfigurasi Chronos-2 | target ln σ, **kovariat S saja** (digeser satu hari), konteks 512 hari bursa, h = 1..21, kuantil 0,1/0,5/0,9, `config = chronos2+s` | PLAN 6.7 |
| σ̂ | **σ̂(h) = κ × exp(q50)**. q50 mentah tidak boleh dipakai langsung | PLAN 6.7 |
| κ | Dihitung ulang tiap hari bursa pertama dalam minggu: κ = √(mean(σ²_asli / q50²)) atas hari target di 60 hari bursa terakhir; minimal 20 hari, kalau kurang pakai κ lama; awal 1,37. Disimpan di `kappa_fits` | PLAN 6.7, ERD 3.7b |
| Hari sentimen | batas 09:00 `America/New_York` | PLAN 6.1 |
| Berita live | Alpaca News API (semua artikel yang terukur 2-7 Des 2026 bersumber `fiscal.ai`, bukan Benzinga). Cadangan: Finnhub, hanya `source = Benzinga` | PLAN 4 |
| Berita backfill | Finnhub Benzinga 2025-12-10 s/d 2026-04-28, Alpaca sejak 2026-04-29 | PLAN 4, ARCH 4.7 |
| Harga | yfinance `auto_adjust=True`, sejak 2018. Harga live (bar 5 menit Alpaca IEX) hanya untuk tampilan, tidak masuk `prices_daily`/`vol_daily`/σ | PLAN 4, ARCH 4.1b |
| Daftar saham | `backend/data/stocks.csv` (50 ticker, 11 sektor, alias dipisah `|`) | PLAN 4 |
| Login | Boleh: Sign in with Google lewat ID token (tanpa authorization-code, tanpa cookie). Pemilik menyetujui perubahan ini dari keputusan awal "tanpa login" | ARCH 7.3 |
| Arsitektur | FastAPI `api` + `worker`, PostgreSQL (data + antrean `sim_jobs` + `LISTEN/NOTIFY`), WebSocket, Docker Compose, Cloudflare Tunnel | ARCH 1 |

Rumus dan pipeline harus **sama dengan eksperimen** di `experiment/chronos.ipynb` (fungsi `news_to_row_day`, `_alias_regex`, `clean_headlines`, `daily_sn`, perhitungan σ). Kalau ragu, notebook adalah acuan; salin logikanya ke `core/`, jangan menulis versi baru.

---

## 4. Kebutuhan fungsional

Setiap kebutuhan punya kriteria terima (KT) yang bisa diuji.

### 4.1 Pipeline berita (worker, tiap 30 menit) — F2
- Ambil berita Alpaca sejak fetch terakhir untuk 50 ticker; simpan dengan `provider`, `source_id`, `url`, `published_at` (UTC).
- Hitung `sentiment_day` (6.1), relevansi per ticker via alias (6.2), dedup `(provider, source_id)` + judul ternormalisasi 48 jam (6.2), skor DeBERTa (6.3).
- Hitung S_live/N_live 8 jam untuk ticker yang terdampak, tulis event `news.updated`.
- **KT:** fetch dua kali berturut-turut tidak menambah baris; berita Rabu 09:00 NY mendapat `sentiment_day` Kamis; berita yang tidak menyebut alias tersimpan dengan `is_relevant = false`; satu headline yang menyebut Apple dan Microsoft punya 2 baris `headline_stocks`.

### 4.2 Job harian 09:00 NY — F2, F3
Urutan di ARCH 4.2: fetch terakhir → tutup `sentiment_daily` (baris s = 0, n = 0 untuk saham tanpa berita) → harga kemarin → σ (6.6) → κ (hari bursa pertama tiap minggu) → Chronos-2 → `vol_forecasts` → event `forecast.updated`.
- Lewati hari libur (`pandas_market_calendars`, NYSE).
- **KT:** selesai < 30 menit (target < 5 menit untuk 50 saham); dijalankan ulang di hari yang sama tidak menggandakan data; `sentiment_daily` punya tepat 50 baris per hari bursa; input Chronos-2 untuk forecast hari d berisi σ sampai d−1 dan S hari sentimen d di baris terakhir.

### 4.3 Catch-up (worker start) — ARCH 4.3
- **KT:** setelah worker mati 2 hari bursa lalu dinyalakan, kedua hari itu mendapat `sentiment_daily` dan `vol_forecasts` secara berurutan; job `sim_jobs` yang `running` > 5 menit kembali ke `queued`.

### 4.4 Backfill (`python -m worker.backfill`) — ARCH 4.7
- **KT:** setelah selesai: `prices_daily` sejak 2018 untuk 50 saham; ada berita Finnhub (Benzinga saja) sebelum 2026-04-29 dan Alpaca sesudahnya; `vol_forecasts` untuk setiap hari bursa sejak 2025-12-10; `kappa_fits` terisi per minggu sejak data cukup; menjalankan ulang tidak menggandakan data dan bisa melanjutkan kalau terputus.
- **Cek kewajaran:** QLIKE `chronos2+s` × κ atas periode backfill harus lebih rendah dari EWMA (λ = 0,94) di periode yang sama, dan κ hasil hitungan berada di kisaran 1,1–1,5. Kalau tidak, ada bug di pipeline (bandingkan dengan `experiment/REPORT.md` 9.12).

### 4.5 Cek Headline — F1, PLAN 6.11
- Input: `text` (1–300 karakter, bahasa Inggris), `ticker` opsional.
- Output: label, p_neg/p_neu/p_pos, s, c, `inference_ms`; kalau `ticker` diisi: S hari ini dan S kalau headline ini ikut dihitung.
- **KT:** headline contoh "Nvidia shares slump after export restrictions widen" berlabel negative; respons < 1 detik di CPU laptop; teks kosong atau > 300 karakter → 422.

### 4.6 Rentang harga dan meter volatilitas — F3, PLAN 6.7–6.8
- σ̂(h) = κ × q50(h) dari forecast `as_of_day` terbaru; untuk h > 21, σ̂ = rata-rata σ 1 tahun terakhir.
- H ∈ {1, 5, 10, 21, 63}, level ∈ {0,80, 0,95}; P0 rentang = close hari bursa sebelum `as_of_day`, tanggalnya dikirim sebagai `p0_day`. Stop-loss berbeda: default `entry_price` dan harga awal jalur peluang tersentuh memakai harga live terakhir kalau segar (`price_source = live`, `p0_day` = hari sesinya, `price_ts` = waktu bar), kalau tidak close terakhir di database (sama dengan `price.close` di `GET /stocks/{ticker}`, `price_source = close`, `fallback_reason` = `stale` atau `none`). `entry_price` dari pengguna selalu diutamakan; σ hari pertama dipakai penuh.
- Respons menyertakan `as_of_day`, `kappa`, dan catatan `low_accuracy: true` untuk H ≥ 21 (coverage 1 bulan di test hanya 72%).
- **KT:** dengan q50 = 2,07%, κ = 1,21, P0 = 185, H = 5, level 0,80 → $172,2 – $198,7.

### 4.7 Smart Stop-Loss — F4, PLAN 6.9
- **KT:** NVDA P0 = 185, σ̂_5 = 5,59% → konservatif $169,47, moderat $164,31, agresif $159,13; D% selalu di antara 3% dan 25%; harga dibulatkan ke bawah ke $0,01.

### 4.8 Simulator dan backtest — F5, PLAN 6.10
- `POST /simulations` membuat job; worker menjalankan block bootstrap (blok 5 hari, tanggal sama untuk semua saham, z dari sejarah maksimal 3 tahun, σ_ref 20 hari sebelum t).
- Backtest: semua input (forecast, κ, harga, kumpulan z) sesuai kondisi 09:00 tanggal mulai. Tanggal mulai paling awal = hari pertama dengan forecast dan baris `kappa_fits`; tanggal mulai + horizon harus ≤ hari bursa terakhir yang punya harga.
- Output: fan chart (p5, p25, p50, p75, p95 per hari), median akhir, peluang rugi, VaR 95%, CVaR 95%, max drawdown median, kontribusi risiko per saham (definisi dan kasus tepi di PLAN 6.10: porsi bisa negatif; semua 0 kalau tidak ada kerugian di 5% skenario terburuk); backtest juga jalur nilai sebenarnya dan persentilnya.
- **KT:** seed tetap → hasil sama; 5.000 skenario × 63 hari × 10 saham selesai < 10 detik; backtest tidak membaca data dengan tanggal ≥ tanggal mulai (kecuali jalur "sebenarnya").

### 4.9 Feedback label — PLAN 6.5
- `POST /feedback/label` menyimpan `model_label` (salinan saat itu) dan `user_label`. Tidak dipakai untuk melatih ulang.

---

## 5. Kontrak API

Semua respons JSON, angka persen dalam pecahan (0,025 = 2,5%), tanggal `YYYY-MM-DD`, waktu ISO 8601 UTC. Daftar lengkap endpoint ada di ARCH 8; contoh bentuk respons untuk endpoint inti:

```jsonc
// POST /headline/check   { "text": "...", "ticker": "NVDA" }
{ "label": "negative", "probs": { "negative": 0.88, "neutral": 0.08, "positive": 0.04 },
  "score": -0.84, "confidence": 0.88, "inference_ms": 142,
  "stock": { "ticker": "NVDA", "s_today": 0.28, "n_today": 3, "s_with_headline": 0.01 } }

// GET /news/today?day=2026-12-03&ticker=NVDA&sector=Technology   (semua parameter opsional)
// day = sentiment_day (YYYY-MM-DD, tanggal tidak valid → 422); tanpa day = hari sentimen yang sedang berjalan.
// Hari tanpa headline (termasuk akhir pekan dan libur bursa) → "items": []. updated_at = fetch berita terakhir,
// bukan milik day. Terbaru dulu, dibatasi 300 baris pasangan headline-ticker.
{ "sentiment_day": "2026-12-03", "updated_at": "2026-12-04T15:00:00Z",
  "items": [ { "id": 7, "title": "...", "url": "https://...", "source": "fiscal.ai",
               "published_at": "2026-12-02T20:00:00Z", "label": "positive", "score": 0.5,
               "confidence": 0.8, "tickers": ["NVDA"] } ] }

// GET /news/days   (kalender halaman News; satu entri per hari sentimen yang punya berita)
{ "days": [ { "day": "2026-12-09", "count": 109 }, { "day": "2026-12-08", "count": 67 } ] }

// GET /news/search?q=nvda&page=1&page_size=20   (cari berita di seluruh database; item sama seperti /news/today ditambah sentiment_day)
{ "query": "nvda", "total": 1552, "page": 1, "page_size": 20, "items": [ { "id": 7, "title": "...", "tickers": ["NVDA"], "sentiment_day": "2026-12-10" } ] }

// GET /stocks/NVDA/range?h=5&level=0.8
{ "ticker": "NVDA", "as_of_day": "2026-12-04", "p0": 185.0, "p0_day": "2026-12-03", "h": 5, "level": 0.8,
  "kappa": 1.21, "sigma_h": 0.0559, "low": 172.2, "high": 198.7, "low_accuracy": false }

// GET /stocks/live-prices  (harga live hanya untuk tampilan; sumber IEX, bukan SIP)
{ "source": "IEX", "market_open": true, "session_day": "2026-12-09", "as_of": "2026-12-09T15:00:03Z",
  "items": [ { "ticker": "NVDA", "price": 190.0, "ts": "2026-12-09T14:55:00Z", "session_day": "2026-12-09",
               "prev_close": 185.0, "prev_close_day": "2026-12-08", "change": 0.027, "stale": false, "source": "IEX" } ] }

// GET /stocks/NVDA/intraday?from=2026-12-09T14:30:00Z
{ "ticker": "NVDA", "source": "IEX", "interval": "5m", "market_open": true, "session_day": "2026-12-09",
  "as_of": "...", "bars": [ { "ts": "2026-12-09T14:30:00Z", "open": 1, "high": 1, "low": 1, "close": 1, "volume": 1 } ] }

// GET /paper/account   (header X-Client-Id; akun dibuat otomatis, saldo awal 100000; uang virtual, bukan saran investasi)
{ "cash": 99000.0, "initial_cash": 100000.0, "equity": 100040.0, "pnl": 40.0, "realized_pnl": 0.0, "notify": "<token acak>",
  "positions": [ { "ticker": "NVDA", "qty": 10, "avg_cost": 100.0, "price": 104.0, "value": 1040.0, "unrealized": 40.0 } ],
  "market_open": true, "next_open": null }

// POST /paper/orders   { "ticker": "NVDA", "side": "buy", "type": "market" | "limit" | "stop", "qty": 5, "limit_price": 98.5 }
{ "id": "...", "status": "filled" | "open" | "rejected", "fill_price": 104.0, "fill_bar_ts": "2026-12-09T15:30:00Z", "reason": null, "queued": false }
// Pasar tutup: order tetap diterima (201, status "open", "queued": true) dan diisi saat pasar buka berikutnya:
// market di harga buka bar 5 menit pertama sesi itu, limit/stop dicocokkan dengan bar sesi itu. Jual tidak boleh
// melebihi saham yang dimiliki dikurangi jual yang antre; saldo dicek lagi saat diisi. /paper/account memuat "next_open".

// POST /stoploss   { "ticker": "NVDA", "entry_price": 185.0 }
{ "ticker": "NVDA", "as_of_day": "2026-12-04", "p0_day": "2026-12-03", "entry_price": 185.0,
  "price_source": "close", "price_ts": null, "fallback_reason": "none", "sigma_5": 0.0559,
  "profiles": [ { "profile": "moderate", "k": 2.0, "distance": 0.1118, "stop_price": 164.31, "hit_prob_1m": 0.24 } ] }

// POST /simulations   { "client_id": "uuid", "type": "forward" | "backtest",
//                      "portfolio": [ { "ticker": "NVDA", "usd": 5000 } ], "horizon_days": 21,
//                      "scenarios": 5000, "start_date": "2026-02-02" }
{ "job_id": "6f1c..." }

// GET /simulations/{id}
{ "status": "done", "progress": 100, "error": null,
  "result": { "fan": { "p5": [ ... ], "p25": [ ... ], "p50": [ ... ], "p75": [ ... ], "p95": [ ... ] },
              "metrics": { ... },
              "actual": { "values": [ ... ], "percentile": 42.0 } } }   // "actual" hanya untuk backtest
```

```jsonc
// POST /auth/google   { "id_token": "<Google ID token>", "platform": "web" | "android" }   header X-Client-Id opsional
{ "token": "<opaque>", "expires_at": "...", "user": { "id": "...", "email": "...", "name": "...", "picture": "...", "username": "..." | null },
  "claim": "claimed" | "created" | "kept_existing" }
// token dikirim sebagai `Authorization: Bearer <token>`. Sesi geser 30 hari, maksimal 90 hari sejak dibuat.
// Error: 401 token google tidak valid, 403 email belum terverifikasi, 422, 429, 503 login google belum tersedia.
// claimed = akun latihan perangkat (X-Client-Id) diambil; created = akun baru; kept_existing = akun user lama dipakai, akun perangkat tidak disentuh.
// GET /auth/me -> { "user": {...}, "expires_at": "..." }
// PATCH /auth/me { "username": "<string>" | null } (Bearer) -> 200 sama dengan GET /auth/me; "" atau null menghapus. Dipangkas, spasi ganda dilipat; valid 2-24 karakter: huruf/angka/spasi/. _ -.
// Selain itu 422 `nama pengguna tidak valid`, 401, 429. `name` = username bila ada, kalau tidak nama Google; `username` = nilai kustom mentah atau null. Login ulang tidak menimpa username.
// POST /auth/logout, POST /auth/logout-all, POST /auth/account/delete { "confirm": "DELETE" } -> 204 (semuanya butuh Bearer)
// account/delete hanya untuk sesi yang dibuat <= 10 menit lalu, selain itu 403 `login ulang diperlukan untuk menghapus akun`.
```
`/paper/*`: dengan Bearer, akun milik user. Tanpa Bearer hanya GET untuk akun yang belum diklaim (X-Client-Id); tulis (order, cancel) atau baca akun yang sudah diklaim -> 401 `login diperlukan`.

Error: `{ "detail": "pesan" }` dengan 400/404/422/429. Batas input dan rate limit: ARCH 12.

---

## 6. Kebutuhan non-fungsional

| Area | Kebutuhan |
|---|---|
| Keamanan | API key (`ALPACA_API_KEY`, `ALPACA_API_KEY_SECRET`, `FINNHUB_API_KEY`) hanya di `.env` backend, tidak pernah di log, respons, atau Flutter. Port database tidak dibuka. Rate limit per `client_id` untuk `POST /headline/check` dan `POST /simulations`. Jalankan skill `security-audit` untuk endpoint besar (sesuai `AGENTS.md`). |
| Kebenaran waktu | Semua aturan hari memakai `America/New_York` dan kalender NYSE. Tidak boleh ada data masa depan di forecast, κ, atau backtest. |
| Idempotensi | Semua job memakai `INSERT ... ON CONFLICT`. |
| Kinerja | Endpoint baca < 300 ms; Cek Headline < 1 detik; job harian < 5 menit; RAM total sekitar 2 GB (ARCH 9). |
| Keandalan | Retry dengan jeda untuk Alpaca/Finnhub/yfinance; kegagalan dicatat di `pipeline_runs`; aplikasi tetap menampilkan data terakhir beserta waktu update. |
| Kode | `core/` murni (tanpa DB/web) dan diuji dengan contoh angka di PLAN. Gaya kode mengikuti `AGENTS.md`. |
| Disclaimer | Setiap respons yang memuat angka forecast/simulasi boleh diasumsikan ditampilkan bersama disclaimer di frontend; backend tidak perlu menyisipkannya. |

---

## 7. Definisi selesai (backend)

1. `docker compose up` menyalakan db, api, worker (dan cloudflared kalau token ada) tanpa langkah manual selain `.env`.
2. Backfill selesai dan cek kewajaran 4.4 lolos.
3. Semua unit test `core/` (ARCH 13) dan KT di bagian 4 lolos dengan `pytest`.
4. Job harian berjalan otomatis jam 09:00 NY dan catch-up terbukti.
5. Endpoint di bagian 5 dipakai Flutter tanpa perubahan bentuk.
6. `security-audit` sudah dijalankan untuk `POST /headline/check`, `POST /simulations`, dan WebSocket; temuan tinggi sudah diperbaiki.
7. Entri `MEMORY.md` ditulis di akhir setiap tugas.

---

## 8. Hal terbuka (bukan blocker)

- Domain untuk named tunnel (ARCH 10). Tanpa domain, pakai alternatif quick tunnel di ARCH 10.
- `vol_daily` boleh digabung ke `prices_daily` (ERD 6).
- Ambang badge ±0,15 disetel ulang setelah melihat sebaran S asli (PLAN 6.4).
