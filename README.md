<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="app/brand/volty-logo-dark.svg">
  <img src="app/brand/volty-logo.svg" alt="volty" width="320">
</picture>

**Pahami berita dan risiko 50 saham AS populer, dalam bahasa Indonesia.**

[Buka aplikasi: voltyapp.vercel.app](https://voltyapp.vercel.app) · [Arsitektur](app/ARCHITECTURE.md) · [Laporan eksperimen](experiment/REPORT.md) · [Deploy](app/DEPLOY.md)

</div>

---

## Apa itu volty

volty membantu investor ritel Indonesia yang membeli saham AS. Aplikasi ini mengambil headline berita, memberi skor sentimen dengan model **DeBERTa-v3-base** yang kami fine-tune sendiri, lalu memakai skor itu sebagai masukan **Chronos-2** (zero-shot) untuk meramal **volatilitas** harian 1 sampai 21 hari ke depan. Dari ramalan itu aplikasi menampilkan rentang harga, *smart stop-loss*, dan simulasi portofolio.

Fitur utama:

| Fitur | Isi |
|---|---|
| **Cek Headline** | Tempel satu headline berbahasa Inggris, dapat label (negatif, netral, positif) beserta probabilitasnya |
| **Berita Hari Ini** | Berita 50 saham, dengan skor sentimen per berita dan per saham, diperbarui tiap 30 menit |
| **Volatilitas dan rentang harga** | Rentang harga 1 sampai 63 hari dengan tingkat keyakinan 80% atau 95%, plus meter volatilitas |
| **Smart Stop-Loss** | Tiga level stop (konservatif, moderat, agresif) dari volatilitas yang diramal, dan peluang stop tersentuh |
| **Simulator portofolio** | Monte Carlo (block bootstrap) dengan fan chart, VaR, CVaR, max drawdown, dan mode backtest |
| **Akun latihan** | Uang virtual 100.000 USD, order market, limit, dan stop yang dicocokkan dengan harga 5 menit |
| Lainnya | Watchlist, movers, sektor, halaman belajar, login Google |

> volty bukan saran investasi dan tidak mengeksekusi order sungguhan.

---

## Arsitektur

*Modular monolith* yang berjalan sebagai dua proses dari codebase yang sama, `api` dan `worker`, dengan PostgreSQL sebagai penyimpan data, antrean job, dan saluran event (`LISTEN/NOTIFY`). Tidak ada Redis atau Kafka.

```mermaid
flowchart TB
    subgraph Client
        web["Flutter web (Vercel)"]
        apk["APK Android"]
    end

    web -- "HTTPS (REST) + WebSocket" --> proxy
    apk -- "HTTPS (REST) + WebSocket" --> proxy

    subgraph Server["Server (Docker Compose)"]
        proxy["Caddy / Cloudflare Tunnel<br/>HTTPS"]
        api["api (FastAPI)<br/>REST, WebSocket hub,<br/>Cek Headline, Stop-Loss"]
        worker["worker (APScheduler)<br/>berita, harga, job harian,<br/>Chronos-2, simulasi"]
        db[("PostgreSQL<br/>data, antrean job, event")]
        proxy --> api
        api <--> db
        worker <--> db
    end

    worker --> alpaca["Alpaca News + harga 5 menit"]
    worker --> finnhub["Finnhub (cadangan berita)"]
    worker --> yf["yfinance (harga harian)"]
```

**Pembagian tugas**

- **`api`** menjawab request secepat mungkin: baca data, Cek Headline (inference DeBERTa), stop-loss, dan meneruskan event ke client lewat WebSocket. Pekerjaan lebih dari sekitar 1 detik tidak dikerjakan di sini.
- **`worker`** mengerjakan semua yang berat atau terjadwal. Kalau worker sibuk, API tetap responsif.

**Jadwal worker**

| Job | Kapan | Isi |
|---|---|---|
| Berita | tiap 30 menit | ambil headline baru, skor dengan DeBERTa, hitung sentimen live 8 jam |
| Harga live | tiap menit saat bursa NYSE buka | bar 5 menit untuk tampilan dan akun latihan |
| Job harian | 09:00 waktu New York | tutup sentimen harian, hitung volatilitas, jalankan Chronos-2 untuk 50 saham |
| Catch-up | saat worker start | susul berita, harga, dan forecast yang terlewat |

**Stack:** Flutter (web dan Android), FastAPI, PostgreSQL 16, Docker Compose, Alembic, PyTorch + Transformers, Chronos-2 (`amazon/chronos-2`).

Dokumen rinci: [`ARCHITECTURE.md`](app/ARCHITECTURE.md) (alur data, tabel, deployment), [`PLAN.md`](app/PLAN.md) (logika bisnis dan rumus), [`PRD.md`](app/PRD.md) (kontrak API), [`ERD.md`](app/ERD.md) (database).

---

## Pipeline

```mermaid
flowchart LR
    A["Headline<br/>Alpaca / Finnhub"] --> B["Bersihkan, tentukan<br/>hari sentimen (batas 09:00 NY)"]
    B --> C["Relevansi per saham<br/>dan dedup"]
    C --> D["DeBERTa-v3<br/>s = p_pos - p_neg"]
    D --> E["Ringkasan harian<br/>S dan N per saham"]
    E --> F["Chronos-2<br/>target ln sigma,<br/>kovariat S"]
    P["Harga yfinance"] --> G["Volatilitas harian sigma"]
    G --> F
    F --> H["sigma_hat = kappa x exp(q50)"]
    H --> I["Rentang harga,<br/>stop-loss, simulator"]
```

Sentimen headline bernilai `s = p_pos − p_neg` (antara −1 dan 1). `S` adalah rata-rata harian per saham dan `N` jumlah berita. Chronos-2 meramal **ln σ**, jadi `exp(q50)` adalah median dan selalu di bawah rata-rata. Untuk mengoreksinya dipakai satu faktor skala **κ** yang dihitung ulang tiap minggu dari 60 hari bursa terakhir.

---

## Eksperimen model sentimen: `experiment/main_colab.ipynb`

Notebook ini melatih dan membandingkan lima model untuk klasifikasi sentimen headline keuangan (negative, positive, neutral). Dirancang untuk Google Colab dengan GPU.

**1. Data.** Empat sumber digabung: Mendeley (10.957 headline pertama; sisanya parafrase buatan dengan label tidak andal), SentFin, Investing.com, dan Canadian. Kolom diseragamkan menjadi `text` dan `sentiment`.

**2. Pembersihan.** `html.unescape`, emoji diubah jadi teks, headline kosong dibuang, lalu headline dengan **label bertentangan** dan **duplikat** (tanpa membedakan huruf besar/kecil) dibuang.

**3. Split.** 70% train, 15% validasi, 15% test (test 4.967 headline), stratifikasi per kelas, `random_state=42`.

**4. Training.** Lima model dilatih dengan pengaturan yang sama:

| Pengaturan | Nilai |
|---|---|
| Learning rate | 2e-5 |
| Batch size | 32 |
| Epoch | 5, ambil epoch dengan macro-F1 validasi terbaik |
| Optimizer | AdamW, weight decay 0,01 |
| Jadwal | warmup 10%, lalu turun linear |
| Panjang maksimum | 64 token |
| Seed | 45 |
| Loss | cross-entropy dengan class weight dan label smoothing 0,1 |

**5. Evaluasi.** Macro-F1 per model, kurva training, skor per sumber data, dan confusion matrix. Setelah itu model diuji juga pada PhraseBank, Twitter, FiQA, dan 150 headline Alpaca yang dilabeli manual dari aplikasi.

**Hasil (headline test split):**

| Model | Macro-F1 validasi | Macro-F1 test | Akurasi test |
|---|---|---|---|
| BERT-base | 0,8391 | 0,8394 | 0,8377 |
| FinBERT-pretrain | 0,8367 | 0,8420 | 0,8393 |
| FinBERT-tone | 0,8390 | 0,8410 | 0,8391 |
| RoBERTa-base | 0,8505 | **0,8533** | 0,8512 |
| **DeBERTa-v3-base** | **0,8510** | 0,8499 | 0,8484 |

Model dipilih dengan **macro-F1 validasi**, bukan skor test, sehingga DeBERTa-v3-base yang dipakai aplikasi (`deberta-v3-base_headlines_seed45_cw_ls0.1`). Selisihnya dengan RoBERTa-base di test hanya 0,003, dan analisis ketahanan lintas dataset ada di [`REPORT.md`](experiment/REPORT.md).

**Menjalankan.** Buka notebook di Colab dengan runtime GPU, taruh dataset di folder `dataset/` sesuai path di sel data, lalu jalankan berurutan. Sel yang menyalin hasil ke Google Drive dan sel training DeBERTa sengaja dikomentari: aktifkan sesuai kebutuhan. Dependensi ada di [`experiment/requirements-colab.txt`](experiment/requirements-colab.txt).

### Eksperimen Chronos-2: `experiment/chronos.ipynb`

Menguji apakah Chronos-2 bisa meramal volatilitas 50 saham tanpa dilatih, dan apakah skor sentimen membantu.

- Chronos-2 mentah **kalah dari EWMA**, karena `exp(q50)` adalah median. Dengan satu faktor skala (κ ≈ 1,21, dipilih di periode tuning) hasilnya **mengalahkan EWMA sekitar 6%** (QLIKE) di periode tuning maupun test.
- Menambahkan sentimen sebagai kovariat **tidak memberi hasil yang konsisten**: membaik di periode test dan memburuk di periode tuning, dengan besar sekitar 1 sampai 3% QLIKE. Jadi kami tidak mengklaim bahwa berita pasti memperbaiki ramalan volatilitas.
- Aplikasi tetap memakai sentimen sebagai kovariat karena itu desain produk yang ditetapkan sebelum hasil keluar, bukan karena data membuktikan manfaatnya.

Rincian lengkap ada di bagian 9 [`REPORT.md`](experiment/REPORT.md).

---

## Menjalankan

### Cara cepat: buka langsung

**[voltyapp.vercel.app](https://voltyapp.vercel.app)**

Ini hanya frontend. Data berasal dari backend yang berjalan terpisah, jadi kalau halaman terbuka tetapi data tidak termuat, backend sedang tidak aktif.

### Cara lokal

**Kebutuhan:** Docker Desktop, Flutter SDK, dan akun gratis [Alpaca](https://alpaca.markets) dan [Finnhub](https://finnhub.io) untuk data berita dan harga. GPU NVIDIA bersifat opsional.

**1. Backend (folder `app/`)**

```bash
cd app
cp .env.example .env
# isi POSTGRES_PASSWORD, ALPACA_API_KEY, ALPACA_API_KEY_SECRET, FINNHUB_API_KEY
```

Taruh folder model di `app/models/deberta-v3-base_headlines_seed45_cw_ls0.1/`. Folder ini tidak ada di git (sekitar 0,7 GB); hasilkan dengan notebook di atas. Chronos-2 diunduh otomatis dari Hugging Face saat pertama dipakai.

```bash
docker compose up -d --build
```

Perintah itu menjalankan `db`, `api`, dan `worker`; migrasi database berjalan otomatis saat `api` start. API ada di http://localhost:8000 (cek `http://localhost:8000/health`).

Tanpa GPU, hapus blok `deploy:` (reservasi `nvidia`) pada service `api` dan `worker` di `docker-compose.yaml`.

Database yang masih kosong perlu diisi dulu (harga sejak 2018, berita, dan forecast historis):

```bash
docker compose run --rm worker python -m worker.backfill
```

**2. Frontend (folder `app/frontend/volty_app/`)**

```bash
cd app/frontend/volty_app
flutter pub get
flutter run -d chrome --web-port=3000
```

Gunakan port **3000** dan buka lewat `http://localhost:3000` (bukan `127.0.0.1`), karena CORS backend hanya mengizinkan alamat itu. Untuk mengarah ke backend lain:

```bash
flutter run -d chrome --web-port=3000 --dart-define=API_URL=https://alamat-api-kamu
```

**3. Tes**

```bash
cd app/backend && pytest          # backend
cd app/frontend/volty_app && flutter test   # frontend
```

### Deploy ke server

Panduan lengkap memasang seluruh stack (api, worker, db, Caddy untuk HTTPS) di VPS ada di [`app/DEPLOY.md`](app/DEPLOY.md).

---

## Struktur repo

```
.
├── app/
│   ├── backend/            FastAPI (api), worker, core (rumus), db (Alembic), tests
│   ├── frontend/volty_app/ Flutter (web + Android)
│   ├── brand/              logo dan aset merek
│   ├── docker-compose.yaml        stack lokal
│   ├── docker-compose.prod.yaml   tambahan untuk server (tanpa GPU, HTTPS lewat Caddy)
│   ├── ARCHITECTURE.md  PLAN.md  PRD.md  ERD.md  DEPLOY.md
├── experiment/
│   ├── main_colab.ipynb    training dan evaluasi 5 model sentimen
│   ├── chronos.ipynb       eksperimen Chronos-2 dan kovariat sentimen
│   ├── REPORT.md           laporan lengkap semua tahap eksperimen
│   └── slides.html         slide presentasi
└── documents/              proposal dan laporan akhir
```
