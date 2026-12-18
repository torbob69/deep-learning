# Plan Aplikasi: volty

Aplikasi pemantau berita dan risiko saham AS untuk investor ritel. Aplikasi mengambil headline berita setiap saham, memberi skor sentimen memakai **DeBERTa-v3-base hasil fine-tune tim**, lalu memakai skor itu sebagai input **Chronos-2** untuk memprediksi volatilitas. Dari forecast volatilitas, aplikasi menghitung rentang harga, smart stop-loss, dan simulasi portofolio.

> **Disclaimer (wajib tampil di app):** Semua angka adalah hasil model dan simulasi berbasis asumsi, bukan prediksi pasti dan bukan saran investasi. Aplikasi tidak mengeksekusi order.

> Dokumen ini fokus ke ide dan logika bisnis. Arsitektur dan tech stack dibahas terpisah. Semua angka di bagian "Contoh" adalah ilustrasi untuk memahami rumus, bukan hasil eksperimen.

---

## 1. Masalah dan target user

**Target user:** investor ritel Indonesia yang membeli saham AS (lewat aplikasi seperti Gotrade, Pluang, dan sejenisnya).

| Masalah | Fitur |
|---|---|
| Berita saham AS berbahasa Inggris dan jumlahnya ratusan per hari. Sulit tahu mana yang kabar baik atau buruk untuk saham yang dipegang. | **1. Cek Headline**, **2. Berita Hari Ini** |
| Bursa AS buka saat malam di Indonesia, jadi banyak berita penting terlewat. | **2. Berita Hari Ini** |
| Tidak tahu seberapa jauh harga suatu saham wajar bergerak dalam beberapa hari ke depan. | **3. Volatilitas & Rentang Harga** |
| Stop-loss dipasang asal (misalnya selalu 5%), sehingga terlalu ketat untuk saham yang bergejolak dan terlalu longgar untuk saham yang tenang. | **4. Smart Stop-Loss** |
| Ingin tahu gambaran risiko sebuah portofolio sebelum membelinya. | **5. Simulator Portofolio** |

---

## 2. Alur logika besar

```
Headline per saham (diambil tiap 30 menit)
   → hari sentimen, batas 09:00 New York (6.1)
   → pembersihan: relevansi + dedup (6.2)
   → model sentimen → skor per headline (6.3)
        ├→ sentimen live 8 jam terakhir, untuk tampilan (6.4)
        └→ rangkuman harian per saham: sentimen S + jumlah berita N (6.4)
              ├→ Berita Hari Ini, dikelompokkan per sektor (6.5)
              └→ kovariat untuk Chronos-2 (6.7)

Harga harian per saham
   → volatilitas historis (6.6)
   → Chronos-2 + kovariat S, setiap hari bursa 09:00 New York
     → forecast volatilitas hari ini dan 20 hari bursa berikutnya (6.7)
        ├→ rentang harga (6.8)
        ├→ smart stop-loss (6.9)
        └→ simulator portofolio + mode backtest (6.10)

Teks dari user → model sentimen → Cek Headline (6.11)
```

---

## 3. Model dan komponen

### Model machine learning (hanya dua)
| Model | Dilatih tim? | Input → Output | Dipakai di |
|---|---|---|---|
| **Model sentimen: DeBERTa-v3-base** (dilatih di dataset headline, `deberta-v3-base_headlines_seed45_cw_ls0.1`; lihat `experiment/REPORT.md` Bagian 12) | ✅ Fine-tune | Teks headline → probabilitas negatif / netral / positif | Fitur 1, 2, dan kovariat Chronos-2 |
| **Chronos-2** | ❌ Zero-shot | Deret volatilitas + deret sentimen harian → forecast volatilitas | Fitur 3, 4, 5 |

Chronos-2 tidak membaca teks. Ia hanya menerima deret angka: volatilitas sebagai target dan sentimen harian S (hasil model sentimen) sebagai kovariat. Jumlah berita N hanya untuk tampilan (6.7).

**Tidak ada model forecast harga terpisah.** Arah harga hampir tidak bisa diprediksi, sedangkan besarnya pergerakan (volatilitas) bisa. Karena itu aplikasi menampilkan **rentang harga yang mungkin**, dihitung dari forecast volatilitas (6.8).

### Komponen non-ML
| Komponen | Jenis | Bagian |
|---|---|---|
| Aturan hari sentimen | Aturan | 6.1 |
| Filter relevansi dan dedup | Aturan | 6.2 |
| Volatilitas historis (overnight + Garman–Klass) | Rumus | 6.6 |
| Rentang harga dan stop-loss | Rumus | 6.8, 6.9 |
| Monte Carlo dengan block bootstrap | Simulasi | 6.10 |

---

## 4. Data

| Data | Sumber | Keterangan |
|---|---|---|
| Daftar saham | Ditentukan tim | **50 saham AS populer**, 11 sektor GICS, di `backend/data/stocks.csv` (ticker, nama, sektor, alias). Disalin dari `stocks_df` di `experiment/chronos.ipynb`. Bisa diperluas ke S&P 500. |
| Headline per saham (live) | **Alpaca News API** (gratis; semua 259 artikel yang diambil 2-7 Des 2026 bersumber `fiscal.ai`, bukan Benzinga) | Diambil tiap 30 menit. Satu request bisa memuat banyak ticker. |
| Headline per saham (backfill) | **Finnhub** `/company-news`, **hanya artikel `source = Benzinga`** | Sekali saat setup, untuk 10 Des 2025 – 28 Apr 2026 (Finnhub gratis tidak memberi data lebih lama, Alpaca gratis baru ada sejak 29 Apr 2026). Hanya Benzinga, karena artikel Yahoo di Finnhub membuat N melonjak sekitar 6 kali saat sumber berganti. Juga cadangan kalau Alpaca gagal. |
| Harga harian (open, high, low, close) | yfinance (`auto_adjust=True`) | Sejak 2018: cukup untuk konteks 512 hari sebelum 10 Des 2025 dan 3 tahun sejarah simulator. Cadangan: Alpaca bars (`feed=sip`, `adjustment=all`). |
| Sektor tiap saham | Kolom `sector` di `stocks.csv` | Diisi manual sekali (11 sektor GICS), karena sumber gratis tidak memberi GICS. |
| Kalender bursa | `pandas_market_calendars` (NYSE) | Hari libur dan hari bursa. |
| Data riset volatilitas | Alpaca News API, Finnhub, FNSPID | Untuk eksperimen Pertanyaan 2. Alpaca gratis hanya sejak 29 Apr 2026 (dites: NVDA Maret 2019 dan Maret 2025 kosong). Finnhub gratis menambah sejak sekitar 10 Des 2025 (maks. 250 artikel per panggilan; hanya artikel Benzinga yang dipakai supaya jumlah berita sebanding dengan Alpaca). FNSPID (`All_external.csv`) mencakup 2009 sampai 11 Jun 2020 untuk 41 dari 50 saham, hampir semuanya hanya bertanggal tanpa jam. |

Batas gratis: Alpaca sekitar 200 request per menit, Finnhub sekitar 60 request per menit dan maksimal sekitar 250 artikel per panggilan (rentang tanggal dipecah kalau hasilnya penuh). Backfill Finnhub dibatasi ke Benzinga, sedangkan live Alpaca bersumber `fiscal.ai`; kesebandingan S dan N antar sumber belum terbukti (lihat §10).

---

## 5. Daftar fitur

| # | Fitur | Isi |
|---|---|---|
| 1 | **Cek Headline** | User menempel headline, model sentimen langsung memberi label, probabilitas, dan skor. |
| 2 | **Berita Hari Ini** | Headline terbaru semua saham (diperbarui tiap 30 menit), diberi badge sentimen, dikelompokkan per sektor. |
| 3 | **Volatilitas & Rentang Harga** | Forecast volatilitas per saham, meter volatilitas, dan rentang harga 1 hari sampai 3 bulan. |
| 4 | **Smart Stop-Loss** | Kalkulator stop-loss berbasis forecast volatilitas, plus peluang stop tersentuh. |
| 5 | **Simulator Portofolio** | User memasukkan portofolio dan horizon, aplikasi menampilkan sebaran hasil. Ada mode backtest. |

---

## 6. Logika bisnis

### 6.1 Jadwal harian dan hari sentimen

**Tujuan:** setiap berita dipasangkan dengan hari ketika harga paling cepat bisa bereaksi, forecast dibuat sebelum harga hari itu bergerak, dan tidak ada data masa depan yang terpakai.

#### Jadwal satu hari bursa
Semua waktu memakai zona `America/New_York`, supaya pergantian daylight saving time otomatis.

| Waktu New York | WIB (Nov–Mar / Mar–Nov) | Kejadian |
|---|---|---|
| Sepanjang hari | — | Worker mengambil berita tiap 30 menit. Berita baru langsung tampil dengan badge sentimen (6.4). |
| **09:00** | 21:00 / 20:00 | **Hari sentimen hari ini ditutup.** Rangkuman harian S dan N dihitung, lalu **Chronos-2 membuat forecast** untuk hari ini dan 20 hari bursa berikutnya (6.7). |
| 09:30 | 21:30 / 20:30 | Bursa buka. Forecast hari ini sudah tersedia. |
| 16:00 | 04:00 / 03:00 (besok) | Bursa tutup. Harga harian hari ini final dan dipakai di forecast besok pagi. |

#### Aturan hari sentimen
- Waktu terbit dari Alpaca atau Finnhub (UTC) dikonversi ke waktu New York.
- **Hari sentimen d = semua berita yang terbit dari 09:00 hari bursa sebelumnya sampai sebelum 09:00 hari d.**
- Akhir pekan dan hari libur bursa tidak punya hari sentimen sendiri. Beritanya masuk ke hari bursa berikutnya.

| Waktu terbit (New York) | Hari sentimen |
|---|---|
| Rabu 08:59 | Rabu |
| Rabu 09:00 | Kamis |
| Rabu 14:00 (jam bursa) | Kamis |
| Rabu 16:20 (setelah tutup, misalnya laporan keuangan) | Kamis |
| Kamis 07:00 (sebelum buka) | Kamis |
| Kamis 09:15 | Jumat |
| Jumat 18:00, Sabtu, Minggu, atau Senin 08:00 | Senin |
| Hari libur bursa | Hari bursa berikutnya |

**Contoh:** NVDA merilis laporan keuangan Kamis 16:20. Berita itu masuk hari sentimen **Jumat**, dan langsung dipakai forecast **Jumat 09:00**, sebelum harga bereaksi saat bursa buka 09:30.

**Kenapa begini:**
- **Mengikuti praktik industri.** Skor sentimen harian per perusahaan di Bloomberg adalah rata-rata berbobot confidence dari berita 24 jam terakhir, dan diterbitkan sekitar 10 menit sebelum bursa buka. V-Lab NYU Stern juga menerbitkan forecast volatilitas harian sebelum bursa buka untuk hari itu.
- **Menangkap berita paling berpengaruh.** Laporan keuangan dan pengumuman besar biasanya keluar setelah bursa tutup atau sebelum bursa buka. Dengan batas 09:00, berita itu sudah ikut forecast sebelum harga sempat bereaksi.
- **Hari yang diprediksi belum dimulai.** Semua forecast benar-benar tentang masa depan, dan forecast yang dievaluasi di eksperimen sama dengan yang dilihat user.
- **Jeda 30 menit** antara 09:00 dan bursa buka memberi waktu untuk menghitung rangkuman harian dan menjalankan Chronos-2.
- **Satu titik waktu yang jelas** menghindari kekacauan zona waktu. Tengah malam WIB sama dengan siang hari di New York, jadi "hari ini" versi WIB tidak bisa dipakai.

Di aplikasi, label yang dipakai adalah **"Sentimen harian per 09:00 New York"** untuk rangkuman harian, dan **"Sentimen 8 jam terakhir"** untuk badge live (6.4).

---

### 6.2 Pembersihan headline

**Tujuan:** hanya berita yang benar-benar membahas saham itu yang dihitung, dan setiap berita hanya dihitung sekali.

**Aturan:**
1. **Relevansi:** headline dihitung untuk saham i kalau judul atau ringkasannya menyebut ticker atau nama perusahaan i (daftar alias disiapkan per saham, misalnya AAPL → "Apple"; GOOGL → "Alphabet", "Google").
   - Headline yang tidak menyebut sama sekali tetap disimpan, tapi tidak masuk ke skor.
   - Satu headline boleh dihitung untuk lebih dari satu saham, misalnya "Apple and Microsoft beat earnings".
2. **Dedup:**
   - Artikel yang sama dari provider yang sama (ID sama) → tidak disimpan lagi. URL yang sama saja bukan duplikat.
   - Judul yang sama persis setelah dinormalisasi (huruf kecil, tanpa tanda baca, tanpa nama media di akhir seperti " - Reuters") dalam 48 jam → buang, simpan yang terbit paling awal.

**Contoh relevansi untuk NVDA:**
| Headline | Dihitung? |
|---|---|
| "Nvidia unveils new AI chip at GTC" | ✅ menyebut "Nvidia" |
| "5 stocks to watch this week" | ❌ tidak menyebut Nvidia |

**Kenapa begini:**
- Endpoint berita per perusahaan sering menyertakan artikel umum yang hanya menyinggung perusahaan itu. Tanpa filter, skor saham tercampur berita yang tidak relevan.
- Tanpa dedup, berita yang dimuat ulang banyak media akan mendominasi rata-rata, padahal informasinya satu.

---

### 6.3 Skor sentimen headline

**Rumus:**
```
skor s       = p_pos − p_neg           (rentang −1 sampai +1)
label        = kelas dengan probabilitas terbesar
confidence c = probabilitas terbesar
```

**Contoh:** p_neg = 0,10, p_neu = 0,20, p_pos = 0,70 → s = **+0,60**, label Positif, c = **0,70**.

**Kenapa begini:** label saja membuang informasi. Headline dengan p_pos 0,51 dan 0,95 akan sama-sama "positif". Skor kontinu mempertahankan seberapa yakin modelnya, dan bisa dirata-rata.

---

### 6.4 Rangkuman harian per saham

**Tujuan:** mengubah banyak headline jadi dua angka per saham per hari, untuk ditampilkan dan untuk Chronos-2.

**Rumus:**
```
S(i,d) = Σ c_j · s_j / Σ c_j        sentimen harian, rata-rata berbobot confidence
N(i,d) = jumlah headline relevan     jumlah berita harian
```
- Hari tanpa berita: S = 0 (netral), N = 0.

**Badge sentimen harian** (dari S hari sentimen terakhir yang sudah ditutup jam 09:00):
| Kondisi | Badge |
|---|---|
| S ≥ 0,15 | 🟢 Positif |
| −0,15 < S < 0,15 | 🟡 Netral |
| S ≤ −0,15 | 🔴 Negatif |
| N < 2 | tambahkan label "berita sedikit" |

**Contoh:** NVDA, hari sentimen Kamis, 3 headline relevan.
| Headline | s | c | c · s |
|---|---|---|---|
| A | +0,80 | 0,90 | +0,72 |
| B | +0,40 | 0,60 | +0,24 |
| C | −0,50 | 0,70 | −0,35 |
| **Jumlah** | | **2,20** | **+0,61** |

S = 0,61 / 2,20 = **+0,28 → 🟢 Positif**, N = 3.

**Kenapa ada N:** lonjakan jumlah berita (laporan keuangan, skandal, akuisisi) menunjukkan saham sedang ramai dibahas, jadi N ditampilkan di layar (badge "berita sedikit", "paling banyak diberitakan"). Di eksperimen, ln(1 + N) sebagai kovariat tambahan **tidak** memperbaiki forecast di atas S, jadi N tidak masuk Chronos-2 (6.7, bagian 8).

**Ambang ±0,15** adalah nilai awal. Setel ulang setelah melihat sebaran S yang asli.

#### Sentimen live 8 jam terakhir
Rangkuman harian hanya berubah sekali sehari (jam 09:00). Supaya tampilan tetap bergerak saat berita baru masuk, ada satu angka tambahan:
```
S_live(i) = Σ c_j · s_j / Σ c_j     untuk headline relevan saham i yang terbit dalam 8 jam terakhir
N_live(i) = jumlah headline tersebut
```
- Dihitung ulang setiap kali worker selesai mengambil berita (tiap 30 menit), lalu dikirim ke layar lewat WebSocket.
- Badge dan ambangnya sama dengan badge harian. Kalau N_live = 0, tampilkan "Tidak ada berita dalam 8 jam terakhir".
- **Hanya untuk tampilan.** S_live tidak dipakai Chronos-2, karena model hanya diuji dengan rangkuman harian yang ditutup jam 09:00.

Konsep ini mengikuti Bloomberg, yang menyediakan dua versi: skor intraday yang dihitung ulang dengan jendela bergulir, dan skor harian yang terbit sebelum bursa buka.

---

### 6.5 Berita Hari Ini dan pengelompokan sektor

**Sentimen sektor:**
```
S_sektor(g,d) = Σ N(i,d) · S(i,d) / Σ N(i,d)      untuk semua saham i di sektor g
```
Saham dengan lebih banyak berita lebih memengaruhi sentimen sektornya. Kalau tidak ada berita sama sekali di sektor itu, tampilkan "tidak ada berita".

**Contoh:** sektor Technology.
| Saham | S | N | N · S |
|---|---|---|---|
| NVDA | +0,28 | 3 | +0,84 |
| AAPL | −0,20 | 5 | −1,00 |
| MSFT | +0,10 | 2 | +0,20 |
| **Jumlah** | | **10** | **+0,04** |

S_sektor = 0,04 / 10 = **+0,004 → 🟡 Netral**. Kabar baik NVDA dan MSFT tertutup oleh kabar buruk AAPL.

**Yang ditampilkan:**
- Kartu per sektor: badge sentimen, jumlah berita, dan saham paling positif serta paling negatif.
- **Paling banyak diberitakan:** 5 saham dengan N tertinggi hari ini.
- Daftar headline per saham, dengan badge sentimen dan tombol **"label salah?"**.

**Tombol "label salah?":** user memilih label yang menurutnya benar. Data ini dipakai untuk mengukur kesepakatan user dengan model, tetapi tidak dipakai untuk melatih ulang model selama proyek, supaya evaluasi tidak bocor.

---

### 6.6 Volatilitas historis

**Tujuan:** mengukur seberapa besar harga bergerak setiap hari, sebagai target yang diprediksi Chronos-2.

**Rumus:**
```
σ²(d) = [ln(O_d / C_{d−1})]²                                   bagian overnight
      + 0,5 · [ln(H_d / L_d)]²  −  (2·ln2 − 1) · [ln(C_d / O_d)]²   bagian Garman–Klass (jam bursa)
σ(d)  = √σ²(d)
```
O = open, H = high, L = low, C = close.

**Contoh:** close kemarin = 180, hari ini O = 184, H = 188, L = 182, C = 186.
- Overnight: ln(184/180) = 0,0220 → kuadrat 0,000484
- ln(H/L) = ln(1,0330) = 0,0324 → kuadrat 0,001051 → × 0,5 = 0,000525
- ln(C/O) = ln(1,0109) = 0,0108 → kuadrat 0,000117 → × 0,386 = 0,000045
- σ² = 0,000484 + 0,000525 − 0,000045 = 0,000964 → σ ≈ **3,1%**

**Kenapa begini:**
- **Garman–Klass** memakai rentang high–low, jadi lebih informatif daripada perubahan close ke close saja, tanpa butuh data intraday.
- **Bagian overnight wajib ada untuk saham AS.** Banyak berita besar (laporan keuangan, pengumuman) keluar di luar jam bursa, dan efeknya muncul sebagai lompatan harga saat bursa buka. Garman–Klass saja hanya mengukur pergerakan selama jam bursa, sehingga lompatan itu tidak terhitung. Padahal justru di situlah efek berita paling terlihat.

---

### 6.7 Forecast volatilitas (Chronos-2)

**Kapan:** setiap hari bursa jam **09:00 New York**, tepat setelah hari sentimen ditutup (6.1).

**Input untuk tiap saham:**
- **Target:** deret ln σ(t), 512 hari bursa terakhir **sampai kemarin**. Volatilitas hari ini belum ada karena bursa belum buka. Bentuk log dipakai supaya lonjakan ekstrem tidak mendominasi.
- **Kovariat:** sentimen harian S, **digeser satu hari**: baris hari t berisi S dari **hari sentimen t+1** (berita 09:00 hari t sampai 09:00 hari t+1). Hari tanpa berita dan hari sebelum riwayat berita tersedia (sebelum 10 Des 2025) diisi 0.

**Contoh: forecast Jumat 09:00**
| Baris (hari t) | ln σ (target) | Kovariat S | Jendela berita kovariat |
|---|---|---|---|
| … | … | … | … |
| Rabu | ln(2,3%) | −0,10 | Rabu 09:00 → Kamis 09:00 |
| Kamis | ln(3,1%) | +0,62 | Kamis 09:00 → **Jumat 09:00** (termasuk laporan keuangan Kamis 16:20) |
| Jumat … | ? (diprediksi) | — | — |

**Kenapa kovariat digeser:** pada jam 09:00 Jumat, volatilitas terakhir yang diketahui adalah milik Kamis, tetapi berita sampai Jumat 09:00 sudah ada. Dengan menaruh sentimen Jumat di baris Kamis, semua informasi yang tersedia saat forecast dibuat ada di baris terakhir input, sehingga sentimen tetap bisa dimasukkan sebagai *past covariate* biasa. Tidak ada kebocoran, karena berita itu memang sudah terbit sebelum forecast dibuat. Penggeseran ini dilakukan saat menyusun input. Tabel `sentiment_daily` tetap menyimpan hari sentimen apa adanya.

**Output:** forecast kuantil untuk h = 1 sampai 21, dikembalikan dari log ke persen. **σ̂(h) = κ × q50(h)**, dengan κ faktor koreksi bias yang dihitung ulang tiap minggu (lihat di bawah; contoh di dokumen ini memakai κ = 1,22). q50 saja tidak boleh dipakai langsung sebagai σ̂.
- **h = 1 adalah hari ini** (Jumat dalam contoh), h = 2 hari bursa berikutnya (Senin), dan seterusnya.
- Forecast dibuat ulang setiap hari. Prediksi "Senin" yang dibuat Jumat digantikan oleh forecast Senin 09:00, yang sudah memakai volatilitas Jumat yang final dan berita akhir pekan.

**Untuk h di atas 21 hari** (dipakai simulator sampai 3 bulan): σ̂(h) = rata-rata volatilitas harian saham itu selama 1 tahun terakhir. Alasannya, forecast volatilitas jangka panjang memang cenderung kembali ke rata-ratanya, dan akurasi Chronos-2 menurun di horizon jauh.

**Meter volatilitas:** σ̂(1) dibandingkan dengan sejarah saham itu sendiri selama 1 tahun.
| σ̂(1) dibanding persentil 1 tahun | Label |
|---|---|
| di bawah P33 | Rendah |
| P33 – P67 | Sedang |
| di atas P67 | Tinggi |

Volatilitas 2% bisa tinggi untuk saham utilitas tetapi rendah untuk saham teknologi kecil, jadi pembandingnya harus sejarah saham itu sendiri.

**Konfigurasi yang dipakai di aplikasi** dipilih dari eksperimen (bagian 8), memakai **QLIKE** sebagai ukuran akurasi:
```
QLIKE = σ²_asli / σ̂² − ln(σ²_asli / σ̂²) − 1        (semakin kecil semakin baik)
```
QLIKE lebih menghukum forecast yang terlalu rendah. Untuk manajemen risiko, meremehkan volatilitas lebih berbahaya daripada melebih-lebihkannya.

**Faktor koreksi bias κ (wajib).** Chronos-2 meramal ln σ, jadi `exp(q50)` adalah **median** σ, dan median selalu lebih rendah dari rata-rata. Tanpa koreksi, forecast meremehkan volatilitas sekitar 9–24% dan kalah dari EWMA (QLIKE test 0,78 vs 0,56). Dengan κ, hasilnya menang dari EWMA dan HAR (0,52 vs 0,56 dan 0,55; hasil lengkap di `experiment/REPORT.md` bagian 9). κ bukan hasil melatih model, hanya satu angka pengali.

κ tidak konstan: 1,21 sampai 1,22 (Alpaca, Apr–Agu 2026), 1,37 (Finnhub + Alpaca, Jan–Jun 2026), 1,39–1,41 (FNSPID 2018–2019). Karena itu aplikasi **menghitung ulang κ setiap minggu**:
```
Kapan   : job harian pada hari bursa pertama tiap minggu, sebelum forecast hari itu dibuat
Data    : semua pasangan (forecast, nilai aktual) dengan hari target di 60 hari bursa terakhir
          yang sudah lewat (semua saham, semua h = 1..21, forecast mentah q50)
Rumus   : κ = √( rata-rata( σ²_asli / q50² ) )      ← nilai yang meminimalkan QLIKE, tanpa iterasi
Minimal : 20 hari target; kalau kurang, pakai κ terakhir (awal: 1,37)
Simpan  : satu baris baru di tabel kappa_fits (berlaku mulai hari itu)
```
- Satu κ untuk semua saham dan semua h.
- Forecast yang sudah tersimpan tetap mentah (q50); κ dikalikan saat dibaca. **κ yang dipakai untuk forecast hari d adalah κ terakhir yang berlaku pada hari d**, supaya mode backtest tidak memakai κ dari masa depan.
- Kuantil lain (q10, q90) dikalikan κ juga bila ditampilkan sebagai σ.
- Nama κ dipakai supaya tidak tertukar dengan pengali profil risiko k di 6.9.

**Konfigurasi aplikasi (final):** `amazon/chronos-2` tanpa training (zero-shot, revisi bobot dikunci), target ln σ, **kovariat S saja**, konteks 512 hari, h = 1..21, σ̂ = κ × q50. Nama konfigurasi `chronos2+s`.
- **Kenapa S saja:** di tiga evaluasi (Alpaca 2026, FNSPID 2018–2020, Finnhub + Alpaca 2026), S menurunkan QLIKE di 5 dari 6 periode (4 signifikan), sekitar 1–2%. Menambah ln(1 + N) di atas S lebih buruk di 5 dari 6 periode (`experiment/REPORT.md` 9.13).
- Efeknya **kecil**. Laporan boleh menyebut "S memberi perbaikan QLIKE kecil tapi cukup konsisten", bukan "berita memperbaiki forecast secara besar".

---

### 6.8 Rentang harga

**Tujuan:** menggantikan "tebak harga" dengan jawaban yang lebih jujur: "harga kemungkinan besar ada di antara X dan Y".

**Rumus untuk horizon H hari bursa:**
```
σ̂_H   = √( σ̂(1)² + σ̂(2)² + … + σ̂(H)² )      volatilitas kumulatif sampai hari H
batas  = P0 × exp( ± z × σ̂_H )
```
- P0 = harga penutupan terakhir (close hari bursa sebelumnya, karena forecast dibuat sebelum bursa buka). Rentang memakai P0 ini sepanjang hari, supaya selalu konsisten dengan forecast yang dipakai. Tanggalnya dikirim sebagai `p0_day`; kalau database sudah punya harga yang lebih baru, layar mengatakannya.
- H dihitung mulai hari ini: H = 1 berarti sampai bursa tutup hari ini.
- z = 1,28 untuk rentang 80%, z = 1,96 untuk rentang 95%.
- Diasumsikan tidak ada arah (drift = 0), karena arah harga tidak diprediksi.

**Pilihan horizon untuk user:** 1 hari, 1 minggu (5 hari bursa), 2 minggu (10), 1 bulan (21), 3 bulan (63).

**Contoh:** NVDA, P0 = $185. Median Chronos-2 q50(h) = 2,07%, sehingga σ̂(h) = 1,22 × 2,07% = 2,5% untuk 5 hari ke depan.
- σ̂_5 = √(5 × 2,5²) % = 2,5 × √5 % = **5,59%**
- Rentang 80%: z × σ̂_5 = 1,28 × 5,59% = 7,16%
- Batas bawah = 185 × e^−0,0716 = **$172,2**, batas atas = 185 × e^0,0716 = **$198,7**

Tampilan: *"Dalam 1 minggu, NVDA kemungkinan besar (80%) berada di antara $172 dan $199."*

**Kenapa begini:**
- **Akar jumlah kuadrat:** yang bertambah dari hari ke hari adalah varians, bukan simpangan baku. Volatilitas 5 hari ≈ √5 × volatilitas harian, bukan 5 ×.
- **exp( )**: harga tidak bisa negatif, dan kenaikan serta penurunan dihitung dalam persen.
- **Bisa diuji:** di mode backtest (6.10), harga sungguhan seharusnya jatuh di dalam rentang 80% sekitar 80% dari waktu. Kalau jauh lebih jarang, berarti rentangnya terlalu sempit. Ini menjadi salah satu evaluasi dunia nyata di laporan.
- **Hasil uji awal** (50 saham, konfigurasi `chronos2+s`, σ̂ = κ × q50 dengan κ = 1,22, periode test 1 Sep – 4 Des 2026; detail di `experiment/REPORT.md` 9.10, yang melaporkan `+s+n` dengan hasil hampir sama). Rentang 80% mencakup **83% (1 hari), 82% (1 minggu), 79% (2 minggu), 72% (1 bulan)**; rentang 95% mencakup **95%, 94%, 94%, 89%**. Tanpa κ, rentang 80% hanya mencakup 73% sampai 75% untuk 1 hari dan 1 minggu. Untuk 1 bulan rentang cenderung **terlalu sempit** di periode test (di periode tuning justru terlalu lebar, 86%), jadi di tampilan, rentang 1 bulan perlu diberi catatan bahwa kurang akurat. Rentang 3 bulan belum diuji.

**Keterbatasan:** rumus ini memakai asumsi distribusi normal, sehingga kejadian ekstrem bisa terlihat lebih jarang dari kenyataan. Simulator (6.10) memakai return historis sungguhan, jadi hasilnya bisa dibandingkan.

---

### 6.9 Smart Stop-Loss

**Apa itu stop-loss:** batas harga di mana investor akan menjual untuk membatasi rugi. Contoh: beli di $100, stop-loss di $92 → kalau harga turun ke $92, jual, sehingga rugi maksimal sekitar 8%.

**Masalahnya:** stop-loss dengan persentase tetap tidak adil antar saham. 5% terlalu ketat untuk saham yang bergejolak, karena bisa tersentuh oleh goyangan harga biasa, dan terlalu longgar untuk saham yang tenang.

**Input user:** saham, harga beli P0 (default harga penutupan terakhir), profil risiko.

**Rumus:**
```
σ̂_5 = √( σ̂(1)² + … + σ̂(5)² )
D%  = k × σ̂_5 , dibatasi minimal 3% dan maksimal 25%
S   = P0 × (1 − D%) , dibulatkan ke bawah ke $0,01
```
| Profil | k |
|---|---|
| Konservatif | 1,5 |
| Moderat | 2,0 |
| Agresif | 2,5 |

**Contoh:** NVDA, P0 = $185, σ̂_5 = 5,59% (dari 6.8).
| Profil | D% | Harga stop |
|---|---|---|
| Konservatif | 8,39% | **$169,47** |
| Moderat | 11,18% | **$164,31** |
| Agresif | 13,98% | **$159,13** |

**Peluang stop tersentuh:** aplikasi menjalankan mesin simulator (6.10) untuk satu saham itu dengan horizon 1 bulan, lalu menampilkan berapa persen skenario yang menyentuh harga stop. Jalur harga dimulai dari close terakhir di database, bukan dari harga beli user; close itu juga menjadi harga beli default (bisa lebih baru daripada P0 rentang di 6.8).

Contoh tampilan (angka ilustratif): *"Moderat: stop di $164,31 (−11,2%). Peluang tersentuh dalam 1 bulan: 24%."*

Sentimen saham ditampilkan di sampingnya, misalnya *"Sentimen NVDA hari ini 🔴 negatif dengan 12 berita."* Keputusan tetap di tangan user.

**Kenapa begini:**
- **Pengali k:** pergerakan dalam sekitar ±2 simpangan baku itu normal. Stop di dalam rentang itu hampir pasti kena noise.
- **Batas 3–25%:** di bawah 3% stop hampir pasti kena fluktuasi biasa. Di atas 25% stop sudah tidak berfungsi sebagai perlindungan.

---

### 6.10 Simulator Portofolio

**Tujuan:** memberi gambaran sebaran hasil sebuah portofolio, bukan satu angka ramalan.

**Input user:**
- Daftar saham dan nominalnya dalam USD (misalnya $5.000 NVDA, $3.000 AAPL, $2.000 XOM).
- Horizon: 1 hari, 1 minggu, 2 minggu, 1 bulan, atau 3 bulan. Tidak ada opsi per jam, karena semua data dan forecast harian.
- Harga beli = harga penutupan terakhir.
- Jumlah skenario: default 5.000.

#### Langkah 1: return terstandar historis
Untuk setiap saham dan setiap hari t di masa lalu:
```
z(i,t) = r(i,t) / σ_ref(i,t)
r(i,t) = ln(C_t / C_{t−1})
σ_ref(i,t) = rata-rata σ(i) dari 20 hari sebelum t (tidak termasuk hari t)
```
Contoh: return −3% di hari ketika σ_ref = 1,5% → z = −2.

σ_ref memakai data sebelum hari t supaya tidak ada informasi hari itu yang bocor ke pembaginya.

Setelah itu **rata-rata z tiap saham dikurangkan** (dihitung dari kumpulan z yang dipakai, maksimal 3 tahun), supaya tren harga historis tidak terbawa ke simulasi. Arah harga tidak diprediksi, jadi drift dibuat sekitar nol, sama seperti rentang harga (6.8).

#### Langkah 2: membuat jalur masa depan (block bootstrap)
1. Ambil acak satu blok 5 hari bursa berturut-turut dari sejarah (maksimal 3 tahun terakhir).
2. Untuk setiap hari di blok itu, ambil **bersamaan** z semua saham di portofolio dari tanggal yang sama.
3. Return simulasi hari ke-h: `r̃(i,h) = z(i, tanggal_terambil) × σ̂(i,h)`.
4. Ulangi sampai sepanjang horizon.

Contoh: z = −2 dan σ̂ = 2,5% → return simulasi = **−5,0%**.

#### Langkah 3: nilai portofolio
```
nilai saham i di hari h = nominal awal i × exp( Σ r̃(i,1..h) )
nilai portofolio di hari h = jumlah nilai semua saham
```

#### Output
| Metrik | Arti |
|---|---|
| Fan chart | Sebaran nilai portofolio dari hari ke hari (median, rentang 50% dan 90%) |
| Median nilai akhir | Hasil di tengah-tengah semua skenario |
| Peluang rugi | Persentase skenario yang berakhir di bawah modal awal |
| VaR 95% | Rugi di batas 5% skenario terburuk |
| CVaR 95% | Rata-rata rugi di 5% skenario terburuk |
| Max drawdown (median) | Untuk setiap skenario dihitung penurunan terbesar dari puncak ke lembah sepanjang horizon, lalu diambil mediannya |
| Kontribusi risiko | Porsi tiap saham dari rata-rata kerugian di 5% skenario terburuk (skenario yang sama dengan CVaR 95%, diurutkan menurut nilai akhir portofolio). Jumlah semua porsi = 100%. Porsi bisa negatif kalau saham itu justru naik di skenario buruk (berfungsi sebagai lindung nilai). Kalau rata-rata kerugian di 5% skenario terburuk nol atau negatif (portofolio tidak rugi bahkan di skenario terburuk), semua porsi = 0 dan layar menampilkan "Tidak ada kontribusi risiko". |

Contoh kalimat hasil (angka ilustratif): *"Dari 5.000 skenario untuk 1 bulan, median portofolio $10.120, peluang rugi 41%, dan rugi terburuk di 5% skenario −11%."*

**Kenapa begini:**
- **Tanggal yang sama untuk semua saham:** menjaga korelasi. Kalau NVDA dan AMD biasanya jatuh bersamaan, di simulasi juga begitu. Tanpa ini, risiko portofolio terlihat lebih kecil dari kenyataan.
- **Blok 5 hari:** hari yang bergejolak cenderung diikuti hari bergejolak. Mengambil per blok mempertahankan pola itu.
- **Diskalakan dengan σ̂:** bentuk pergerakan historis (termasuk hari-hari ekstrem) tetap dipakai, tetapi besarnya mengikuti forecast volatilitas sekarang, yang sudah memperhitungkan sentimen S. Inilah jalur sentimen masuk ke simulator (efeknya kecil, lihat 6.7).
- **Hasil berupa sebaran:** jawaban yang jujur bukan "kamu akan untung", tapi "seberapa besar peluang untung atau rugi".

#### Mode backtest
User memilih **tanggal mulai di masa lalu**, misalnya "kalau aku beli portofolio ini tanggal 1 Agustus".
- Semua perhitungan memakai kondisi seperti pada **jam 09:00 tanggal itu**: forecast Chronos-2 yang dibuat jam 09:00 tanggal itu, κ yang berlaku pada tanggal itu, sentimen sampai hari sentimen tanggal itu, harga sampai close hari bursa sebelumnya, dan kumpulan z dari hari-hari sebelum tanggal itu. Harga beli = close hari bursa sebelum tanggal mulai, sama seperti mode biasa.
- Aplikasi menampilkan fan chart simulasi **ditambah garis nilai portofolio yang sebenarnya terjadi**, serta posisi hasil sebenarnya di dalam sebaran (misalnya "hasil asli ada di persentil ke-35").
- Forecast masa lalu dibuat sekali saat setup (**backfill walk-forward**): untuk setiap hari bursa sejak **10 Des 2025** (awal riwayat berita), Chronos-2 dijalankan seolah-olah jam 09:00 hari itu, lalu κ dihitung ulang tiap minggu dengan aturan 6.7. Sekitar 1 detik per hari bursa.
- **Tanggal mulai paling awal = hari pertama yang sudah punya forecast dan κ hasil hitungan** (minimal 20 hari target, sekitar pertengahan Jan 2026). Tanggal akhir dibatasi supaya horizon yang dipilih sudah punya harga asli.

**Kenapa mode ini penting:**
- User bisa melihat sendiri apakah simulasinya masuk akal.
- Kalau dijalankan dari banyak tanggal mulai, tim bisa mengukur kalibrasi: harga asli seharusnya jatuh di rentang 80% sekitar 80% dari waktu. Ini menjadi bukti evaluasi dunia nyata di laporan.

---

### 6.11 Cek Headline

**Input:** user mengetik atau menempel satu headline berbahasa Inggris, dan opsional memilih saham terkait.

**Output:**
1. Label, probabilitas ketiga kelas, skor s, dan confidence c dari DeBERTa-v3.
2. Waktu inference, sebagai bahan analisis biaya komputasi.
3. Kalau saham dipilih: sentimen saham itu hari ini, dan bagaimana sentimennya kira-kira berubah kalau headline ini ikut dihitung.

**Contoh (angka ilustratif):** "Nvidia shares slump after export restrictions widen"
| Label | p_neg | p_neu | p_pos | s | c |
|---|---|---|---|---|---|
| Negatif | 0,88 | 0,08 | 0,04 | −0,84 | 0,88 |

**Kenapa fitur ini penting:** memenuhi syarat aplikasi di rubrik secara langsung (input → model yang dilatih → output), dan paling mudah didemokan.

---

## 7. Layar aplikasi

| Halaman | Isi |
|---|---|
| **Berita Hari Ini** (home) | Kartu 11 sektor, 5 saham paling banyak diberitakan, daftar headline dengan badge sentimen |
| **Detail Saham** | Grafik harga dengan rentang harga ke depan, badge sentimen harian dan live 8 jam, headline terbaru, grafik sentimen 30 hari, meter volatilitas, Smart Stop-Loss, keterangan waktu forecast dibuat (misalnya "Forecast dibuat Jumat 09:00 New York / 21:00 WIB") |
| **Simulator** | Input portofolio dan horizon, fan chart dan metrik, toggle mode backtest |
| **Cek Headline** | Kotak input dan hasil model |

Banner disclaimer tampil di semua halaman.

---

## 8. Kaitan dengan riset dan rubrik

### Eksperimen
| Bagian | Baseline | Skenario | Metrik |
|---|---|---|---|
| Model sentimen ✅ selesai | BERT-base, FinBERT | 5 model, class-weighted CE, label smoothing, in-domain vs out-of-domain (FiQA), gabungan PhraseBank + Twitter. Hasil: DeBERTa-v3-base dilatih di dataset headline (`experiment/REPORT.md` Bagian 12) | Macro-F1, per-class F1, confusion matrix |
| Volatilitas ✅ selesai (Eksperimen 1: FNSPID 2018 – Jun 2020; Eksperimen 2: Finnhub + Alpaca, Des 2025 – Des 2026) | Naive, EWMA, HAR | Chronos-2 tanpa kovariat → + S → + S dan N (zero-shot, dengan κ). Hasil: `chronos2+s` dengan κ (6.7) | QLIKE, MSE pada log volatilitas |
| Rentang harga | — | Mode backtest dari banyak tanggal mulai | Coverage rentang 80% dan 95% |

Dataset eksperimen volatilitas dibangun dengan **aturan yang sama dengan aplikasi**: batas hari sentimen 09:00 New York, kovariat digeser satu hari, dan forecast dievaluasi sebagai forecast jam 09:00 untuk h = 1 (hari itu) sampai h = 21. Ada dua eksperimen terpisah, karena berita ada di periode yang terpisah: **Eksperimen 1** memakai FNSPID (2018 – Jun 2020, 41 saham; artikel tanpa jam dianggap terbit tengah hari New York, jadi paling lambat terhitung sehari kemudian, tidak pernah lebih awal; tuning 2018 – Jun 2019, test Jul 2019 – Jun 2020 termasuk krisis COVID), dan **Eksperimen 2** memakai Finnhub + Alpaca (Des 2025 – Des 2026, 50 saham; tuning Jan – Jun 2026, test Jul – Des 2026). Eksperimen awal hanya dengan Alpaca (aplikasi "lahir" 29 Apr 2026, S = N = 0 sebelumnya) tetap dilaporkan di `chronos.ipynb`. Hasil lengkap di `experiment/REPORT.md` 9.1–9.13.

### Hal wajib dari rubrik yang perlu disiapkan
- Kurva training loss, validation loss, dan metrik per epoch untuk model sentimen.
- Error analysis: tabel contoh salah prediksi dan pola penyebabnya.
- Biaya komputasi: waktu training, waktu inference, memori, ukuran model.
- Penjelasan arsitektur, tujuan pretraining, dan keterbatasan Chronos-2 (tidak boleh diperlakukan sebagai black box).
- AI Usage Log.

**Urutan prioritas pengerjaan:** eksperimen model sentimen → eksperimen volatilitas → Cek Headline → Berita Hari Ini → Detail Saham (rentang harga + stop-loss) → Simulator → mode backtest. Kalau waktu mepet, mode backtest dan peluang stop tersentuh yang pertama disederhanakan.

---

## 9. Ringkasan parameter awal

| Parameter | Nilai awal | Bagian |
|---|---|---|
| Jumlah saham | 50 | 4 |
| Batas hari sentimen dan jam forecast | 09:00 waktu New York | 6.1 |
| Frekuensi fetch berita | 30 menit | 6.1 |
| Jendela sentimen live | 8 jam | 6.4 |
| Jendela dedup | 48 jam | 6.2 |
| Ambang badge sentimen | ±0,15 | 6.4 |
| Minimal berita (label "berita sedikit") | 2 | 6.4 |
| Konteks Chronos-2 | 512 hari bursa | 6.7 |
| Horizon forecast Chronos-2 | 21 hari bursa | 6.7 |
| Kovariat Chronos-2 | S saja (`chronos2+s`) | 6.7 |
| Faktor koreksi bias κ | dihitung ulang tiap minggu dari 60 hari bursa terakhir (minimal 20), awal 1,37 | 6.7 |
| Awal riwayat berita dan backfill forecast | 10 Des 2025 | 4, 6.10 |
| Rentang harga | 80% (z = 1,28) | 6.8 |
| Pengali stop k | 1,5 / 2,0 / 2,5 | 6.9 |
| Batas D% | 3% – 25% | 6.9 |
| Jendela σ_ref | 20 hari | 6.10 |
| Panjang blok bootstrap | 5 hari | 6.10 |
| Jumlah skenario | 5.000 | 6.10 |
| Horizon maksimal simulator | 3 bulan (63 hari bursa) | 6.10 |

---

## 10. Limitasi (tulis di laporan)

- **Forecast hanya sekali sehari.** Berita yang terbit setelah 09:00 (termasuk selama jam bursa) baru masuk forecast keesokan harinya. Di layar, berita itu tetap langsung muncul lewat sentimen live 8 jam.
- **Riwayat berita di aplikasi pendek:** Alpaca gratis hanya sejak 29 Apr 2026 dan Finnhub gratis sejak sekitar 10 Des 2025, sedangkan konteks Chronos-2 512 hari. Kovariat sebelum tanggal itu bernilai 0, dan Eksperimen 2 memakai kondisi yang sama. Sambungan Finnhub → Alpaca pada 29 Apr 2026 berganti sumber artikel (Benzinga di backfill, `fiscal.ai` di Alpaca), jadi isinya tidak dijamin sebanding.
- **Sumber berita backfill dan live berbeda:** backfill (Finnhub, hanya Benzinga, 10 Des 2025 - 28 Apr 2026) dan live (Alpaca, `fiscal.ai`) bisa punya distribusi S dan jumlah N yang berbeda, sehingga κ dan efek S yang dilatih dari data backfill belum tentu berlaku untuk periode live. Tulis di laporan.
- **κ bergeser antar periode** (1,21 sampai 1,41). Hitung ulang mingguan mengikuti perubahan ini dengan jeda; saat pasar tiba-tiba bergejolak, forecast bisa terlalu rendah beberapa minggu. Eksperimen 1 (FNSPID) memberi riwayat lebih panjang tapi hanya sampai Jun 2020, untuk 41 saham, dan sumber beritanya berbeda dari aplikasi, jadi nilai κ dan besar efek sentimen dari sana tidak boleh disalin ke aplikasi.
- **Filter relevansi berbasis nama:** bisa melewatkan berita yang memakai nama produk saja (misalnya "iPhone" tanpa "Apple"), kecuali dimasukkan ke daftar alias.
- **Dedup sederhana:** berita yang ditulis ulang dengan kata berbeda bisa terhitung dua kali.
- **Model sentimen dilatih di PhraseBank dan Twitter,** bukan khusus headline per perusahaan. Di FiQA (data di luar domain latih) macro-F1-nya hanya 0,563, jadi akurasinya di headline aplikasi bisa lebih rendah daripada di test set. Ini perlu diukur, misalnya dengan melabeli sendiri 100 headline.
- **Tidak memprediksi arah harga.** Rentang harga dan simulasi berasumsi drift sekitar nol.
- **Rentang harga memakai asumsi distribusi normal,** sehingga kejadian ekstrem bisa diremehkan.
- **Simulasi berasumsi pola historis berulang.** Kejadian yang belum pernah terjadi di 3 tahun terakhir tidak tercakup.
- **Nilai dalam USD.** Risiko kurs USD/IDR bagi investor Indonesia tidak dihitung.
- **Data harga gratis tidak resmi** dan bisa tertunda.
- **Survivorship bias:** daftar saham dipilih dari perusahaan yang masih ada hari ini.

---

## 11. Glosarium

| Istilah | Arti singkat |
|---|---|
| Volatilitas | Besarnya naik-turun harga, tanpa melihat arahnya. |
| Garman–Klass | Rumus mengukur volatilitas harian dari open, high, low, dan close. |
| Overnight | Perubahan harga dari close kemarin ke open hari ini. |
| Hari sentimen | Kelompok berita yang dihitung untuk satu hari bursa: dari 09:00 hari bursa sebelumnya sampai 09:00 hari itu (waktu New York). |
| Chronos-2 | Model deep learning pretrained untuk forecasting deret waktu. Menerima deret angka, bukan teks. |
| Kovariat | Deret angka tambahan yang membantu prediksi target, di sini sentimen dan jumlah berita harian. |
| HAR | Model regresi volatilitas yang memakai rata-rata volatilitas harian, mingguan, dan bulanan. Baseline riset. |
| QLIKE | Ukuran kesalahan forecast volatilitas yang lebih menghukum forecast terlalu rendah. |
| Coverage | Seberapa sering nilai asli jatuh di dalam rentang prediksi. |
| Stop-loss | Batas harga untuk menjual dan membatasi rugi. |
| VaR 95% | Rugi di batas 5% skenario terburuk. |
| CVaR 95% | Rata-rata rugi di 5% skenario terburuk. |
| Drawdown | Penurunan nilai dari titik tertinggi. |
| Block bootstrap | Membuat jalur simulasi dengan mengambil ulang potongan data historis secara acak. |
| Look-ahead bias | Kesalahan memakai informasi yang belum tersedia saat keputusan dibuat. |
| GICS | Standar klasifikasi sektor perusahaan (11 sektor). |

---

## 12. Backlog

- Model forecast harga terpisah, dibandingkan dengan baseline naif "besok = hari ini".
- Trailing stop dan notifikasi saat stop tersentuh.
- Konversi nilai portofolio ke rupiah, termasuk risiko kurs.
- Perluasan ke S&P 500.
- Notifikasi berita penting untuk saham di watchlist.
- Dedup dengan sentence embedding.
- Halaman `/eval` untuk sesi user testing (wawancara, pelabelan buta dengan Cohen's kappa, tugas skenario, kuesioner kegunaan).

---

## 13. Suggested features (belum masuk scope)

Usulan tambahan. Belum ada yang wajib; kalau satu disetujui, pindahkan ke §5 dan ke `PRD.md` / `TIMELINE.md`. Semua usulan ada di bawah fitur wajib (F1–F5) dalam urutan potong kalau waktu mepet.

### 13.1 Akun Demo (paper trading) — disetujui untuk dikerjakan

User belajar beli/jual saham dengan uang virtual. Tidak ada uang sungguhan dan tidak ada order ke broker.

**Beda dengan Simulator (6.10):** Simulator menghitung *sebaran* hasil dari 5.000 skenario masa depan sebelum membeli. Akun Demo berjalan di *waktu nyata* dengan harga sungguhan dan memberi satu hasil: untung/rugi user. Keduanya terhubung lewat tombol "Cek risiko portofolio ini" yang mengisi Simulator dengan isi akun demo.

**Sumber harga sekarang vs yang dibutuhkan**

| | Sekarang | Untuk Akun Demo |
|---|---|---|
| Sumber | yfinance, harian (`prices_daily`), diambil job 09:00 NY | **Alpaca Market Data WebSocket**, feed IEX gratis, key yang sama dengan Alpaca News |
| Kebaruan | Close kemarin | Bar 1 menit selama jam bursa |

Batas paket gratis Alpaca: 1 koneksi, data IEX saja (sekitar 2–3% volume pasar, harga bisa sedikit beda dari broker), trades/quotes maksimal 30 simbol, **minute bars tanpa batas simbol**. Karena itu yang di-subscribe adalah **bars untuk 50 saham**, bukan trades.

**Alur data**

```
Alpaca WS (wss://stream.data.alpaca.markets/v2/iex, 1 koneksi, key di backend)
  → worker: upsert live_quotes → NOTIFY 'quotes'
  → api: teruskan ke /ws kanal "quotes" → Flutter
```

- Flutter tidak pernah tersambung langsung ke Alpaca (key tidak boleh ada di aplikasi).
- Worker hanya membuka koneksi selama sesi reguler (dari `pandas_market_calendars`), reconnect dengan backoff, dan menutupnya setelah bursa tutup.
- Cadangan kalau WebSocket gagal: REST `GET /v2/stocks/snapshots?symbols=...&feed=iex` tiap 30 detik (1 request untuk 50 saham).
- Tabel baru `live_quotes(ticker PK, price, session_day, session_open, updated_at)`: `price` = close bar menit terakhir, `session_open` = open bar pertama sesi itu.
- Endpoint baru `GET /quotes` → harga terakhir 50 saham + status pasar (`open` / `closed`, jam buka berikutnya dalam UTC).

**Aturan order (meniru aplikasi saham AS di Indonesia: order di luar jam bursa masuk antrean)**

| Kondisi | Yang terjadi |
|---|---|
| Pasar buka | Order langsung terisi di `price` terbaru dari `live_quotes` |
| Pasar tutup (siang WIB, akhir pekan, libur) | Order disimpan berstatus **"Menunggu pasar buka"**; user bisa membatalkan |
| Sesi berikutnya sudah buka | Order antre terisi di **harga open sesi pertama setelah order dibuat**: `prices_daily.open` kalau barisnya sudah ada, selain itu `live_quotes.session_open` |

- Hanya market order, hanya beli/jual (tanpa short, margin, atau limit order).
- Beli berdasarkan nominal USD → lembar pecahan (4 desimal). Jual maksimal sebanyak yang dimiliki.
- Saldo awal $10.000, tanpa biaya broker, tombol "Reset akun".
- Opsional: pasang stop dari Smart Stop-Loss ke posisi. Terpicu kalau `price` ≤ stop saat pasar buka; kalau harga open sudah di bawah stop, jual di harga open.

**Penyimpanan:** di perangkat (shared_preferences), tanpa login (login tetap di luar scope). Akibatnya data hilang kalau aplikasi di-uninstall atau cache browser dihapus, dan tidak sinkron antara web dan APK. Pengisian order antre dihitung di aplikasi saat dibuka, memakai `GET /quotes` dan `/stocks/{ticker}/prices`.

**Layar:** saldo kas, nilai portofolio, untung/rugi per posisi dan total, form beli/jual, daftar order (terisi / antre / batal), label "Pasar tutup · harga penutupan terakhir" atau "Live (IEX) · diperbarui HH:MM WIB".

**Perlu diubah kalau dikerjakan:** disclaimer di atas menjadi "Aplikasi tidak mengeksekusi order nyata; Akun Demo memakai uang virtual."

**Perkiraan:** backend 1,5–2 hari (stream worker, `live_quotes`, `GET /quotes`, kanal `quotes` di `/ws`, cadangan REST), frontend sekitar 2 hari.

### 13.2 Usulan lain

| Fitur | Isi | Biaya |
|---|---|---|
| Kalender earnings | Badge "Earnings 3 hari lagi, rentang bisa terlalu sempit". Chronos-2 tidak tahu jadwal laporan keuangan. | Finnhub `/calendar/earnings`, 1 tabel kecil, 1 endpoint |
| Status bursa dalam WIB | "Buka 21:30 WIB · 3 jam lagi" / "Libur". Dipakai juga oleh Akun Demo. | Hampir nol (`pandas_market_calendars`) |
| Skrining saham | Filter berdasarkan level volatilitas, sentimen, sektor. | Frontend saja |
| High/low 52 minggu, rata-rata volume | Angka standar halaman detail saham. | Dari `prices_daily` |
| Bandingkan 2–3 saham | Berdampingan: grafik harga, **sentimen harian (S, N)**, **volatilitas historis dan forecast σ**, rentang harga. | Frontend saja, endpoint sudah ada |
| Heatmap korelasi di hasil Simulator | Menjelaskan kontribusi risiko ("NVDA dan AMD bergerak bareng"). | Tambah ke output simulator |
| Konversi rupiah *(di luar scope PRD, perlu persetujuan)* | Tampilan "≈ Rp" dari kurs harian `IDR=X`. | Kecil |
| Track record rentang per saham *(mirip `/eval`, perlu persetujuan)* | "60 hari terakhir harga berada di dalam rentang 80% sebanyak 78% dari waktu." | Dari `vol_forecasts` + `prices_daily` |
