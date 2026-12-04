# Plan Aplikasi: volty

Aplikasi pemantau berita dan risiko saham AS untuk investor ritel. Aplikasi mengambil headline berita setiap saham, memberi skor sentimen memakai **model sentimen hasil fine-tune tim**, lalu memakai skor itu sebagai input **Chronos-2** untuk memprediksi volatilitas. Dari forecast volatilitas, aplikasi menghitung rentang harga, smart stop-loss, dan simulasi portofolio.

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
Headline per saham (sejak bursa tutup terakhir jam 16.00 waktu New York)
   → hari sentimen (6.1)
   → pembersihan: relevansi + dedup (6.2)
   → model sentimen → skor per headline (6.3)
   → rangkuman harian per saham: sentimen S + jumlah berita N (6.4)
        ├→ Berita Hari Ini, dikelompokkan per sektor (6.5)
        └→ kovariat untuk Chronos-2 (6.7)

Harga harian per saham
   → volatilitas historis (6.6)
   → Chronos-2 + kovariat S dan N → forecast volatilitas (6.7)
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
| **Model sentimen** (terbaik dari FinBERT / RoBERTa / DeBERTa-v3) | ✅ Fine-tune | Teks headline → probabilitas negatif / netral / positif | Fitur 1, 2, dan kovariat Chronos-2 |
| **Chronos-2** | ❌ Zero-shot (akan finetuning jika ada waktu) | Deret volatilitas + deret sentimen + deret jumlah berita → forecast volatilitas | Fitur 3, 4, 5 |

Chronos-2 tidak membaca teks. Ia hanya menerima deret angka: volatilitas sebagai target, serta sentimen harian dan jumlah berita harian (hasil model sentimen) sebagai kovariat.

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
| Daftar saham | Ditentukan tim | Default **50 saham AS populer**, sekitar 4–5 per sektor. Bisa diperluas ke S&P 500. |
| Headline per saham | Finnhub (company news, free tier) | Diambil tiap hari. Riwayat sekitar 1 tahun di-backfill sekali di awal, untuk kovariat Chronos-2. |
| Harga harian (open, high, low, close) | yfinance | Minimal 3 tahun ke belakang. |
| Sektor tiap saham | Klasifikasi GICS (11 sektor) | Tidak perlu peta manual. |
| Data riset volatilitas | FNSPID | Untuk eksperimen resmi Pertanyaan 2, karena riwayat sentimennya bertahun-tahun. |

Batas free tier Finnhub sekitar 60 request per menit. Untuk 50 saham, fetch harian selesai dalam kurang dari satu menit.

---

## 5. Daftar fitur

| # | Fitur | Isi |
|---|---|---|
| 1 | **Cek Headline** | User menempel headline, semua model langsung memberi label, probabilitas, dan skor. |
| 2 | **Berita Hari Ini** | Headline semua saham sejak bursa tutup terakhir, diberi badge sentimen, dikelompokkan per sektor. |
| 3 | **Volatilitas & Rentang Harga** | Forecast volatilitas per saham, meter volatilitas, dan rentang harga 1 hari sampai 3 bulan. |
| 4 | **Smart Stop-Loss** | Kalkulator stop-loss berbasis forecast volatilitas, plus peluang stop tersentuh. |
| 5 | **Simulator Portofolio** | User memasukkan portofolio dan horizon, aplikasi menampilkan sebaran hasil. Ada mode backtest. |
| — | **`/eval`** (tersembunyi) | Halaman sesi user testing. |

---

## 6. Logika bisnis

### 6.1 Hari sentimen

**Tujuan:** setiap berita dipasangkan dengan hari ketika harga paling cepat bisa bereaksi, dan tidak ada data masa depan yang terpakai.

**Aturan:**
- Waktu terbit dari Finnhub (UTC) dikonversi ke zona waktu `America/New_York`, supaya pergantian daylight saving time otomatis.
- Bursa AS reguler buka 09:30–16:00 waktu New York.
- **Hari sentimen d = semua berita yang terbit setelah 16:00 hari bursa sebelumnya sampai 16:00 hari d.**
- Berita di akhir pekan dan hari libur bursa masuk ke hari bursa berikutnya.

| Waktu terbit (New York) | Hari sentimen |
|---|---|
| Rabu 10:00 | Rabu |
| Rabu 15:59 | Rabu |
| Rabu 16:20 (setelah tutup) | Kamis |
| Kamis 07:00 (sebelum buka) | Kamis |
| Jumat 18:00 | Senin |
| Sabtu atau Minggu | Senin |
| Hari libur bursa | Hari bursa berikutnya |

**Kenapa begini:**
- Harga harian sudah final saat bursa tutup jam 16:00. Berita setelahnya, misalnya laporan keuangan yang dirilis setelah bursa tutup, baru bisa memengaruhi harga besok.
- Kalau berita itu dimasukkan ke hari yang sama, data akan menunjukkan "sentimen sangat positif tapi harga biasa saja", dan simulator atau backtest bisa memakai berita yang belum ada saat harga terbentuk.
- Jam tutup bursa juga menghindari kekacauan zona waktu. Tengah malam WIB sama dengan siang hari di New York, sehingga "hari ini" versi WIB berisi setengah sesi bursa kemarin.

Di aplikasi, label yang dipakai adalah **"Berita sejak bursa tutup terakhir"**.

---

### 6.2 Pembersihan headline

**Tujuan:** hanya berita yang benar-benar membahas saham itu yang dihitung, dan setiap berita hanya dihitung sekali.

**Aturan:**
1. **Relevansi:** headline dihitung untuk saham i kalau judul atau ringkasannya menyebut ticker atau nama perusahaan i (daftar alias disiapkan per saham, misalnya AAPL → "Apple"; GOOGL → "Alphabet", "Google").
   - Headline yang tidak menyebut sama sekali tetap disimpan, tapi tidak masuk ke skor.
   - Satu headline boleh dihitung untuk lebih dari satu saham, misalnya "Apple and Microsoft beat earnings".
2. **Dedup:**
   - URL sama → buang.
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

**Badge sentimen saham hari ini:**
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

**Kenapa ada N:** lonjakan jumlah berita (laporan keuangan, skandal, akuisisi) sering lebih kuat memprediksi volatilitas daripada arah sentimennya. Ini juga menjadi salah satu skenario eksperimen (lihat bagian 8).

**Ambang ±0,15** adalah nilai awal. Setel ulang setelah melihat sebaran S yang asli.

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

**Input untuk tiap saham:**
- **Target:** deret ln σ(d), 512 hari bursa terakhir. Bentuk log dipakai supaya lonjakan ekstrem tidak mendominasi.
- **Kovariat masa lalu:** deret S(i,d) dan ln(1 + N(i,d)). Nilai masa depan keduanya belum diketahui, jadi dimasukkan sebagai *past-only covariate*. Hari sebelum riwayat berita tersedia diisi 0.

**Contoh input:**
| Hari | ln σ (target) | S | ln(1+N) |
|---|---|---|---|
| Selasa | ln(2,1%) | +0,05 | ln 2 |
| Rabu | ln(2,3%) | −0,10 | ln 3 |
| Kamis | ln(3,1%) | +0,28 | ln 4 |
| Jumat … | ? (diprediksi) | — | — |

**Output:** forecast kuantil untuk h = 1 sampai 21 hari bursa ke depan, dikembalikan dari log ke persen. Median dipakai sebagai **σ̂(h)**.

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

---

### 6.8 Rentang harga

**Tujuan:** menggantikan "tebak harga" dengan jawaban yang lebih jujur: "harga kemungkinan besar ada di antara X dan Y".

**Rumus untuk horizon H hari bursa:**
```
σ̂_H   = √( σ̂(1)² + σ̂(2)² + … + σ̂(H)² )      volatilitas kumulatif sampai hari H
batas  = P0 × exp( ± z × σ̂_H )
```
- P0 = harga penutupan terakhir.
- z = 1,28 untuk rentang 80%, z = 1,96 untuk rentang 95%.
- Diasumsikan tidak ada arah (drift = 0), karena arah harga tidak diprediksi.

**Pilihan horizon untuk user:** 1 hari, 1 minggu (5 hari bursa), 2 minggu (10), 1 bulan (21), 3 bulan (63).

**Contoh:** NVDA, P0 = $185, σ̂(h) = 2,5% untuk 5 hari ke depan.
- σ̂_5 = √(5 × 2,5²) % = 2,5 × √5 % = **5,59%**
- Rentang 80%: z × σ̂_5 = 1,28 × 5,59% = 7,16%
- Batas bawah = 185 × e^−0,0716 = **$172,2**, batas atas = 185 × e^0,0716 = **$198,7**

Tampilan: *"Dalam 1 minggu, NVDA kemungkinan besar (80%) berada di antara $172 dan $199."*

**Kenapa begini:**
- **Akar jumlah kuadrat:** yang bertambah dari hari ke hari adalah varians, bukan simpangan baku. Volatilitas 5 hari ≈ √5 × volatilitas harian, bukan 5 ×.
- **exp( )**: harga tidak bisa negatif, dan kenaikan serta penurunan dihitung dalam persen.
- **Bisa diuji:** di mode backtest (6.10), harga sungguhan seharusnya jatuh di dalam rentang 80% sekitar 80% dari waktu. Kalau jauh lebih jarang, berarti rentangnya terlalu sempit. Ini menjadi salah satu evaluasi dunia nyata di laporan.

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

**Peluang stop tersentuh:** aplikasi menjalankan mesin simulator (6.10) untuk satu saham itu dengan horizon 1 bulan, lalu menampilkan berapa persen skenario yang menyentuh harga stop.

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
| Max drawdown (median) | Penurunan terbesar dari puncak ke lembah, di skenario tengah |
| Kontribusi risiko | Saham mana yang paling banyak menyumbang ke skenario buruk |

Contoh kalimat hasil (angka ilustratif): *"Dari 5.000 skenario untuk 1 bulan, median portofolio $10.120, peluang rugi 41%, dan rugi terburuk di 5% skenario −11%."*

**Kenapa begini:**
- **Tanggal yang sama untuk semua saham:** menjaga korelasi. Kalau NVDA dan AMD biasanya jatuh bersamaan, di simulasi juga begitu. Tanpa ini, risiko portofolio terlihat lebih kecil dari kenyataan.
- **Blok 5 hari:** hari yang bergejolak cenderung diikuti hari bergejolak. Mengambil per blok mempertahankan pola itu.
- **Diskalakan dengan σ̂:** bentuk pergerakan historis (termasuk hari-hari ekstrem) tetap dipakai, tetapi besarnya mengikuti forecast volatilitas sekarang, yang sudah memperhitungkan sentimen. Inilah jalur sentimen masuk ke simulator.
- **Hasil berupa sebaran:** jawaban yang jujur bukan "kamu akan untung", tapi "seberapa besar peluang untung atau rugi".

#### Mode backtest
User memilih **tanggal mulai di masa lalu**, misalnya "kalau aku beli portofolio ini tanggal 1 Agustus".
- Semua perhitungan hanya memakai data sampai tanggal itu: forecast Chronos-2, sentimen (hari sentimen ≤ tanggal mulai), dan kumpulan z untuk bootstrap.
- Aplikasi menampilkan fan chart simulasi **ditambah garis nilai portofolio yang sebenarnya terjadi**, serta posisi hasil sebenarnya di dalam sebaran (misalnya "hasil asli ada di persentil ke-35").
- Tanggal mulai paling awal adalah tanggal ketika riwayat data sudah cukup (512 hari harga).

**Kenapa mode ini penting:**
- User bisa melihat sendiri apakah simulasinya masuk akal.
- Kalau dijalankan dari banyak tanggal mulai, tim bisa mengukur kalibrasi: harga asli seharusnya jatuh di rentang 80% sekitar 80% dari waktu. Ini menjadi bukti evaluasi dunia nyata di laporan.

---

### 6.11 Cek Headline

**Input:** user mengetik atau menempel satu headline berbahasa Inggris, dan opsional memilih saham terkait.

**Output:**
1. Label, probabilitas ketiga kelas, dan skor s dari **model utama**.
2. Hasil **model lain** (FinBERT, RoBERTa, DeBERTa) berdampingan, dengan badge **"Model beda pendapat"** kalau labelnya tidak sama.
3. Waktu inference tiap model, sebagai bahan analisis biaya komputasi.
4. Kalau saham dipilih: sentimen saham itu hari ini, dan bagaimana sentimennya kira-kira berubah kalau headline ini ikut dihitung.

**Contoh (angka ilustratif):** "Nvidia shares slump after export restrictions widen"
| Model | Label | p_neg | p_neu | p_pos | s |
|---|---|---|---|---|---|
| Model utama | Negatif | 0,88 | 0,08 | 0,04 | −0,84 |
| Model kedua | Negatif | 0,71 | 0,24 | 0,05 | −0,66 |

**Kenapa fitur ini penting:** memenuhi syarat aplikasi di rubrik secara langsung (input → model yang dilatih → output), paling mudah didemokan, dan memperlihatkan perbedaan perilaku antar model.

---

## 7. Layar aplikasi

| Halaman | Isi |
|---|---|
| **Berita Hari Ini** (home) | Kartu 11 sektor, 5 saham paling banyak diberitakan, daftar headline dengan badge sentimen |
| **Detail Saham** | Grafik harga dengan rentang harga ke depan, headline hari ini, grafik sentimen 30 hari, meter volatilitas, Smart Stop-Loss |
| **Simulator** | Input portofolio dan horizon, fan chart dan metrik, toggle mode backtest |
| **Cek Headline** | Kotak input dan hasil semua model |
| **`/eval`** (tersembunyi) | Sesi user testing |

Banner disclaimer tampil di semua halaman.

### Halaman `/eval`
1. **Wawancara singkat sebelum mencoba app**, misalnya "Seberapa sering kamu membaca berita saham AS?", "Pernah ketinggalan berita penting karena perbedaan jam?", dan "Bagaimana biasanya kamu menentukan stop-loss?"
2. **Pelabelan buta:** tester melabeli 30 headline dari data aplikasi tanpa melihat jawaban model, lalu jawaban model ditampilkan.
3. **Analisis:** Cohen's kappa tiap tester vs model.
4. **Tugas berbasis skenario:** "Apa arti rentang harga NVDA ini?", "Tentukan stop-loss moderat untuk TSLA", "Simulasikan portofolio ini selama 1 bulan dan jelaskan risikonya". Lalu kuesioner kegunaan singkat.

---

## 8. Kaitan dengan riset dan rubrik

### Eksperimen
| Bagian | Baseline | Skenario | Metrik |
|---|---|---|---|
| Model sentimen | Sesuai proposal (mis. kamus Loughran-McDonald, BERT-base) | Perbandingan model, learning rate, loss biasa vs class-weighted, zero-shot vs fine-tune, in-domain vs out-of-domain | Macro-F1, per-class F1, confusion matrix |
| Volatilitas (FNSPID) | HAR | Chronos-2 tanpa kovariat → + S → + S dan N → (opsional) + LoRA | QLIKE, MSE pada log volatilitas |
| Rentang harga | — | Mode backtest dari banyak tanggal mulai | Coverage rentang 80% dan 95% |

### Hal wajib dari rubrik yang perlu disiapkan
- Kurva training loss, validation loss, dan metrik per epoch untuk model sentimen.
- Error analysis: tabel contoh salah prediksi dan pola penyebabnya.
- Biaya komputasi: waktu training, waktu inference, memori, ukuran model.
- Penjelasan arsitektur, tujuan pretraining, dan keterbatasan Chronos-2 (tidak boleh diperlakukan sebagai black box).
- AI Usage Log.

**Urutan prioritas pengerjaan:** eksperimen model sentimen → eksperimen volatilitas → Cek Headline → Berita Hari Ini → Detail Saham (rentang harga + stop-loss) → Simulator → mode backtest → `/eval`. Kalau waktu mepet, mode backtest dan peluang stop tersentuh yang pertama disederhanakan.

---

## 9. Ringkasan parameter awal

| Parameter | Nilai awal | Bagian |
|---|---|---|
| Jumlah saham | 50 | 4 |
| Batas hari sentimen | 16:00 waktu New York | 6.1 |
| Jendela dedup | 48 jam | 6.2 |
| Ambang badge sentimen | ±0,15 | 6.4 |
| Minimal berita (label "berita sedikit") | 2 | 6.4 |
| Konteks Chronos-2 | 512 hari bursa | 6.7 |
| Horizon forecast Chronos-2 | 21 hari bursa | 6.7 |
| Rentang harga | 80% (z = 1,28) | 6.8 |
| Pengali stop k | 1,5 / 2,0 / 2,5 | 6.9 |
| Batas D% | 3% – 25% | 6.9 |
| Jendela σ_ref | 20 hari | 6.10 |
| Panjang blok bootstrap | 5 hari | 6.10 |
| Jumlah skenario | 5.000 | 6.10 |
| Horizon maksimal simulator | 3 bulan (63 hari bursa) | 6.10 |

---

## 10. Limitasi (tulis di laporan)

- **Riwayat sentimen di aplikasi sekitar 1 tahun,** sedangkan konteks Chronos-2 512 hari. Sebagian kovariat bernilai 0, jadi efek sentimen di aplikasi bisa lebih kecil daripada di eksperimen FNSPID.
- **Filter relevansi berbasis nama:** bisa melewatkan berita yang memakai nama produk saja (misalnya "iPhone" tanpa "Apple"), kecuali dimasukkan ke daftar alias.
- **Dedup sederhana:** berita yang ditulis ulang dengan kata berbeda bisa terhitung dua kali.
- **Model sentimen dilatih di kalimat berita keuangan umum,** bukan khusus headline per perusahaan. Akurasinya di data aplikasi perlu diukur, misalnya dengan melabeli sendiri 100 headline.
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