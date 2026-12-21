# ERD dan Logika Bisnis Database: volty

Dokumen ini menjelaskan setiap tabel di database dari sisi logika bisnis: apa yang diwakili, kapan barisnya dibuat, dan fitur mana yang memakainya. Nomor seperti "6.4" merujuk ke `PLAN.md`. Detail tipe kolom dan index ada di `ARCHITECTURE.md` bagian 7.

---

## 1. Diagram

```mermaid
erDiagram
  STOCKS ||--o{ HEADLINE_STOCKS : "disebut di"
  HEADLINES ||--o{ HEADLINE_STOCKS : "menyebut"
  HEADLINES ||--o| HEADLINE_SCORES : "diberi skor"
  HEADLINES ||--o{ LABEL_FEEDBACK : "dikoreksi"
  STOCKS ||--o{ SENTIMENT_DAILY : "punya"
  STOCKS ||--o{ PRICES_DAILY : "punya"
  STOCKS ||--o{ VOL_DAILY : "punya"
  STOCKS ||--o{ VOL_FORECASTS : "punya"
  STOCKS {
    text ticker PK
    text name
    text sector
    text_array aliases
    bool is_active
  }
  HEADLINES {
    bigint id PK
    text provider UK
    text source_id UK
    text url
    text title
    text title_norm
    text summary
    text source
    timestamptz published_at
    date sentiment_day
    bool is_duplicate
    timestamptz fetched_at
  }
  HEADLINE_STOCKS {
    bigint headline_id PK, FK
    text ticker PK, FK
    bool is_relevant
  }
  HEADLINE_SCORES {
    bigint headline_id PK, FK
    real p_neg
    real p_neu
    real p_pos
    real score
    text label
    real confidence
    text model_version
    timestamptz scored_at
  }
  SENTIMENT_DAILY {
    text ticker PK, FK
    date day PK
    real s
    int n
  }
  PRICES_DAILY {
    text ticker PK, FK
    date day PK
    numeric open
    numeric high
    numeric low
    numeric close
    bigint volume
  }
  VOL_DAILY {
    text ticker PK, FK
    date day PK
    real sigma
  }
  VOL_FORECASTS {
    text ticker PK, FK
    date as_of_day PK
    smallint h PK
    text config PK
    real q10
    real q50
    real q90
  }
  KAPPA_FITS {
    date valid_from PK
    real kappa
    int n_obs
    date window_start
    date window_end
  }
  LABEL_FEEDBACK {
    bigint id PK
    bigint headline_id FK
    text model_label
    text user_label
    text client_id
    timestamptz created_at
  }
  SIM_JOBS {
    uuid id PK
    text client_id
    text type
    jsonb params
    text status
    smallint progress
    jsonb result
    text error
    timestamptz created_at
  }
  EVENTS {
    bigint id PK
    text type
    jsonb payload
    timestamptz created_at
  }
  PIPELINE_RUNS {
    bigint id PK
    text job
    date target_day
    text status
    jsonb stats
    timestamptz started_at
  }
```

### Empat kelompok tabel
| Kelompok | Tabel | Isi |
|---|---|---|
| Berita dan sentimen | `stocks`, `headlines`, `headline_stocks`, `headline_scores` | Berita mentah, saham yang dibahas, dan skor DeBERTa-v3 |
| Data harian per saham | `sentiment_daily`, `prices_daily`, `vol_daily`, `vol_forecasts` | Satu baris per saham per hari bursa (forecast: per hari forecast dan per h) |
| Kalibrasi | `kappa_fits` | Faktor koreksi bias κ, satu baris per minggu |
| Operasional | `sim_jobs`, `events`, `pipeline_runs` | Antrean simulasi, log event untuk WebSocket, catatan job worker |
| Feedback | `label_feedback` | Koreksi label dari user |

---

## 2. Jadwal yang menentukan isi tabel

Semua waktu dalam zona `America/New_York` (6.1).

| Waktu | Yang terjadi di database |
|---|---|
| Tiap 30 menit | Berita baru masuk ke `headlines`, `headline_stocks`, `headline_scores`. Sentimen live 8 jam dihitung ulang. Event `news.updated` ditulis ke `events`. |
| **09:00 setiap hari bursa** | Hari sentimen ditutup → `sentiment_daily` hari ini ditulis. Harga kemarin → `prices_daily` dan `vol_daily`. Hari bursa pertama tiap minggu → satu baris `kappa_fits`. Chronos-2 → `vol_forecasts` dengan `as_of_day` = hari ini. Event `forecast.updated`. |
| Sekali saat setup | Backfill: `stocks` dari `stocks.csv`, harga sejak 2018, berita sejak 10 Des 2025, `sentiment_daily`, `vol_forecasts` walk-forward, dan `kappa_fits` untuk seluruh periode itu (ARCHITECTURE 4.7). |
| 09:30 | Bursa buka. Forecast hari ini sudah tersedia. |
| 16:00 | Bursa tutup. Harga hari ini baru diambil besok pagi jam 09:00. |
| Tiap menit, 09:30-16:05 | Bar 5 menit IEX masuk `prices_intraday` (menimpa bar yang direvisi), event `price.updated`. Tidak menyentuh tabel harian. |
| Kapan saja | User menjalankan simulasi → `sim_jobs`. User mengoreksi label → `label_feedback`. |

---

## 3. Penjelasan per tabel

Untuk memudahkan, semua penjelasan memakai satu contoh berita:

> *"Nvidia shares slump after export restrictions widen"*, terbit **Kamis 16:20** waktu New York (setelah bursa tutup).

### 3.1 `stocks`: daftar saham yang dipantau
Data master, diisi sekali saat setup dari `backend/data/stocks.csv` (50 saham).
- `sector` (11 sektor GICS, diisi manual di CSV) dipakai untuk pengelompokan di Berita Hari Ini (6.5).
- `aliases` dipakai filter relevansi (6.2). NVDA → `{Nvidia}`, sehingga berita yang menyebut "Nvidia" dianggap membahas NVDA walaupun ticker-nya tidak disebut.
- `is_active` supaya saham bisa dikeluarkan dari pantauan tanpa menghapus datanya.

Hampir semua tabel lain terhubung ke sini lewat `ticker`.

### 3.2 `headlines`: satu baris per berita
Dibuat saat worker mengambil berita (tiap 30 menit). Contoh berita masuk sebagai satu baris pada fetch Kamis sekitar 16:30.
- `provider` mencatat asal berita: `alpaca` (live, sejak 29 Apr 2026) atau `finnhub` (backfill 10 Des 2025 – 28 Apr 2026, dan cadangan). ID artikel hanya unik di dalam satu provider, jadi yang unik adalah pasangan `(provider, source_id)`.
- `url` **tidak unik**, karena artikel berbeda bisa berbagi URL. Berita yang sama dari provider lain ditangani oleh dedup judul di bawah.
- `title_norm` adalah judul yang dinormalisasi. Kalau ada baris lain dengan `title_norm` sama dalam 48 jam, baris yang lebih baru ditandai `is_duplicate = true` (dedup judul).
- `published_at` adalah waktu terbit asli (UTC). `sentiment_day` adalah hasil aturan 6.1: terbit Kamis 16:20, setelah batas 09:00 Kamis, jadi `sentiment_day` = **Jumat**.

Keduanya disimpan dengan sengaja. `published_at` adalah fakta yang tidak berubah, sedangkan `sentiment_day` hasil hitungan. Kalau aturan hari sentimen diubah, kolom ini bisa dihitung ulang tanpa mengambil ulang berita.

### 3.3 `headline_stocks`: berita ini membahas saham apa
Relasi **many-to-many**. Satu berita bisa membahas beberapa saham ("Apple and Microsoft beat earnings" → 2 baris), dan satu saham punya banyak berita.

Contoh kita: satu baris `(berita, NVDA, is_relevant = true)`, karena judulnya menyebut "Nvidia".

Berita yang dikirim provider di bawah NVDA tapi tidak menyebut Nvidia sama sekali tetap disimpan dengan `is_relevant = false`. Datanya tidak hilang, dan filter relevansi bisa diperiksa atau diubah nanti.

### 3.4 `headline_scores`: skor sentimen setiap berita
- Aplikasi hanya memakai satu model sentimen, **DeBERTa-v3-base** hasil eksperimen (dilatih pada dataset headline, Bagian 12 di `experiment/REPORT.md`). Karena itu tidak ada tabel `models`.
- Satu berita = satu baris skor (relasi 1:1 dengan `headlines`). Contoh kita: `p_neg = 0,88`, `score = −0,84`, `label = negative`, `confidence = 0,88`.
- Primary key `headline_id` memastikan satu berita hanya punya satu skor. Kalau diberi skor ulang, nilainya ditimpa.
- `model_version` mencatat versi model yang memberi skor. Kalau model di-update di tengah proyek, semua headline diberi skor ulang dan `sentiment_daily` dihitung ulang, supaya isinya tidak bercampur.

Skor dipisah dari `headlines` supaya berita bisa disimpan dulu walaupun scoring gagal, lalu diberi skor di fetch berikutnya.

**Sentimen live 8 jam (6.4)** tidak punya tabel sendiri. Nilainya dihitung langsung dari tabel ini (gabung `headlines` dan `headline_stocks`) untuk berita yang terbit dalam 8 jam terakhir, setiap kali fetch selesai. Contoh berita kita langsung menurunkan badge live NVDA Kamis malam, sebelum forecast berikutnya dibuat.

### 3.5 `sentiment_daily`: rangkuman per saham per hari sentimen
Ditulis **sekali per hari bursa, jam 09:00**, saat hari sentimen ditutup. Untuk NVDA hari Jumat, worker mengambil semua berita yang:
- `sentiment_day` = Jumat dan `is_duplicate = false` (dari `headlines`),
- `is_relevant = true` untuk NVDA (dari `headline_stocks`),
- skornya dari `headline_scores`,

lalu menghitung `s` (rata-rata berbobot confidence) dan `n` (jumlah berita) sesuai 6.4. Hasilnya satu baris `(NVDA, Jumat, s, n)`, yang sudah memasukkan berita laporan keuangan Kamis 16:20.

**Saham tanpa berita tetap dapat baris** dengan `s = 0` dan `n = 0`. Alasannya:
- Chronos-2 butuh deret harian tanpa bolong.
- Baris berisi nol berarti "sudah dicek, memang tidak ada berita", berbeda dengan baris yang tidak ada ("belum diproses", misalnya laptop mati).
- Di tampilan, `n = 0` ditampilkan sebagai "Tidak ada berita", bukan badge netral.

Akhir pekan dan hari libur tidak punya baris, karena beritanya sudah masuk ke hari bursa berikutnya.

Sentimen sektor (6.5) dihitung sebagai **view** dari tabel ini, tidak disimpan.

### 3.6 `prices_daily` dan `vol_daily`: harga dan volatilitas yang sudah terjadi
- Jam 09:00 Jumat, worker menyimpan harga **Kamis** NVDA ke `prices_daily`. Harga Kamis sudah final sejak bursa tutup 16:00 Kamis.
- `vol_daily` menghitung σ Kamis dengan rumus 6.6. Perhitungannya butuh **dua baris harga**: close Rabu (bagian overnight) dan open/high/low/close Kamis.
- Harga Jumat baru masuk Senin 09:00, karena bursa Jumat belum buka saat forecast Jumat dibuat.

### 3.6b `prices_intraday`: harga live untuk tampilan
Satu baris per saham per bar 5 menit (`ts` = awal bar, UTC), dari Alpaca feed IEX. Hanya untuk tampilan dan trading virtual; **tidak dipakai** `prices_daily`, `vol_daily`, σ, forecast, atau simulasi. Bar yang masih berjalan ditimpa di poll berikutnya. Saham yang sepi di IEX bisa tidak punya bar di sebuah interval. Retensi 30 hari.

### 3.6b2 `quotes_latest` dan `corporate_actions` (migrasi 0008)
`quotes_latest`: satu baris per saham, bid/ask IEX terakhir (`bid`, `ask`, ukuran, `ts`), ditimpa tiap poll harga. Sisi tanpa order bernilai null. Hanya tampilan.
`corporate_actions`: dividen tunai dan split dari Alpaca, PK `(ticker, kind, ex_date, special)`. `kind` = `dividend` (`amount` per saham) atau `split` (`new_rate`/`old_rate`, reverse split bila `new_rate < old_rate`). Diisi worker sekali sehari untuk 400 hari ke belakang dan 180 hari ke depan.

### 3.6b3 Saham tambahan (kolom `stocks.kind` dan `stocks.extended`, migrasi 0009)
`stocks` memuat dua tingkat. **Inti**: 50 saham dari `data/stocks.csv` (`is_active` true) dengan berita, sentimen, forecast, dan sektor. **Tambahan** (`extended` true, `is_active` false): sekitar 535 saham S&P 500 dan Nasdaq-100 plus 64 ETF populer dari `data/universe.csv`, hanya dengan harga, bid/ask, dividen, dan trading virtual. `kind` = `stock` atau `etf` (ETF bersektor `ETF`). Semua job berita, sentimen, forecast, dan volatilitas memfilter `is_active`, jadi saham tambahan tidak ikut. Harga hariannya (5 tahun, bar SIP `adjustment=all`) masuk `prices_daily`; bar 5 menitnya ke `prices_intraday` dengan retensi 7 hari, bukan 30.

### 3.6c Akun latihan (`paper_*`)
Buku catatan uang virtual per `client_id`, terpisah dari semua data pasar dan tidak memengaruhi forecast. `paper_accounts` menyimpan kas (awal 100.000 USD); `paper_orders` menyimpan order (market diisi seketika, limit/stop menunggu sampai bar menyentuh harganya); `paper_positions` menyimpan jumlah dan harga rata-rata; `paper_trades` mencatat tiap isi beserta bar yang dipakai dan untung-rugi yang terealisasi. `paper_accounts.notify_id` adalah token acak untuk sinyal WebSocket, bukan identitas. Kolom `paper_accounts.user_id` (nullable, unik bila terisi, `on delete set null`) mengaitkan akun latihan dengan user yang login.

### 3.6d Login Google (`users`, `auth_identities`, `sessions`)
`users` menyimpan email, nama, avatar, dan `username` kustom (nullable, 2-24 karakter lewat CHECK, tidak unik; migrasi 0007). `auth_identities` menghubungkan user ke penyedia login (`provider` = `google`, `subject` = ID Google, unik per pasangan); satu user bisa punya beberapa identitas. `sessions` menyimpan hanya hash token (`token_hash`, bytea, unik), platform (`web`/`android`), `expires_at`, dan `revoked_at`; token asli tidak pernah disimpan. Menghapus user menghapus identitas dan sesinya.

### 3.7 `vol_forecasts`: hasil forecast Chronos-2
Ditulis jam 09:00 setiap hari bursa. Forecast Jumat 09:00 menghasilkan 21 baris untuk NVDA:

| as_of_day | h | Hari yang diprediksi |
|---|---|---|
| Jumat | 1 | **Jumat (hari ini)** |
| Jumat | 2 | Senin |
| Jumat | 3 | Selasa |
| … | … | … |
| Jumat | 21 | sekitar 1 bulan bursa ke depan |

- `as_of_day` adalah hari forecast dibuat (jam 09:00). Kolom ini yang membuat mode backtest jujur: backtest dari 1 Agustus membaca forecast dengan `as_of_day` = 1 Agustus, yaitu forecast yang memang bisa dibuat pagi itu.
- `config` = `chronos2+s` (kovariat S saja, PLAN 6.7). Kolom tetap ada supaya forecast eksperimen lain bisa disimpan tanpa bercampur.
- `q50` adalah median mentah Chronos-2. **σ̂(h) = κ × q50** yang dipakai rentang harga (6.8), stop-loss (6.9), dan simulator (6.10). κ tidak disimpan di tabel ini, melainkan di `kappa_fits`, jadi forecast lama tidak perlu ditulis ulang saat κ berubah. `q10` dan `q90` menunjukkan ketidakpastian forecast-nya.

**Cara input Chronos-2 disusun dari tabel-tabel ini** (6.7): untuk setiap hari bursa t, ambil σ dari `vol_daily` hari t, lalu pasangkan dengan `s` dari `sentiment_daily` **hari bursa berikutnya** (t+1). Untuk forecast Jumat 09:00, baris terakhir input adalah:

| Baris | σ (dari `vol_daily`) | s (dari `sentiment_daily`) |
|---|---|---|
| Kamis | σ Kamis | hari sentimen **Jumat** (Kamis 09:00 → Jumat 09:00) |

`n` tidak masuk Chronos-2; hanya ditampilkan.

### 3.7b `kappa_fits`: faktor koreksi bias κ
Satu baris per minggu, ditulis job harian pada hari bursa pertama tiap minggu (dan diputar ulang saat backfill).
- `kappa` = √(rata-rata σ²_asli / q50²) dari semua forecast yang hari targetnya ada di 60 hari bursa terakhir yang sudah lewat. Kalau hari target kurang dari 20, baris tidak ditulis dan κ lama tetap berlaku.
- `valid_from` menentukan sejak kapan κ itu berlaku. Forecast hari d memakai baris terakhir dengan `valid_from ≤ d`. Ini yang membuat backtest jujur: backtest dari 1 Februari memakai κ yang memang sudah diketahui pada 1 Februari.
- Kalau tabel masih kosong, pakai κ = 1,37 (nilai dari eksperimen periode Des 2025–Jun 2026, REPORT 9).

Dengan begitu, berita sampai 09:00 Jumat ikut terbaca, sementara volatilitas terakhir yang dipakai tetap milik Kamis. Penggeseran ini hanya dilakukan saat menyusun input. Tabel tetap menyimpan hari sentimen apa adanya.

### 3.8 `sim_jobs`: permintaan simulasi dari user
Satu baris = satu kali user menekan "Simulasikan".
- `params` berisi portofolio (misalnya `$5.000 NVDA, $3.000 AAPL`), horizon, jumlah skenario, dan tanggal mulai kalau mode backtest.
- `status` bergerak `queued → running → done` (atau `failed`). `progress` dipakai untuk progress bar.
- `result` menyimpan fan chart dan metrik, supaya hasil bisa dibuka lagi tanpa menghitung ulang.
- `client_id` menandai perangkat yang meminta, karena tidak ada login.

Simulasi selalu memakai forecast terbaru (`as_of_day` = hari bursa terakhir yang sudah lewat jam 09:00) dan harga beli = close hari bursa sebelumnya. Portofolio disimpan di `params` (jsonb), bukan sebagai relasi ke `stocks`. Validasi ticker dilakukan saat job dibuat.

### 3.9 `events` dan `pipeline_runs`: catatan operasional
Keduanya sengaja tidak punya relasi.
- **`events`**: setiap kali worker selesai sesuatu, satu baris ditulis lalu diteruskan ke WebSocket. Untuk contoh kita: `news.updated` (Kamis 16:30, `tickers: ["NVDA"]`, beserta S_live terbaru), lalu `forecast.updated` (Jumat 09:00).
- **`pipeline_runs`**: catatan setiap job worker. Kolom `finished_at` dari fetch terakhir ditampilkan sebagai "Diperbarui ... lalu". Saat laptop menyala, worker melihat tabel ini untuk tahu berita sejak kapan yang terlewat dan hari bursa mana yang belum punya forecast (catch-up).

### 3.10 `label_feedback`: koreksi dari user
Kalau user menekan "label salah?" di berita kita dan memilih "neutral", tersimpan satu baris dengan `model_label = negative` dan `user_label = neutral`.

`model_label` disimpan sebagai salinan, walaupun bisa diambil dari `headline_scores`. Kalau berita itu nanti diberi skor ulang, feedback harus tetap mencatat **label yang dilihat user saat itu**. Data ini tidak dipakai untuk melatih ulang model selama proyek, supaya evaluasi tidak bocor.

---

## 4. Yang sengaja tidak disimpan
| Hasil | Kenapa dihitung saat diminta |
|---|---|
| Sentimen live 8 jam (6.4) | Berubah tiap 30 menit dan cukup murah dihitung dari `headline_scores` |
| Sentimen sektor (6.5) | Cukup dihitung dari `sentiment_daily` |
| Rentang harga (6.8) | Bergantung pada horizon dan tingkat keyakinan yang dipilih user |
| Harga stop-loss (6.9) | Bergantung pada harga beli dan profil risiko user |
| Teks di Cek Headline (6.11) | Input bebas dari user, bukan bagian dari data berita |

---

## 5. Ringkasan alur contoh

```
Kamis 16:20  berita laporan keuangan NVDA terbit
Kamis 16:30  fetch berita
  → headlines        (sentiment_day = Jumat)
  → headline_stocks  (NVDA, relevan)
  → headline_scores  (1 baris, skor DeBERTa-v3)
  → sentimen live 8 jam NVDA turun (dihitung, tidak disimpan)
  → events: news.updated → badge di layar user langsung berubah

Jumat 09:00  job harian
  → sentiment_daily  (NVDA, Jumat, s, n) — sudah memuat berita Kamis 16:20
  → prices_daily, vol_daily (harga dan σ Kamis)
  → vol_forecasts    (as_of_day = Jumat, h = 1..21, h = 1 = Jumat)
  → events: forecast.updated

Jumat 09:30  bursa buka; user membuka NVDA
  → rentang harga dihitung dari κ (kappa_fits terbaru) × q50 dan close sebelum hari forecast (di sini close Kamis); stop-loss memakai close terakhir di database
User menjalankan simulasi
  → sim_jobs → events (sim.progress, sim.done) → result

Jumat 16:00  bursa tutup; harga Jumat diambil Senin 09:00
```

---

## 6. Keputusan desain

| Hal | Keputusan |
|---|---|
| Tabel `models` | **Tidak dipakai.** Hanya ada satu model sentimen (DeBERTa-v3); versinya dicatat di `headline_scores.model_version`. |
| `sentiment_daily` mencatat model? | Tidak perlu, karena hanya satu model. Kalau model di-update, `sentiment_daily` dihitung ulang dari `headline_scores`. |
| `vol_forecasts.config` | Tetap teks. Aplikasi hanya menulis `chronos2+s`. Tabel `forecast_configs` tidak perlu. |
| κ | Tabel `kappa_fits` berisi riwayat κ (bukan satu nilai di `.env`), karena backtest butuh κ yang berlaku pada tanggal mulai. |
| `stocks.industry` | Dihapus: tidak dipakai fitur mana pun dan tidak ada di `stocks.csv`. |
| Asal berita | Kolom `headlines.provider`, unique `(provider, source_id)`. |
| Tabel `eval_sessions` / `eval_responses` | **Belum dibuat.** Halaman `/eval` dipindah ke backlog (`PLAN.md` bagian 12). |

**Masih terbuka:** `vol_daily` bisa digabung ke `prices_daily` sebagai kolom `sigma`, karena kuncinya sama dan selalu dibaca bersamaan.
