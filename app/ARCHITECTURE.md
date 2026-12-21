# Arsitektur Sistem: volty

Dokumen ini merencanakan arsitektur, tech stack, database, dan deployment untuk aplikasi di `PLAN.md`. Nomor bagian seperti "6.4" merujuk ke logika bisnis di `PLAN.md`. Penjelasan bisnis setiap tabel ada di `ERD.md`.

---

## 1. Ringkasan keputusan

| Aspek | Keputusan | Catatan |
|---|---|---|
| Arsitektur | **Modular monolith + event-driven**, berjalan sebagai 2 proses: `api` dan `worker` | Bukan microservices. Penjelasan di bagian 2. |
| Frontend | **Flutter** (web + Android) | Satu kode untuk web (demo) dan APK (tester). |
| Backend | **FastAPI** (Python) | Semua logika bisnis dan model ML ada di ekosistem Python. |
| Spring Boot | **Tidak dipakai di versi 2 minggu** | Opsi B (bagian 11) kalau waktunya ada. |
| Database | **PostgreSQL** | Sekaligus dipakai sebagai antrean job dan saluran event (`LISTEN/NOTIFY`). Tidak perlu Redis atau Kafka. |
| Real-time | **WebSocket** di proses `api` | Untuk update berita baru dan progres simulasi selama aplikasi dibuka. Tidak ada fitur notifikasi. |
| Container | **Docker** + Docker Compose | |
| Deployment | **Backend di laptop + Cloudflare Tunnel**, Flutter web di **Vercel** | Detail dan risikonya di bagian 10. |

---

## 2. Memilih arsitektur

| Pilihan | Artinya | Cocok untuk proyek ini? |
|---|---|---|
| Monolith biasa | Satu aplikasi, satu proses | Kurang. Pipeline harian, Chronos-2, dan simulasi bisa membuat API lambat merespons. |
| Microservices | Banyak service terpisah, masing-masing di-deploy sendiri dan berkomunikasi lewat jaringan | Tidak. Untuk tim 3 orang dalam 2 minggu, overhead-nya jauh lebih besar dari manfaatnya. |
| **Modular monolith** | Satu codebase dengan modul yang batasnya jelas, dijalankan sebagai beberapa proses | **Ya.** Sederhana seperti monolith, tapi pekerjaan berat dipisah ke proses `worker`. |

### Event-driven tidak butuh microservices
Event-driven artinya **komponen saling memberi tahu lewat event** ("berita baru masuk", "simulasi selesai"), bukan saling menunggu atau bertanya terus-menerus. Pola ini bisa dipakai di dalam monolith. PostgreSQL sudah cukup sebagai saluran event lewat fitur `LISTEN/NOTIFY`.

### Event dan WebSocket yang dipakai
WebSocket dipakai untuk **update real-time selama aplikasi sedang dibuka**, bukan untuk notifikasi.

| Event | Dari | Ke | Efek di aplikasi |
|---|---|---|---|
| `news.updated` | worker (fetch berita) | api → WebSocket | Berita Hari Ini menampilkan "12 berita baru" dan memuat ulang tanpa refresh manual |
| `forecast.updated` | worker (job harian) | api → WebSocket | Detail Saham memuat ulang rentang harga dan stop-loss |
| `price.updated` | worker (`fetch_prices`) | api → WebSocket, topik `price` | Chart 1D, pita harga, Movers, Watchlist. Satu event per poll berisi bar 5 menit terakhir semua ticker. **Tidak di-replay** lewat `last_event_id`; client mengisi lubang lewat `GET /stocks/{ticker}/intraday`. |
| `sim.progress` / `sim.done` | worker (simulasi) | api → WebSocket | Progress bar simulasi dan backtest, lalu hasil tampil otomatis |
| `job.created` | api | worker | Worker langsung bangun saat ada simulasi baru |

WebSocket hanya bekerja saat aplikasi dibuka. Kalau aplikasi ditutup, tidak ada yang dikirim ke user. Itu sesuai keputusan untuk tidak memakai notifikasi.

---

## 3. Gambaran sistem

```
        ┌────────────────────────────┐
        │   Flutter web (Vercel)     │      APK Android (tester)
        └─────────────┬──────────────┘               │
                      │ HTTPS (REST) + WebSocket      │
                      ▼                               ▼
        ┌─────────────────────────────────────────────────┐
        │  Cloudflare Tunnel  →  https://api.<domain>      │
        └─────────────────────────┬───────────────────────┘
                                  │
   ═══════════════ Laptop (Docker Compose) ═════════════════
                                  ▼
   ┌───────────────────────────────────────────────────┐
   │ api (FastAPI)                                      │
   │  - REST: baca data, Cek Headline, stop-loss        │
   │  - WebSocket hub: teruskan event ke client         │
   │  - terima job simulasi                             │
   │  - model sentimen untuk Cek Headline               │
   │  - LISTEN 'events'                                 │
   └───────────────┬───────────────────────▲───────────┘
                   │ SQL                    │ NOTIFY 'events'
                   ▼                        │
   ┌───────────────────────────────────────────────────┐
   │ PostgreSQL                                         │
   │  - data: saham, headline, skor, harga, forecast    │
   │  - sim_jobs (antrean job)  - events (log event)    │
   └───────────────▲───────────────────────┬───────────┘
                   │ SQL                    │ NOTIFY 'job_created'
   ┌───────────────┴───────────────────────▼───────────┐
   │ worker (Python, kode yang sama dengan api)         │
   │  - scheduler: fetch berita, job harian             │
   │  - model sentimen (batch) + Chronos-2              │
   │  - menjalankan simulasi dan backtest               │
   └───────────────┬───────────────────┬───────────────┘
                   ▼                   ▼
   Alpaca News (live, fiscal.ai) +     yfinance
   Finnhub (backfill/cadangan, Benzinga)
```

**Pembagian tugas:**
- **`api`** menjawab request user secepat mungkin. Pekerjaan yang lebih dari sekitar 1 detik tidak dikerjakan di sini.
- **`worker`** mengerjakan semua yang berat atau terjadwal. Kalau worker sedang sibuk, API tetap responsif.

Keduanya memakai codebase yang sama, jadi logika bisnis hanya ditulis sekali.

---

## 4. Alur data

### 4.1 Fetch berita (worker, tiap 30 menit)
1. Ambil headline baru dari **Alpaca News API** sejak fetch terakhir, untuk 50 ticker sekaligus (parameter `symbols` berisi banyak ticker, ikuti `next_page_token` sampai habis). Kalau Alpaca gagal setelah retry, pakai Finnhub `/company-news` per ticker dan simpan hanya `source = Benzinga`.
2. Simpan headline dengan `provider` (`alpaca` / `finnhub`), abaikan yang `(provider, source_id)`-nya sudah ada. URL boleh sama antar artikel.
3. Tentukan hari sentimen (6.1), relevansi dan dedup (6.2).
4. Skor headline baru dengan DeBERTa-v3 (6.3).
5. Hitung sentimen live 8 jam terakhir (S_live, N_live) untuk saham yang terdampak (6.4). Rangkuman harian **tidak** disentuh di sini, karena baru dihitung saat hari sentimen ditutup jam 09:00.
6. Catat di `pipeline_runs`, termasuk waktu selesai. Waktu ini yang ditampilkan sebagai "Diperbarui ... lalu".
7. Kalau ada headline baru, tulis event `news.updated` (berisi ticker yang terdampak dan S_live terbaru) → api meneruskan ke client yang berlangganan.

### 4.1b Harga live (worker, tiap menit saat bursa buka)
Hanya untuk tampilan dan trading virtual. Data ini **tidak pernah** masuk `prices_daily`, `vol_daily`, atau perhitungan σ.
1. Job `fetch_prices` (scheduler sendiri, tidak menunggu catch-up; `max_instances=1`, `coalesce=True`) jalan di detik ke-15 setiap menit, jam 09-16 NY (bar tetap 5 menit; bar yang sedang berjalan ditimpa tiap menit, jadi harga terakhir paling lama tertinggal sekitar 1 menit ditambah jeda publikasi Alpaca), Senin-Jumat.
2. Gerbang kalender NYSE: lanjut hanya dari jam buka sampai 6 menit setelah tutup (satu poll terakhir ~16:05; libur dan half-day mengikuti kalender).
3. Satu request bar 5 menit (`feed=iex`) untuk semua ticker aktif; bar pre-market dan after-hours dibuang (hanya buka <= ts < tutup menurut kalender, karena Alpaca ikut mengembalikannya), `start` = `max(ts)` tersimpan supaya lubang terisi sendiri (tabel kosong: 5 hari; batas 30 hari).
4. Upsert menimpa ke `prices_intraday` (bar berjalan bisa direvisi), catat `pipeline_runs` (`fetch_prices`), tulis event `price.updated` berisi bar 5 menit terakhir semua ticker.
5. Purge harian: bar > 30 hari, event `price.updated` > 1 hari, `pipeline_runs` `fetch_prices` > 7 hari.
6. Sesudah bar dan order, satu request `quotes/latest` (`feed=iex`) untuk semua ticker menimpa `quotes_latest` (bid/ask). Kegagalannya hanya dicatat di `pipeline_runs.error`, poll harga tetap `ok`.
7a. Poll harga, bid/ask, dan dividen mencakup `is_active or extended` (sekitar 585 simbol, satu request bar dan dua request quote per menit). Event `price.updated` hanya memuat saham inti; halaman saham tambahan mengambil ulang harganya tiap 60 detik lewat REST.
7b. Job `run_extended_prices` (thread terpisah saat worker mulai, lalu 06:30 NY): bar harian SIP (`adjustment=all`) untuk saham tambahan, 5 tahun untuk ticker yang belum punya riwayat, sisanya dari hari terakhir dikurangi 7 hari; bar hari ini dibuang karena belum selesai. Backfill pertama sekitar 15 menit untuk 535 ticker. `seed_universe` mengisi `stocks` dari `data/universe.csv` saat worker mulai.
7. Job `run_corporate_actions` jalan sekali saat worker mulai dan tiap hari 06:00 NY: satu request `corporate-actions` Alpaca (dividen tunai, forward dan reverse split) per 100 ticker aktif, upsert ke `corporate_actions`, catat `pipeline_runs` (`corporate_actions`).

### 4.1c Akun latihan uang virtual (api + worker)
Buku catatan sendiri di Postgres (`paper_accounts`, `paper_orders`, `paper_positions`, `paper_trades`), **bukan** paper trading Alpaca. Akun terikat ke `client_id` (header `X-Client-Id`), saldo awal 100.000 USD, tanpa slippage dan biaya, saham utuh.
- **Order hanya saat bursa buka** (kalender NYSE). **Market** langsung diisi di api pada close bar 5 menit terakhir (ditolak dengan 409 kalau poll harga terakhir yang berhasil lebih dari 3 menit lalu, atau bar terakhir saham itu bukan dari sesi hari ini; ini membatasi keuntungan dari harga basi, tetapi harga tetap tertinggal sekitar 1 menit dari Alpaca); respons memuat `fill_price` dan `fill_bar_ts`.
- **Limit dan stop** menunggu (GTC, maksimal 20 per klien). Setelah tiap poll harga, worker (`worker/trading.match_orders`) mencocokkan semua order menunggu dengan bar tersimpan yang mulai sejak order dibuat (`ts >= created_at`), jadi bar yang terlewat saat worker mati ikut terhitung. Isi: limit beli di `min(limit, open)`, limit jual di `max(limit, open)`, stop jual di `min(stop, open)`, stop beli di `max(stop, open)` (gap diisi di harga buka). Bar paling awal yang menyentuh yang menentukan.
- Semua perubahan saldo/posisi mengunci baris `paper_accounts` (`for update`), memeriksa ulang status order, dan memakai `Decimal`. Saldo atau saham yang tidak cukup saat isi → order `rejected`. Tiap order dicocokkan dalam transaksi sendiri (kunci akunnya langsung lepas, dan satu order yang gagal di-rollback sendiri tanpa menghentikan yang lain). `GET /paper/account` membaca tanpa mengunci baris akun.
- **Sinyal:** event `account.updated` berisi hanya token acak (`paper_accounts.notify_id`); client berlangganan topik `account:{token}` dan memuat ulang lewat REST. Data akun tidak pernah lewat topik publik; tidak di-replay.
- Nilai portofolio dan untung-rugi dihitung saat dibaca dari posisi dan bar terakhir, tidak disimpan.

### 4.2 Job harian sebelum bursa buka (worker, 09:00 waktu New York = 21:00 WIB, atau 20:00 WIB saat daylight saving AS)
1. Cek kalender bursa. Hari libur dilewati.
2. Jalankan fetch berita terakhir (4.1), supaya semua berita sampai 09:00 sudah masuk.
3. **Tutup hari sentimen hari ini:** hitung `sentiment_daily` untuk semua saham (6.4), termasuk baris `s = 0, n = 0` untuk saham tanpa berita.
4. Ambil harga harian **kemarin** dari yfinance (sudah final sejak bursa tutup 16:00 kemarin), lalu hitung volatilitas historis (6.6).
5. **Hari bursa pertama minggu ini saja:** hitung ulang κ dari 60 hari bursa terakhir (6.7) dan tulis satu baris ke `kappa_fits`.
6. Susun input Chronos-2 (target ln σ, kovariat S yang digeser satu hari, 6.7), jalankan untuk semua saham, simpan q10/q50/q90 mentah h = 1..21 dengan `as_of_day` = hari ini dan `config = chronos2+s`.
7. Tulis event `forecast.updated`.

Target: semua langkah selesai sebelum bursa buka 09:30. Untuk 50 saham, Chronos-2 hanya butuh hitungan detik sampai menit. Kalau job gagal, jalankan ulang. Karena semua langkah idempotent, data tidak akan ganda.

### 4.3 Catch-up saat laptop baru menyala
Karena backend berjalan di laptop, scheduler hanya bekerja saat laptop menyala. Setiap kali worker start:
1. Cek `pipeline_runs` untuk waktu fetch berita terakhir, lalu ambil semua berita sejak saat itu.
2. Cek hari bursa yang belum punya forecast, lalu jalankan job harian untuk hari-hari itu secara berurutan.

Alpaca (sejak 29 Apr 2026) dan yfinance menyediakan data masa lalu, jadi data yang terlewat bisa diambil ulang. Semua job harus **idempotent**: dijalankan dua kali tidak menggandakan data.

### 4.4 Cek Headline (api, sinkron)
`POST /headline/check` → normalisasi teks → inference DeBERTa-v3 → kembalikan hasil (6.11).

### 4.5 Smart Stop-Loss (api, sinkron)
Membaca forecast terbaru dari database dan menghitung harga stop (6.9). Peluang stop tersentuh memakai simulasi satu saham, yang cukup ringan untuk dijalankan langsung. Kalau ternyata lambat, pindahkan ke job seperti simulator.

### 4.6 Simulator dan backtest (job + WebSocket)
```
Flutter ── POST /simulations ──▶ api
                                  │ insert sim_jobs (status=queued)
                                  │ NOTIFY job_created
Flutter ◀── { job_id } ───────────┤
Flutter subscribe "sim:{job_id}"  ▼
                                  worker: ambil job (FOR UPDATE SKIP LOCKED)
                                          jalankan simulasi
                                          event sim.progress (25%, 50%, ...)
                                          simpan hasil, status=done
                                          event sim.done
Flutter ◀── WebSocket ── api ◀────┘
Flutter ── GET /simulations/{id} ──▶ hasil lengkap
```
**Satu koneksi WebSocket bersama (Flutter):** `Api.events(topics)` tidak membuka koneksi sendiri; semua halaman memakai satu koneksi `/ws`. Topik yang dikirim ke server adalah gabungan topik semua pendengar (berita, harga, `sim:{id}`), dikirim ulang (ditunda 300 ms, server membatasi 10 pesan per menit) hanya kalau gabungan itu berubah, dan koneksi ditutup saat pendengar terakhir pergi. Setiap koneksi (ulang) menaikkan `Api.connections`; pendengar harga memakainya untuk mengisi lubang lewat `GET /stocks/{ticker}/intraday` atau `/stocks/live-prices`.

**Harga live di Flutter:** `LivePrices` (`lib/data/live.dart`) menyimpan bar terakhir tiap saham dari `/stocks/live-prices` dan event `price.updated`. Chart 1D: berlangganan dulu, lalu REST `/intraday`, lalu event yang menunggu; bar dengan `ts` sama ditimpa. Harga live tidak dicampur ke candle harian, sparkline, atau layar 3D simulator (`load_quotes()` tetap harian; `load_live_quotes()` dipakai pita, Movers, Watchlist).

**Cadangan:** kalau WebSocket putus (misalnya koneksi tunnel tersendat), Flutter beralih ke polling `GET /simulations/{id}` tiap 1 detik sampai tersambung lagi. Hasil simulasi selalu tersimpan di database, jadi tidak ada yang hilang.

### 4.7 Backfill sekali saat setup (`python -m worker.backfill`)
Mode backtest (6.10) butuh forecast Chronos-2 **seperti yang akan dibuat pada tanggal mulai di masa lalu**, dan kovariat S butuh riwayat berita. Urutan:
1. Isi `stocks` dari `backend/data/stocks.csv`.
2. Harga yfinance sejak 2018-01-01 → `prices_daily`, `vol_daily`.
3. Berita Finnhub `/company-news` per ticker, **hanya `source = Benzinga`**, 2025-12-10 sampai 2026-04-28 (pecah rentang tanggal kalau satu panggilan mengembalikan ≥ 240 artikel; jaga di bawah 60 request per menit). Lalu berita Alpaca sejak 2026-04-29. Semua lewat langkah 2–4 di 4.1 (hari sentimen, relevansi, dedup, skor).
4. `sentiment_daily` untuk setiap hari bursa sejak 2025-12-10.
5. **Walk-forward:** untuk setiap hari bursa d sejak 2025-12-10, jalankan Chronos-2 dengan data yang tersedia jam 09:00 hari d, simpan ke `vol_forecasts` (`as_of_day` = d). Sekitar 1 detik per hari.
6. Putar ulang hitung κ mingguan (6.7) dari awal, sehingga `kappa_fits` berisi κ yang berlaku di setiap minggu.

Job ini idempotent dan bisa dilanjutkan kalau terputus. Setelah selesai, job harian (4.2) meneruskannya setiap hari. Backtest tinggal membaca forecast dan κ untuk tanggal mulai yang dipilih, dan data yang sama dipakai untuk menghitung coverage rentang harga di laporan.

---

## 5. Tech stack

### Backend (Python)
| Kebutuhan | Pilihan |
|---|---|
| Web framework + WebSocket | FastAPI, Uvicorn |
| Validasi data | Pydantic |
| Database | SQLAlchemy 2, Alembic (migrasi), psycopg 3 |
| Data | pandas, numpy |
| Model sentimen | Hugging Face Transformers, DeBERTa-v3-base hasil fine-tune (opsional diekspor ke ONNX, lihat bagian 9) |
| Forecast | `chronos-forecasting` (Chronos-2) |
| Sumber data | Alpaca News API dan Finnhub (REST lewat `httpx`), yfinance |
| Kalender bursa | `pandas_market_calendars` (hari libur NYSE, sama dengan eksperimen) |
| Scheduler | APScheduler di proses worker, zona waktu `America/New_York` |
| Testing | pytest |

### Frontend (Flutter)
| Kebutuhan | Pilihan (saran) |
|---|---|
| State management | Riverpod |
| HTTP | dio |
| WebSocket | web_socket_channel |
| Grafik (harga, fan chart, sparkline) | fl_chart |
| Routing | go_router |

### Riset dan eksperimen
Notebook Jupyter dan skrip training di folder `experiment/`. Output yang dipakai aplikasi: file model, tabel forecast walk-forward, dan metrik eksperimen.

---

## 6. Struktur folder (monorepo)

```
project/
├── app/                          # aplikasi volty
│   ├── PRD.md, PLAN.md, ARCHITECTURE.md, ERD.md, DESIGN.md, TIMELINE.md
│   ├── brand/                    # logo dan aset brand
│   ├── frontend/                 # Flutter
│   │   └── lib/
│   │       ├── features/         # news, stock_detail, simulator, headline_check
│   │       ├── data/             # API client, WebSocket client, model data
│   │       └── widgets/          # komponen bersama (badge, chart, disclaimer)
│   ├── backend/
│   │   ├── core/                 # logika bisnis murni, tanpa web/DB
│   │   │   ├── sentiment_day.py  # 6.1
│   │   │   ├── cleaning.py       # 6.2
│   │   │   ├── aggregation.py    # 6.4, 6.5
│   │   │   ├── volatility.py     # 6.6
│   │   │   ├── forecast.py       # 6.7: susun input (geser S), hitung κ
│   │   │   ├── price_range.py    # 6.8
│   │   │   ├── stoploss.py       # 6.9
│   │   │   └── simulator.py      # 6.10
│   │   ├── data/stocks.csv       # 50 saham: ticker, name, sector, aliases (dipisah "|")
│   │   ├── ml/                   # loader DeBERTa-v3 dan Chronos-2
│   │   ├── db/                   # model SQLAlchemy, migrasi Alembic
│   │   ├── api/                  # router FastAPI, WebSocket hub
│   │   ├── worker/               # scheduler, job runner, catch-up
│   │   └── tests/                # unit test core/ memakai contoh angka di PLAN.md
│   ├── docker-compose.yaml
│   └── .env.example
├── experiment/                   # notebook, training, eksperimen, REPORT.md
└── models/                       # file model hasil training (tidak masuk git)
```

**Kenapa `core/` dipisah:** semua rumus di `PLAN.md` bisa diuji tanpa database atau server. Contoh angka di `PLAN.md` (misalnya stop-loss moderat NVDA $164,31) langsung bisa jadi unit test.

---

## 7. Database (PostgreSQL)

### 7.1 Diagram relasi

```
stocks ──< headline_stocks >── headlines ──── headline_scores (1:1)
  │                                │
  │                                └──< label_feedback
  ├──< sentiment_daily
  ├──< prices_daily
  ├──< vol_daily
  └──< vol_forecasts

  └──< prices_intraday

kappa_fits      sim_jobs        events        pipeline_runs

paper_accounts ──< paper_orders, paper_positions, paper_trades   (client_id; order/posisi/trade juga ke stocks)
```

### 7.2 Tabel

**`stocks`** — daftar saham yang dipantau
| Kolom | Tipe | Keterangan |
|---|---|---|
| ticker | text PK | contoh `NVDA` |
| name | text | |
| sector | text | sektor GICS, dari `stocks.csv` |
| aliases | text[] | nama untuk filter relevansi (6.2), contoh `{Nvidia}` |
| is_active | boolean | |

**`headlines`** — satu baris per berita
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | bigserial PK | |
| provider | text | `alpaca` / `finnhub` |
| source_id | text | ID artikel dari provider; unique `(provider, source_id)` |
| url | text | tautan artikel; tidak unik, artikel berbeda bisa berbagi URL |
| title | text | |
| title_norm | text | judul ternormalisasi untuk dedup |
| summary | text | |
| source | text | nama media |
| published_at | timestamptz | waktu terbit (UTC) |
| sentiment_day | date | hasil aturan 6.1 |
| is_duplicate | boolean | hasil dedup judul |
| fetched_at | timestamptz | |

Index: `(sentiment_day)`, `(title_norm, published_at)`.

**`headline_stocks`** — hubungan berita ke saham (satu berita bisa untuk beberapa saham)
| Kolom | Tipe | Keterangan |
|---|---|---|
| headline_id | bigint FK | |
| ticker | text FK | |
| is_relevant | boolean | hasil filter relevansi |
| PK | (headline_id, ticker) | |

**`headline_scores`** — skor DeBERTa-v3 untuk tiap headline (satu baris per headline)
| Kolom | Tipe | Keterangan |
|---|---|---|
| headline_id | bigint PK, FK | |
| p_neg, p_neu, p_pos | real | |
| score | real | s = p_pos − p_neg |
| label | text | negative / neutral / positive |
| confidence | real | |
| model_version | text | contoh `deberta-v3-base_headlines_seed45_cw_ls0.1`, supaya terlihat kalau model di-update dan headline diberi skor ulang |
| scored_at | timestamptz | |

Aplikasi hanya memakai satu model sentimen (DeBERTa-v3), jadi tidak ada tabel `models`. Skor dipisah dari `headlines` supaya berita bisa disimpan dulu sebelum diberi skor, dan skor bisa ditimpa tanpa menyentuh data berita.

**`sentiment_daily`** — rangkuman harian per saham (6.4)
| Kolom | Tipe | Keterangan |
|---|---|---|
| ticker | text FK | |
| day | date | hari sentimen: berita dari 09:00 hari bursa sebelumnya sampai 09:00 hari ini (New York). Baris ditulis saat hari sentimen ditutup jam 09:00. |
| s | real | sentimen harian |
| n | int | jumlah berita relevan |
| PK | (ticker, day) | |

Sentimen sektor (6.5) dihitung sebagai **view** dari tabel ini, tidak disimpan.

**`prices_daily`**
| Kolom | Tipe |
|---|---|
| ticker | text FK |
| day | date |
| open, high, low, close | numeric(12,4) |
| volume | bigint |
| PK | (ticker, day) |

**`prices_intraday`** — bar 5 menit live (IEX), hanya tampilan
| Kolom | Tipe |
|---|---|
| ticker | text FK |
| ts | timestamptz (UTC, awal bar) |
| open, high, low, close | numeric(12,4) |
| volume | bigint |
| PK | (ticker, ts) |

Upsert menimpa. Retensi 30 hari. Volume IEX hanya sebagian kecil volume pasar.

**`paper_accounts`** — akun latihan: `client_id` PK, `cash` numeric(16,4) ≥ 0, `initial_cash`, `notify_id` (token acak untuk topik WebSocket), `created_at`.
**`paper_orders`** — `id` uuid, `client_id`, `ticker`, `side` (buy/sell), `type` (market/limit/stop), `qty` integer, `limit_price`, `stop_price`, `status` (open/filled/cancelled/rejected), `reason`, `fill_price`, `fill_bar_ts`, `filled_at`, `created_at`. Indeks parsial untuk order `open`.
**`paper_positions`** — PK `(client_id, ticker)`, `qty` > 0, `avg_cost` numeric(16,6).
**`paper_trades`** — satu baris per isi: `order_id`, `ticker`, `side`, `qty`, `price`, `bar_ts`, `realized_pnl` (jual), `executed_at`.

**`vol_daily`** — volatilitas historis (6.6)
| Kolom | Tipe |
|---|---|
| ticker, day | PK |
| sigma | real |

**`vol_forecasts`** — forecast Chronos-2, termasuk walk-forward untuk backtest
| Kolom | Tipe | Keterangan |
|---|---|---|
| ticker | text FK | |
| as_of_day | date | hari bursa saat forecast dibuat (jam 09:00 New York). h = 1 adalah hari itu sendiri. |
| h | smallint | 1..21 |
| q10, q50, q90 | real | kuantil volatilitas **mentah** dari Chronos-2 (belum dikali κ); σ̂(h) = κ × q50 (6.7) |
| config | text | aplikasi selalu menulis `chronos2+s` |
| PK | (ticker, as_of_day, h, config) | |

**`kappa_fits`** — faktor koreksi bias κ mingguan (6.7)
| Kolom | Tipe | Keterangan |
|---|---|---|
| valid_from | date PK | hari bursa saat κ dihitung; berlaku sampai baris berikutnya |
| kappa | real | √(rata-rata σ²_asli / q50²) |
| n_obs | int | jumlah pasangan forecast–aktual yang dipakai |
| window_start, window_end | date | rentang hari target |
| created_at | timestamptz | |

κ untuk forecast hari d = `SELECT kappa FROM kappa_fits WHERE valid_from <= d ORDER BY valid_from DESC LIMIT 1`. Kalau tabel masih kosong, pakai 1,37.

**`sim_jobs`** — antrean simulasi dan backtest
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| client_id | text | ID perangkat (tanpa login) |
| type | text | `forward` / `backtest` |
| params | jsonb | portofolio, horizon, tanggal mulai, jumlah skenario |
| status | text | `queued` / `running` / `done` / `failed` |
| progress | smallint | 0–100 |
| result | jsonb | fan chart, metrik |
| error | text | |
| created_at, started_at, finished_at | timestamptz | |

Index: `(status, created_at)`.

**`events`** — log event yang diteruskan ke WebSocket
| Kolom | Tipe |
|---|---|
| id | bigserial PK |
| type | text (`news.updated` / `forecast.updated` / `price.updated` / `account.updated` / `sim.progress` / `sim.done`) |
| payload | jsonb |
| created_at | timestamptz |

Event lebih tua dari 7 hari dihapus berkala; `price.updated` sudah dihapus setelah 1 hari.

**`label_feedback`** — tombol "label salah?"
| Kolom | Tipe |
|---|---|
| id | bigserial PK |
| headline_id | bigint FK |
| model_label, user_label | text |
| client_id | text |
| created_at | timestamptz |

**`pipeline_runs`** — catatan setiap job worker, juga dipakai untuk catch-up (4.3)
| Kolom | Tipe |
|---|---|
| id | bigserial PK |
| job | text (`fetch_news` / `daily_close` / `kappa_fit` / `backfill` / `fetch_prices`) |
| target_day | date (untuk job harian) |
| status | text |
| stats | jsonb (jumlah headline, durasi, dll.) |
| error | text |
| started_at, finished_at | timestamptz |

### 7.3 Login Google (opsional)
Login tidak wajib. Tanpa login, Flutter memakai `client_id` (UUID) di perangkat untuk riwayat simulasi, feedback label, dan akun latihan yang belum diklaim. Dengan login, client mengirim Google ID token ke `POST /auth/google`; api memverifikasi tanda tangan (JWKS Google), `iss`, `aud` (`GOOGLE_WEB_CLIENT_ID`), `exp`, `iat` (token paling lama 1 jam), dan `email_verified`, lalu mengembalikan token sesi buatan sendiri (`secrets.token_urlsafe(32)`; hanya digest SHA-256 yang disimpan di `sessions`). Tabel baru: `users`, `auth_identities`, `sessions`, kolom `paper_accounts.user_id` (unik parsial). `paper_accounts.client_id` tetap kunci utama, jadi order, posisi, trade, dan worker tidak berubah.

Klaim akun dalam satu transaksi: kunci akun milik user dulu, baru akun perangkat (urutan tetap, menghindari deadlock dengan `apply_fill`). User belum punya akun dan akun perangkat belum diklaim: diklaim (`notify_id` diganti). Selain itu dibuat akun baru `u_<32 hex>`. User sudah punya akun: dipakai, tidak pernah digabung. Sesi geser 30 hari (diperbarui paling sering sekali sejam), batas mutlak 90 hari; worker menghapus sesi kedaluwarsa tiap hari.

### 7.4 PostgreSQL sebagai antrean job dan saluran event

**Event:** setiap insert ke tabel `events` diikuti `pg_notify('events', id)` dalam transaksi yang sama. Proses api mendengarkan saluran `events` (`LISTEN`), membaca event-nya, lalu meneruskannya ke client WebSocket yang berlangganan topik terkait. Karena event juga disimpan di tabel, client yang baru tersambung ulang bisa meminta event yang terlewat sejak `id` terakhir yang ia terima.

**Antrean job:** api menulis job ke `sim_jobs` lalu memanggil `pg_notify('job_created', id)` supaya worker langsung bangun. Worker mengambil job dengan:
```sql
SELECT * FROM sim_jobs
WHERE status = 'queued'
ORDER BY created_at
FOR UPDATE SKIP LOCKED
LIMIT 1;
```
`SKIP LOCKED` memastikan dua worker tidak mengambil job yang sama, kalau nanti worker ditambah. Job yang statusnya `running` lebih dari 5 menit (misalnya karena laptop sempat mati) dikembalikan ke `queued` saat worker start.

---

## 8. API (REST)

| Method | Endpoint | Fungsi | Bagian plan |
|---|---|---|---|
| GET | `/stocks` | Daftar saham dan sektornya | 4 |
| GET | `/news/today?sector=&ticker=` | Headline terbaru (hari sentimen yang sedang berjalan), dengan skor dan waktu update terakhir | 6.4 |
| GET | `/news/days` | Semua hari sentimen yang punya berita yang bisa ditampilkan (relevan, berskor, bukan duplikat) beserta jumlah headline, terbaru dulu; dipakai kalender halaman News. `/news/today?day=` mengembalikan sampai 1500 baris pasangan headline-ticker | 6.4 |
| GET | `/news/search?q=&page=&page_size=` | Cari di seluruh headline yang bisa ditampilkan: judul memuat q, atau terhubung ke ticker dengan simbol q, atau ke saham yang nama perusahaannya memuat q. q 2-100 karakter, page_size maks 50, terbaru dulu, `{query,total,page,page_size,items}` | 6.4 |
| GET | `/stocks/live-sentiment` | S_live dan N_live semua saham (8 jam terakhir) | 6.4 |
| GET | `/sectors/today` | Sentimen per sektor, saham paling banyak diberitakan | 6.5 |
| GET | `/stocks/{ticker}` | Ringkasan: harga terakhir (`price`, close harian), `live` (bar IEX terakhir, terpisah dari `price`), sentimen, meter volatilitas | 6.4, 6.7 |
| GET | `/stocks/live-prices` | Bar terakhir semua saham + perubahan terhadap close sebelum sesinya, plus `volume` (saham IEX di sesi terakhir, dasar papan Most active). `stale` true kalau bar > 20 menit saat bursa buka, atau bukan dari sesi terakhir saat tutup | — |
| GET | `/stocks/browse?q=&kind=&tickers=&page=&page_size=` | Semua saham inti dan tambahan: `ticker`, `name`, `sector`, `kind`, `tier`, close harian terakhir dan perubahannya. `q` mencari simbol atau nama (simbol persis lalu awalan dulu), `kind` = `stock`/`etf`, `tickers` maks 50 simbol dipisah koma, `page_size` maks 50. Didaftarkan sebelum `/stocks/{ticker}` | — |
| GET | `/stocks/{ticker}/quote` | Bid/ask IEX terakhir dari `quotes_latest`: `bid`, `ask`, ukuran, `spread`, `spread_pct`, `ts`, `stale`; `quote` null kalau belum ada. Batas global yang sama dengan `live-prices` | — |
| GET | `/stocks/{ticker}/dividends` | `upcoming` (ex-date hari ini ke depan) dan `recent` (6 terakhir, dividen dan split), `trailing_12m` per saham dan `yield_12m` terhadap close terakhir | — |
| GET | `/calendar/dividends?days=30` | Ex-date dividen dan split semua saham aktif dalam 1-90 hari ke depan, maks 200 baris | — |
| GET | `/stocks/{ticker}/intraday?from=` | Bar 5 menit IEX (default: seluruh sesi terakhir yang punya data; `from` ISO 8601, maks 30 hari ke belakang), plus `market_open` dan `session_day` | — |
| GET | `/stocks/{ticker}/prices?from=&to=` | Harga harian | — |
| GET | `/stocks/{ticker}/sentiment?days=30` | Deret S dan N | 6.4 |
| GET | `/stocks/{ticker}/range?h=5&level=0.8` | Rentang harga | 6.8 |
| GET | `/paper/equity` | Kurva nilai portofolio per hari bursa (kas + saham pada close harian) sejak akun dibuat, maks 366 hari. Dihitung dari buku `paper_trades` dan `prices_daily` setiap kali dibaca, tanpa tabel snapshot; titik hari ini memakai total live | — |
| GET | `/paper/account` | Saldo, posisi (nilai dari bar terakhir), untung-rugi, token `notify`, status bursa. Header `X-Client-Id` | — |
| GET | `/paper/orders`, `/paper/trades` | 100 terakhir | — |
| POST | `/paper/orders` | Order market (langsung diisi), limit, stop; 409 kalau pasar tutup atau harga live basi | — |
| POST | `/paper/orders/{id}/cancel` | Batalkan order yang menunggu | — |
| POST | `/stoploss` | Harga stop per profil (+ peluang tersentuh). Titik awal default dan jalur peluang tersentuh memakai harga live kalau segar, kalau tidak close harian (`price_source`, `fallback_reason`). `entry_price` pengguna tetap diutamakan | 6.9 |
| POST | `/headline/check` | Cek Headline | 6.11 |
| POST | `/simulations` | Buat job simulasi atau backtest, kembalikan `job_id` | 6.10 |
| GET | `/simulations/{id}` | Status, progress, dan hasil | 6.10 |
| POST | `/feedback/label` | Tombol "label salah?" | 6.5 |
| POST | `/auth/google` | Tukar Google ID token dengan token sesi; klaim akun latihan perangkat (`claim`) | 7.3 |
| GET | `/auth/me` | User dan masa berlaku sesi (Bearer) | 7.3 |
| POST | `/auth/logout`, `/auth/logout-all` | Cabut sesi ini / semua sesi (204) | 7.3 |
| POST | `/auth/account/delete` | Body `{"confirm":"DELETE"}`; hapus akun latihan beserta order, posisi, trade, dan user (204) | 7.3 |
| GET | `/health` | Cek server, database, waktu update berita (`last_update`) dan harga live (`last_price_update`) | — |

### WebSocket: `/ws`
Client mengirim pesan berlangganan:
```json
{ "action": "subscribe", "topics": ["news", "forecast", "sim:6f1c..."], "last_event_id": 1203 }
```
`last_event_id` opsional. Kalau diisi, server mengirim dulu event yang terlewat sejak id itu.

Server mengirim event:
```json
{ "id": 1204, "type": "news.updated", "data": { "count": 12, "tickers": ["NVDA", "AAPL"] } }
{ "id": 1204, "type": "price.updated", "data": { "bars": [ { "ticker": "NVDA", "ts": "2026-12-09T15:30:00+00:00", "open": 0, "high": 0, "low": 0, "close": 0, "volume": 0 } ] } }
{ "id": 1205, "type": "sim.progress", "data": { "job_id": "6f1c...", "progress": 50 } }
{ "id": 1206, "type": "sim.done",     "data": { "job_id": "6f1c..." } }
```

**Menjaga koneksi:**
- Server mengirim `ping` tiap 30 detik. Koneksi yang diam terlalu lama bisa diputus oleh proxy, termasuk tunnel.
- Flutter otomatis menyambung ulang dengan jeda yang makin panjang (1, 2, 4, ... detik, maksimal 30 detik), lalu berlangganan ulang dengan `last_event_id`.

---

## 9. Model di produksi

| Model | Dijalankan di | Perkiraan ukuran (float32) |
|---|---|---|
| DeBERTa-v3-base (sentimen) | api (Cek Headline) + worker (skor berita) | ±0,7 GB |
| Chronos-2 | worker saja | ±0,5 GB (120 juta parameter) |

Karena api dan worker sama-sama memuat DeBERTa-v3, totalnya sekitar 2 GB RAM. Di laptop dengan RAM 8 GB masih bisa, asal browser dan IDE tidak terlalu banyak terbuka.

**Kalau RAM terasa sempit:**
1. Ekspor model sentimen ke **ONNX int8**. Ukurannya biasanya sekitar 4 kali lebih kecil dan inference di CPU lebih cepat. Penurunan akurasinya diukur dan dilaporkan, sekalian menjadi bahan bagian biaya komputasi di laporan.
2. Kalau laptop punya GPU, Chronos-2 dan batch scoring di worker bisa memakai GPU.

---

## 10. Deployment

### Komponen
| Komponen | Tempat |
|---|---|
| api, worker, PostgreSQL | Laptop, lewat Docker Compose |
| Akses publik ke api (REST dan WebSocket) | Cloudflare Tunnel, yang mendukung koneksi WebSocket |
| Flutter web | Vercel, otomatis dapat domain gratis `<nama>.vercel.app` |
| APK Android | Dibagikan langsung ke tester, dengan URL API dari tunnel |

### Docker Compose
```yaml
services:
  db:          # postgres:16, volume untuk data
  api:         # build ./backend, perintah: uvicorn api.main:app
  worker:      # build ./backend, perintah: python -m worker.main
  cloudflared: # cloudflare/cloudflared, perintah: tunnel run (token dari .env)
```
api dan worker memakai image yang sama, hanya perintahnya yang berbeda. Dengan `cloudflared` di dalam Compose, satu perintah `docker compose up` menyalakan semuanya.

### URL tunnel harus tetap
Ada dua jenis Cloudflare Tunnel:

| Jenis | URL | Cocok? |
|---|---|---|
| Quick tunnel (`trycloudflare.com`) | Acak dan berubah setiap kali dijalankan | ❌ Flutter web di Vercel dan APK tester akan menunjuk ke URL lama |
| **Named tunnel** dengan domain sendiri | Tetap, misalnya `api.<domain>` | ✅ Disarankan |

**Cloudflare Tunnel tidak memberi domain tetap secara gratis.** Quick tunnel hanya memberi subdomain acak `*.trycloudflare.com` yang berganti setiap kali dijalankan ulang. Named tunnel butuh domain milik sendiri yang DNS-nya dikelola Cloudflare (domain murah, nameserver dipindah ke Cloudflare). Berbeda dengan Vercel, yang langsung memberi `*.vercel.app` untuk frontend.

**Alternatif kalau tidak punya domain:** jalankan Flutter web juga dari laptop (disajikan oleh FastAPI atau container nginx) dan buka lewat quick tunnel yang sama. Dengan begitu, frontend dan backend selalu berada di URL yang sama, sehingga perubahan URL tidak merusak apa pun. Kekurangannya, URL harus dibagikan ulang ke tester setiap kali tunnel dijalankan ulang, dan APK harus memakai URL yang bisa diatur dari dalam aplikasi.

### Risiko deploy di laptop
| Risiko | Penanganan |
|---|---|
| Laptop mati atau sleep → aplikasi tidak bisa diakses | Matikan sleep otomatis selama demo dan user testing. Jadwalkan sesi user testing di waktu laptop pasti menyala. |
| Scheduler tidak jalan saat laptop mati → data tertinggal | Logika catch-up (4.3). |
| Internet rumah lambat atau putus | Uji kecepatan respons lewat tunnel sebelum user testing. Siapkan hotspot cadangan. |
| Data hilang kalau container dihapus | PostgreSQL memakai Docker volume. Backup (`pg_dump`) sebelum demo dan user testing. |

### Konfigurasi
| Variabel | Isi |
|---|---|
| `DATABASE_URL` | koneksi PostgreSQL |
| `ALPACA_API_KEY`, `ALPACA_API_KEY_SECRET` | **hanya di backend**, sumber berita utama |
| `FINNHUB_API_KEY` | **hanya di backend**, untuk backfill dan cadangan |
| `MODEL_DIR` | folder DeBERTa-v3 hasil fine-tune (`deberta-v3-base_headlines_seed45_cw_ls0.1`) |
| `CHRONOS_REVISION` | revisi bobot `amazon/chronos-2` di Hugging Face yang dikunci |
| `CORS_ORIGINS` | domain Vercel |
| `CLOUDFLARE_TUNNEL_TOKEN` | token named tunnel |
| `API_BASE_URL` | di Flutter, saat build |

---

## 11. Opsi B: dengan Spring Boot

Kalau tim tetap mau memakai Spring Boot, pembagian yang masuk akal:

```
Flutter ──▶ Spring Boot (core API)    ──▶ PostgreSQL
              - REST untuk semua data          ▲
              - sim_jobs, feedback             │
              │ HTTP internal                  │
              ▼                                │
            FastAPI (ML service) ──────────────┘
              - inference sentimen
              - pipeline berita dan forecast (worker)
              - simulator (numpy)
```

**Pertimbangan:**
- Logika berbasis angka (simulator, rentang harga, stop-loss) paling mudah ditulis di Python dengan numpy, jadi tetap di FastAPI. Spring Boot akhirnya sebagian besar hanya meneruskan request.
- Menambah satu bahasa, satu build, satu container, dan komunikasi antar service yang harus di-debug.
- Rubrik tidak memberi nilai tambahan untuk jumlah framework. Bobot terbesar ada di eksperimen dan analisis model.

**Saran:** mulai dengan FastAPI saja. Karena logika ada di `core/` dan batas modulnya jelas, memindahkan bagian non-ML ke Spring Boot nanti tetap memungkinkan.

---

## 12. Keamanan dan keandalan dasar

- **Rate limit** untuk `POST /headline/check` dan `POST /simulations` per `client_id`; `GET /stocks/live-prices` dan `GET /stocks/{ticker}/intraday` memakai batas global 300 per menit. Ini penting karena backend berjalan di laptop dan bisa diakses publik lewat tunnel.
- **Batas input:** headline maksimal 300 karakter, portofolio maksimal 10 saham, skenario maksimal 10.000, horizon maksimal 63 hari bursa.
- **Retry dengan jeda** saat Alpaca, Finnhub, atau yfinance gagal, lalu catat di `pipeline_runs`. Kalau fetch gagal, aplikasi tetap menampilkan data terakhir beserta waktu update-nya.
- **Idempotent:** menjalankan ulang job di hari yang sama tidak menggandakan data (memakai `INSERT ... ON CONFLICT DO UPDATE`).
- **Port database tidak dibuka ke luar.** Hanya api yang diekspos lewat tunnel.

---

## 13. Pengujian

| Jenis | Isi |
|---|---|
| Unit test `core/` | Semua contoh angka di `PLAN.md`: hari sentimen per jam terbit, S = +0,28, σ ≈ 3,1%, κ × q50 = 1,21 × 2,07% ≈ 2,5%, rentang NVDA $172,2–$198,7, stop moderat $164,31. Hitung κ: data buatan dengan σ_asli = 1,3 × q50 menghasilkan κ = 1,3; dengan kurang dari 20 hari target, κ lama dipakai |
| Test pipeline | Data contoh kecil dari fetch sampai `sentiment_daily` terisi, termasuk catch-up setelah "laptop mati" 2 hari |
| Test API | Endpoint utama mengembalikan format yang benar |
| Test WebSocket | Event `sim.progress` dan `sim.done` sampai ke client. Setelah koneksi diputus paksa, client menyambung ulang dan menerima event yang terlewat. |
| Uji lewat tunnel | Alur lengkap di Flutter web (Vercel) dan APK, dari jaringan lain (misalnya HP dengan data seluler), termasuk WebSocket |

---

## 14. Urutan pembangunan

1. Docker Compose + skema database + migrasi.
2. Modul `core/` beserta unit test.
3. Worker: fetch berita (Alpaca) → skor → `sentiment_daily`, termasuk catch-up.
4. Worker: job harian harga → volatilitas → κ → forecast.
5. Backfill (4.7): harga sejak 2018, berita Finnhub + Alpaca sejak 10 Des 2025, forecast walk-forward, `kappa_fits`.
6. API baca data + Cek Headline.
7. Flutter: Cek Headline → Berita Hari Ini → Detail Saham.
8. Tabel `events` + `LISTEN/NOTIFY` + WebSocket hub, lalu job simulasi dan halaman Simulator.
9. Mode backtest (membaca forecast dan κ hasil backfill).
10. Cloudflare Tunnel + deploy Flutter web ke Vercel, uji end-to-end dari jaringan lain.
