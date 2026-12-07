# Memory log

## 2026-12-06
- Created the volty logo set (redrawn the same day: slimmer bird, smooth bezier shapes, crest tucked behind the head): a purple bird mascot with a lightning-bolt crest (volty = volatility + volt), plus wordmark, horizontal lockup (light and dark) and app icon.
- Colours: violet #8B3DFF / #6A28E0, soft violet #EFE6FF, amber #FFC21A for beak, feet and bolt.
- Files: `brand/volty-mark.svg`, `brand/volty-logo.svg`, `brand/volty-logo-dark.svg`, `brand/volty-wordmark.svg`, `brand/volty-app-icon.svg`, `brand/index.html` (preview page).
- Open: wordmark uses live `<text>` (Inter); convert to outlined paths before final use. Brand colours are not yet in DESIGN.md (it still lists Apple blue).

## 2026-12-06 (logo v3)
- Replaced the mascot with a minimalist geometric bird (after user references): one violet hue in three tints, wing shaped as a lightning bolt, white eye dot; no amber, blush or legs.
- Palette: #8B3DFF body, #5B21D6 bolt wing, #C9A8FF beak, #F1EAFF icon background, #1A0B3D dark background and wordmark ink.
- Files: same `brand/` set plus new `brand/volty-app-icon-dark.svg`.
- Open: wordmark still live `<text>`; DESIGN.md still lists Apple blue.
- Added gradients: body #B07CFF→#8B3DFF→#6A24E6, bolt #6E34F0→#4514B0, beak #E4D4FF→#B08CFF, soft white radial shine on the head, radial icon backgrounds (light and dark).
- Reworked eye (white sclera, iris, two highlights, eyelid arc) and beak (curved upper and lower mandible with gradients, tucked under the head).
- Eye changed to a plain white vertical capsule (12x26, rx 6), no pupil, per user request.
- Beak made shorter and rounder (cartoon) with a soft mouth line. Accents: yellow rejected by user as clashing with violet; now pink (beak #FFB3D6→#FF6FAE, bolt #FF8AC4→#F0468F) as default, mint alternative in `volty-app-icon-mint.svg` / `volty-app-icon-dark-mint.svg`. Waiting for user to pick.
- Lightning wing redrawn softer: curved edges and rounded corners (all files incl. mint variants).
- Wing redrawn to follow the body curve and taper into the tail, with one soft bolt-like step on its lower edge (the full lightning shape felt forced).
- Wing scaled down to 72% (user: too big).

## 2026-12-06 (bird shape options)
- User likes the style but finds the round head too Twitter-like. Made three alternative shapes, same palette: A crested bird (swept-back crest), B geometric head (flat crown, angled face), C in flight (white dove on a violet tile).
- Files: `brand/options.html`, `brand/opt-{a,b,c}-icon.svg`, `opt-{a,b,c}-icon-dark.svg`, `opt-{a,b,c}-logo.svg`.
- Open: waiting for the user to pick an option; then apply it to the main `volty-*` files and remove the unused option files. Pink vs mint accent also still open.
- User picked direction C (flying bird) but in violet. Added C1 (all violet, lighter front wing) and C2 (pink front wing): front wing separated by a thin background-coloured gap, crest removed (read as a horn), forked tail added. Files `opt-c1-*`, `opt-c2-*`; shown first in `options.html`.
- C1/C2 redrawn: side-view flying attempts looked fat / fish-like / bat-like with wrong wing angles; replaced with a top-down swallow (swept-back wings, forked tail, two capsule eyes) rotated 32°. C1 light-violet wings, C2 pink wings.
- User idea: bird movement forms the letter V. Added V1 (light-violet wing) and V2 (pink wing): wing = left stroke, body rising to head = right stroke, meeting at the bottom point. Files `opt-v1-*`, `opt-v2-*`, first in `options.html`.
- V redone per user ("the V should be the wings, plus a head"): front-facing bird, two raised feathered wings form the V, round head at the point with two capsule eyes and a small pointed pink beak. Dropped: tail feathers (looked like octopus legs), rounded beak (looked like a tongue).
- User still prefers direction C (in flight), wings per a side-view swallow reference (pngtree link could not be downloaded: site blocks automated fetches). Drew option S from general swallow anatomy: violet, long sickle wings swept back (near wing light violet with gap, far wing lower), forked tail streamers, slim body. Files `opt-s-*`, first in `options.html`.
- C3: original C bird kept exactly (body, crest, beak, tail paths unchanged), recoloured violet, wings replaced by swept-back crescent (swallow) wings blending into the body. Reference image still not downloadable. Note: the crest reads as a horn once the front wing no longer overlaps the head.
- C3 wings changed to thick fan-shaped "angel" wings (wide base, rounded top, rounded feather scallops on the back edge, two soft layer lines); belly slimmed. Crest still reads as a horn.
- Option D (dove in flight): user wants a pigeon/dove and thinner wings. Small round head without crest, short pink beak, rounded fan tail, slim body, angel wings scaled to 0.82 x 0.6. Files `opt-d-*`, first in `options.html`.
- Option D wings thinned again (scale 0.84 x 0.44); bird nudged up in the icon.
- Option D body reshaped (user: too oval, fish-like): shorter body with a full chest under the neck, curved back, feathered fan tail angled down instead of a fin-like teardrop.
- Angle options for the dove in `brand/angles.html`: D-a side level (current), D-b side climbing (tilted 20°), D-c three-quarter with both wings raised, D-d seen from above. Files `opt-da-*` … `opt-dd-*`.
- User likes the climbing pose; made four climbing views in `brand/climbing.html`: side 20° (cb1), side 35° (cb2), three-quarter climbing (cb3), from above heading up-right (cb4). Files `opt-cb1-*` … `opt-cb4-*`.
- True three-quarter climbing views in `brand/three-quarter.html`: tq1 3/4 front (both eyes, near wing big, far wing behind head), tq2 3/4 from below (belly), tq3 3/4 back (flying away, one eye). All tilted 30° toward up-right. Files `opt-tq1-*` … `opt-tq3-*`.

## 2026-12-06 (logo final)
- Final logo chosen by user: option C, white bird in flight (raised wings, small crest, pink beak, violet capsule eye) on a violet gradient tile, unchanged.
- Applied to `brand/volty-app-icon.svg`, `volty-app-icon-dark.svg`, `volty-mark.svg` (same as app icon), `volty-logo.svg` (tile + wordmark), `volty-logo-dark.svg` (light wordmark). `volty-wordmark.svg` unchanged. `brand/index.html` updated.
- Removed all option files (`opt-*`, options/angles/climbing/three-quarter pages, mint icons).
- Open: wordmark text still live `<text>` (Inter), convert to paths before release; DESIGN.md colours still Apple blue, update to violet palette (#8B3DFF family, #1A0B3D ink).

## 2026-12-06 (wordmark font + DESIGN.md)
- Wordmark converted to outlines in Inter Display Bold (same family the slides use outside Apple devices), so it renders identically everywhere: `brand/volty-logo.svg`, `volty-logo-dark.svg`, `volty-wordmark.svg`. Inter OFL licence saved as `brand/Inter-LICENSE.txt`. SF Pro not used in brand assets (licence restricts it to Apple-platform UI).
- Rewrote `DESIGN.md` for volty: violet palette (#8B3DFF, #6A24E6, #A26BFF, ink #1A0B3D), SF Pro/Inter type stack, logo usage rules, components, contrast pairs (verified).
- Open: none for the logo. Kerning pairs were not applied when outlining (plain advances + tracking); fine at current sizes.

## 2026-12-06
- Slide PDF export: `@media print` sekarang memakai `print-color-adjust:exact`, jadi warna latar ikut tercetak.
- Brand page: urutan font, ketebalan judul 600, dan spasi huruf disamakan dengan slide.
- Files: experiment/slides_apple.html, app/brand/index.html
- Open: belum dicek di browser.

## 2026-12-06 (review perencanaan 2 minggu)
- Review PLAN.md, ARCHITECTURE.md, ERD.md dari sisi bisnis/scope untuk target 2 minggu. Tidak ada file perencanaan yang diubah.
- Temuan utama: belum ada jadwal 14 hari + pembagian tim, eksperimen volatilitas (FNSPID/HAR/Chronos-2) belum dimulai, PLAN masih menyebut 3 model padahal REPORT final = E-DeBERTa dari 5 model, AGENTS.md masih merujuk PRD.md yang sudah dihapus, sektor "GICS tanpa peta manual" tidak bisa dari yfinance/Finnhub gratis.
- Open: user memutuskan pemangkasan scope (WebSocket/sim_jobs → sinkron, /eval → Google Form, APK opsional) dan apakah jadwal 14 hari ditulis ke PLAN.md.

## 2026-12-06 (sinkronisasi dokumen: volty + DeBERTa)
- PLAN/ARCHITECTURE/ERD disesuaikan: hanya DeBERTa-v3-base (skenario E), tabel `models` dihapus (`headline_scores` jadi 1:1 + `model_version`), `/eval` + tabel eval dipindah ke backlog, LoRA Chronos-2 dihapus, struktur folder pakai `app/frontend`, `app/backend`, `experiment/`.
- Arsitektur tetap (WebSocket, sim_jobs, events). AGENTS.md: rujukan PRD.md → PLAN.md (PRD belum dibuat, sesuai permintaan user).
- Files: app/PLAN.md, app/ARCHITECTURE.md, app/ERD.md, app/AGENTS.md
- Open: TIMELINE.md per chapter (nanti diminta user), cek jam terbit di FNSPID, sumber sektor/alias 50 saham, domain untuk named tunnel.

## 2026-12-06 (daftar 50 ticker)
- Daftar 50 saham AS (11 sektor GICS, nama, alias) ditambahkan ke `experiment/chronos.ipynb` sebagai `stocks_df` / `tickers`, dengan assert 50 unik dan 11 sektor (sudah dijalankan, lolos).
- Kriteria: populer di ritel Indonesia, listing < 2018, bukan ADR, tanpa GE/BRK.B.
- Files: experiment/chronos.ipynb
- Open: cek ke-50 ticker ada di FNSPID dan jumlah beritanya per tahun; nanti salin ke `app/backend/data/stocks.csv` untuk worker.

## 2026-12-06 (sumber data di chronos.ipynb)
- Menambahkan cell markdown "Sumber data" ke `experiment/chronos.ipynb`: dataset eksperimen (Alpaca News / FNSPID, yfinance auto_adjust, pandas_market_calendars) dan API aplikasi (Alpaca News utama + Finnhub cadangan, yfinance + Alpaca bars feed=sip cadangan).
- Files: experiment/chronos.ipynb
- Open: cek riwayat gratis Alpaca (berita NVDA 2019) dan batas request-nya; setelah itu update PLAN §4, ARCHITECTURE (env ALPACA_API_KEY, alur fetch), ERD (`headlines.provider`, unique `(provider, source_id)`).

## 2026-12-06 (review setelah Chronos-2 zero-shot)
- Review `experiment/chronos.ipynb` (zero-shot selesai: berita Alpaca sejak BIRTH 29 Apr 2026, tuning s/d 31 Agu, test mulai 1 Sep) terhadap PLAN/ARCHITECTURE/ERD. Tidak ada file diubah.
- Temuan: konfigurasi terbaik di tuning = `chronos2_k` (tanpa sentimen, x1,21), bertentangan dengan narasi PLAN (sentimen masuk forecast); PLAN 6.7 belum punya koreksi k; baseline HAR dan MSE log belum ada (pakai naive + EWMA); FNSPID tidak dipakai; dokumen masih Finnhub + riwayat 1 tahun.
- Open: user memutuskan konfigurasi Chronos untuk app, sumber berita (Alpaca + Finnhub untuk perpanjang riwayat?), tambah HAR atau ubah PLAN §8; lalu sinkronkan PLAN §4/6.7/6.10/§8/§10, ARCHITECTURE 4.1/env, ERD provider.

## 2026-12-07 (review setelah hasil Chronos-2 lengkap)
- Review REPORT §9 (commit 4207e5c: HAR, MSE, coverage, FNSPID, Finnhub+Alpaca) terhadap PLAN/ARCHITECTURE/ERD. Researcher sudah mengubah PLAN 6.7 (κ = 1,21), 6.8 (coverage), §8, §10. Tidak ada file lain yang diubah.
- Sisa blocker: pilih kovariat S vs S+N (PLAN 6.7 "belum diputuskan"), aturan hitung ulang κ (κ 1,21 vs 1,37 di kondisi aplikasi), sumber berita aplikasi masih Finnhub di PLAN §4/6.1, ARCHITECTURE 4.1/4.3/stack/env, ERD (provider); backfill forecast historis untuk backtest (PLAN 6.10 "512 hari harga"); sektor GICS → stocks.csv; docker-compose.yaml kosong; belum ada folder backend/frontend dan TIMELINE.md.
- Open: user memutuskan S vs S+N, κ awal + jadwal re-fit, tanggal awal backfill; lalu sinkronkan dokumen dan mulai TIMELINE.md.

## 2026-12-07 (sinkron dokumen final + PRD + TIMELINE)
- Keputusan user: kovariat Chronos-2 = S saja (`chronos2+s`); κ dihitung ulang tiap hari bursa pertama minggu itu, κ = √(mean σ²/q50²) dari 60 hari bursa terakhir (min 20, awal 1,21), disimpan di tabel baru `kappa_fits`; backfill berita + forecast walk-forward sejak 10 Des 2025; berita live Alpaca, backfill/cadangan Finnhub hanya Benzinga.
- PLAN (§2–4, 6.1, 6.4, 6.7, 6.10, §8–10), ARCHITECTURE (diagram, 4.1–4.3, 4.7 backfill, stack, folder, tabel, env, tes, urutan), ERD (provider, kappa_fits, hapus industry) disesuaikan. Baru: PRD.md (untuk agent backend), TIMELINE.md (7–20 Des, 7 bab), backend/data/stocks.csv (50 saham dari chronos.ipynb). AGENTS.md menunjuk ke PRD.md.
- Files: app/PLAN.md, app/ARCHITECTURE.md, app/ERD.md, app/PRD.md, app/TIMELINE.md, app/AGENTS.md, app/backend/data/stocks.csv
- Open: docker-compose.yaml masih kosong (tugas Bab 1 BE); nama anggota tim per peran di TIMELINE; domain named tunnel.

## 2026-12-07 (Bab 1 BE: fondasi)
- Dibuat: `docker-compose.yaml` (db, api, worker, cloudflared dengan profile `tunnel`), `.env.example`, `backend/Dockerfile`, migrasi Alembic `0001_initial` (seluruh tabel ARCH 7.2, termasuk `kappa_fits` dan `headlines.provider`), api minimal (`/health`), worker placeholder, modul `core/` (sentiment_day, cleaning, aggregation, volatility, forecast κ, price_range, stoploss) + `tests/test_core.py`.
- `pytest` lolos (16 tes, contoh angka PLAN). Port: api 8000, db 127.0.0.1:5433 → 5432, Flutter web dev 3000 (belum dibuat). Stop-loss: D dibulatkan 4 desimal supaya cocok dengan contoh PLAN ($169,47).
- Files: app/docker-compose.yaml, app/.env.example, app/.env (lokal, gitignored), app/backend/** (kecuali data/).
- Open: `docker compose up` belum diuji karena Docker Desktop tidak menyala (compose config valid). Migrasi belum dijalankan ke Postgres asli. Requirements belum memuat torch/transformers/chronos (Bab 2). `core/forecast.py` belum punya penyusun input Chronos (geser S).

## 2026-12-07 (Dockerfile multistage)
- `backend/Dockerfile` jadi multistage (builder → runtime); aturan baru "Docker" ditambahkan ke AGENTS.md.
- Files: app/backend/Dockerfile, app/AGENTS.md
- Open: build belum diuji (Docker Desktop mati).

## 2026-12-07 (Bab 2, bagian 1: seed + harga + σ)
- Bab 1 BE terbukti: compose up (db healthy, api, worker), `/health` ok, migrasi membuat 14 tabel. Model DeBERTa ada di `app/models/` (di-ignore git); `.env` tidak dibaca agent (rahasia).
- Ditambah: `db/session.py`, `worker/seed.py` (50 saham), `worker/prices.py` (yfinance auto_adjust sejak 2018 → `prices_daily`, σ GK+overnight → `vol_daily`, upsert idempotent). Dijalankan: 50 saham, 112.200 baris harga (2018-01-02 s/d 2026-12-04), 112.150 baris σ. Dependency baru: yfinance, httpx, apscheduler.
- Files: app/backend/db/session.py, worker/seed.py, worker/prices.py, requirements.txt
- Open: fetch berita (Alpaca + Finnhub), skor DeBERTa, `sentiment_daily`, κ, penyusun input Chronos + forecast, job harian 09:00 + catch-up, backfill. Perlu torch/transformers/chronos-forecasting di requirements (image besar; pakai torch CPU). σ belum dibandingkan dengan dataset eksperimen (`dataset/chronos` tidak ada di repo saat dicek).

## 2026-12-07 (Bab 2, bagian 2: berita → skor → sentiment_daily)
- Ditambah: `worker/news_sources.py` (Alpaca + Finnhub Benzinga, retry, paging, split jendela), `worker/news.py` (simpan headline idempotent, hari sentimen, relevansi alias, dedup judul 48 jam, skor DeBERTa, event `news.updated`, catatan `pipeline_runs`), `worker/sentiment_daily.py` (tutup hari, 50 baris/hari termasuk s=0,n=0), `worker/calendar.py`, `ml/sentiment.py` (DeBERTa dari `MODEL_DIR`, label dari `config.json`). requirements: torch CPU + transformers. Compose me-mount `./models:/models:ro` dan menimpa `MODEL_DIR` ke path container.
- Env var diseragamkan ke `ALPACA_API_KEY_SECRET` (sesuai `.env` user) di kode, `.env.example`, PRD, ARCHITECTURE.
- Diuji nyata (Alpaca gratis OK): 2–7 Des → 259 headline, 259 skor (197 neutral, 32 neg, 30 pos), 260 tautan relevan, ulang fetch = 0 baris baru; `sentiment_daily` 4 & 7 Des = 50 baris/hari.
- Files: app/backend/{worker,ml}/*, requirements.txt, docker-compose.yaml, .env.example, PRD.md, ARCHITECTURE.md
- Open: κ + penyusun input Chronos + forecast (`ml/chronos.py`, `CHRONOS_REVISION`), job harian 09:00 + catch-up + fallback Finnhub saat Alpaca gagal + scheduler, backfill (Finnhub 10 Des 2025–28 Apr 2026, Alpaca sejak 29 Apr), tes pipeline. Fetch live 8 jam (S_live) dihitung saat dibaca (Bab 3). Dedup: berita yang datang terlambat tidak membalik is_duplicate baris yang sudah ada selain lewat MARK_DUPLICATES pada norm yang sama.

## 2026-12-07 (κ awal 1,37, cek DeBERTa, torch CUDA)
- κ awal diubah 1,21 → 1,37 (REPORT 9: periode Des 2025–Jun 2026 = kondisi backfill aplikasi): `core/forecast.py`, PLAN (6.7, §9), PRD, ARCHITECTURE 7.2, ERD 3.7b. Contoh angka 1,21 di PLAN/tes tidak diubah.
- Cek model DeBERTa (GPU, venv experiment): tidak rusak. PhraseBank 50Agree F1 0,948 (data latih, distribusi prediksi sama dengan label), Twitter valid F1 0,877 (REPORT TW test 0,875), FiQA ±0,05 F1 0,548 (REPORT 0,563), `id2label` 0 neg/1 pos/2 neu. 76% neutral di berita Alpaca (197/259) wajar: headline berita korporat memang netral, mirip PhraseBank (59%) dan Twitter (66%).
- Temuan: semua artikel Alpaca 2–7 Des bersumber `fiscal.ai`, bukan Benzinga seperti di PRD/PLAN.
- Torch → CUDA: requirements tanpa extra-index CPU, `ml/sentiment.py` memakai cuda bila ada, compose memberi GPU (`deploy.resources.reservations.devices`) ke api dan worker.
- Open: build image GPU gagal karena Docker Desktop tidak bisa resolve DNS (registry/pypi), image lama masih CPU. Setelah jaringan Docker pulih: `docker compose build`, cek `torch.cuda.is_available()` di container (butuh NVIDIA toolkit di Docker Desktop/WSL2).
- (update) Image GPU berhasil dibangun: torch 2.15.0+cu132, `torch.cuda.is_available()` True (RTX 4060) di container worker. Ukuran image 9,56 GB (api dan worker berbagi layer). Dockerfile pakai `pip --retries 10 --timeout 120` karena koneksi container ke PyPI lambat (~0,7 MB/s), build pertama ±1 jam; build berikutnya cepat selama requirements.txt tidak berubah.

## 2026-12-07 (Bab 2, bagian 3: Chronos-2, κ, job harian, backfill)
- Ditambah: `ml/chronos.py` (Chronos2Pipeline, revisi dari `CHRONOS_REVISION`, GPU, keluaran di-exp ke σ), `worker/forecast.py` (susun konteks 512 hari + S digeser, upsert `vol_forecasts`), `worker/kappa.py` (κ mingguan dari 60 hari bursa, minimal 20 hari target, tanpa kebocoran), `worker/daily.py` (catch-up + job harian: berita → tutup hari sentimen → harga → κ → forecast → event; fallback Finnhub), `worker/main.py` (APScheduler NY: berita tiap 30 menit, harian 09:00 Sen–Jum, catch-up saat start), `worker/backfill.py` (resumable per langkah lewat `pipeline_runs`). `requirements-chronos.txt` terpisah supaya layer torch tidak diunduh ulang. HF cache host di-mount ke container.
- Diuji: forecast 1 hari = 1.050 baris, NVDA q50 ≈ 4,9% di 7 Des. Bug ditemukan dan diperbaiki: `fit_week` IndexError untuk target di luar kalender.
- Insiden: `docker compose up -d` menyalakan worker permanen yang menjalankan catch-up 400 hari tanpa berita historis dan mencemari `vol_forecasts`, `sentiment_daily`, `kappa_fits`; semua dibersihkan, worker dihentikan selama backfill.
- Backfill sedang berjalan (berita Finnhub per 14 hari → Alpaca → sentiment_daily → forecast walk-forward → κ). Langkah κ memakai kode lama di proses yang sedang jalan; setelah selesai jalankan ulang `python -m worker.backfill` (idempoten) untuk mengisi `kappa_fits` dengan kode yang sudah diperbaiki, lalu cek QLIKE vs EWMA dan κ 1,1–1,5.
- Open: cek kewajaran backfill (QLIKE `chronos2+s`×κ < EWMA, κ 1,1–1,5), nyalakan worker (`docker compose up -d worker`) setelah backfill, tes pipeline (catch-up 2 hari), labeli 100 headline (tugas ML). Hari pertama 10 Des 2025 jendela beritanya parsial (mulai 00:00 UTC).

## 2026-12-07 - FastAPI read API (Bab 3)
- Added read endpoints (/stocks, /news/today, /stocks/live-sentiment, /sectors/today, /stocks/{ticker}, /prices, /sentiment, /range), POST /stoploss (no hit_prob_1m yet), /health (db + last fetch_news), POST /headline/check, POST /feedback/label. Reuse core/ for all formulas; errors are `{"detail": "..."}` (400/404/422/429/413/503).
- In-process sliding-window rate limit per client_id (header X-Client-Id or body) plus a global cap per endpoint; limiters for /simulations already defined in api/ratelimit.py. Security review done for headline/check and feedback/label (body size cap, key cap, fullmatch client id, generic errors).
- Tests: tests/test_api.py (45 tests total pass) mock api.queries, not a real DB; SELECTs were checked read-only against the live db via psql.
- Files: backend/api/{main,deps,schemas,queries,ratelimit}.py, backend/api/routers/{read,forecast,headline}.py, backend/tests/{conftest,test_api}.py.
- Open: range/stoploss untested on real data (vol_forecasts empty during backfill); rate limit is per process (single uvicorn worker only) and behind the tunnel the IP fallback is the tunnel IP; hit_prob_1m and /simulations in Bab 5; sectors/today and headline s_today use the latest sentiment_daily day, which may be an all-zero day not yet filled.

## 2026-12-07 (tes pipeline + sinkron docs)
- Tes `backend/tests/test_pipeline.py` (9 tes): store_articles idempotent, hari sentimen Rabu 09:00 NY -> Kamis, artikel tanpa alias is_relevant=false, 1 headline 2 perusahaan = 2 baris headline_stocks, sentiment_daily 50 baris (s=0,n=0 tanpa berita), `fit_week` None dengan <20 hari target dan tanpa forecast target >= hari minggu, catch-up `missing_forecast_days`. Tes DB di-skip kalau `TEST_DATABASE_URL` kosong; `score_texts` di-mock, tanpa GPU. Dijalankan di DB sementara `volty_test` lewat `docker compose run --rm --no-deps -v backend:/app:ro worker` (alembic upgrade head lalu pytest; DB di-drop sesudahnya). Hasil: 9 lulus; `venv pytest -q` 46 lulus, 8 skip.
- Docs: PRD §3 (tabel berita live), PLAN §4 (dua baris) dan §10 (dua poin), ARCHITECTURE diagram 2 baris diubah: artikel Alpaca = `fiscal.ai`, bukan Benzinga; distribusi S backfill vs live bisa berbeda. Env `ALPACA_API_KEY_SECRET` sudah konsisten di kode, `.env.example`, docs.
- Files: backend/tests/test_pipeline.py, PRD.md, PLAN.md, ARCHITECTURE.md, MEMORY.md.
- Open: tidak ada bug worker/core ditemukan. Perlu diputuskan apakah live Alpaca difilter/diukur terhadap Benzinga (cek skala N dan S saat backfill selesai).

## 2026-12-07 - Simulator inti + git hygiene
- `backend/core/simulator.py` (numpy murni): standardized_returns, simulate_log_paths (block bootstrap 5 hari, tanggal sama untuk semua saham, seed, progress tiap 10%), summarize (fan p5-p95, median akhir, peluang rugi, VaR/CVaR 95%, median max drawdown, kontribusi risiko), stop_touch_probability, realized_result (backtest). 5000x63x10 sekitar 0,08 s.
- `__pycache__/` dan `*.pyc` masuk .gitignore; 10 file .pyc yang terlacak di-untrack (`git rm --cached`, file tetap ada).
- Files: backend/core/simulator.py, backend/tests/test_simulator.py, .gitignore, MEMORY.md.
- Open: VaR/CVaR dikembalikan sebagai pecahan modal awal (positif = rugi); kontribusi risiko = porsi rugi rata-rata 5% skenario terburuk (jumlah 1). Worker/API belum memanggil simulator (sigma_hat h>21 = rata-rata 1 tahun disiapkan pemanggil).

## 2026-12-07 (review commit simulator bec43f8)
- Cek commit bec43f8: `.env` tidak ter-commit (hanya `.env.example` tanpa rahasia), .pyc di-untrack. Definisi agent untuk max drawdown (median dari max drawdown per skenario) dan kontribusi risiko (porsi rata-rata kerugian di 5% skenario terburuk = kontribusi CVaR) disetujui dan ditulis di PLAN 6.10.
- Files: app/PLAN.md
- Open: frontend perlu menangani kontribusi risiko negatif; `realized_result` mengasumsikan baris pertama harga = close sebelum tanggal mulai (pastikan pemanggil di worker begitu).

## 2026-12-07 (definisi simulator disetujui)
- Max drawdown median dan kontribusi risiko (component CVaR) dipertahankan; PLAN 6.10 sudah memuat keduanya dan cocok dengan `core/simulator.py`. Porsi bisa negatif: Flutter menampilkannya sebagai "lindung nilai", bukan bar negatif. Kalau rata-rata kerugian di 5% terburuk <= 0, kode mengembalikan semua porsi 0 (jumlahnya bukan 100%).
- **Untuk worker backtest (Bab 5):** `realized_result` butuh horizon+1 baris harga, baris 0 = close hari bursa SEBELUM tanggal mulai. Salah baris tidak menimbulkan error, hanya menggeser persentil satu hari; tulis tesnya saat worker dibuat.
- Files: app/MEMORY.md
- Open: PLAN.md belum di-commit.

## 2026-12-07 (kasus tepi kontribusi risiko)
- PLAN 6.10 dan PRD 4.8: kalau rata-rata kerugian di 5% skenario terburuk ≤ 0, semua porsi = 0 dan layar menampilkan "Tidak ada kontribusi risiko".
- Files: app/PLAN.md, app/PRD.md
- Open: tim Flutter menangani porsi negatif dan kasus semua 0.

## 2026-12-07 (Bab 2 selesai: backfill + cek kewajaran)
- Backfill selesai: 24.778 headline (Finnhub 10.272, Alpaca 14.506), `vol_forecasts` 248 hari (10 Des 2025 – 4 Des 2026), 47 baris `kappa_fits`. Cek PRD 4.4: QLIKE `chronos2+s`×κ 0,480 vs EWMA 0,502 (semua h), h=1 0,433 vs 0,459; menang di 11 dari 13 bulan (kalah Mar dan Des 2026). κ 1,17–1,57; 5 minggu Feb–Mar 2026 di 1,51–1,57, sedikit di atas rentang 1,1–1,5.
- Bug diperbaiki: backfill menutup hari ini sebelum 09:00 New York (`worker/calendar.closed_trading_days`, dipakai backfill dan daily); baris prematur 7 Des dihapus. Worker dinyalakan, job 09:00 NY akan mengisi 7 Des.
- Smoke test API di data asli: `/health`, `/stocks/NVDA/range`, `/headline/check` (negative). Panggilan pertama ±16 detik (muat model).
- Files: app/backend/worker/{calendar,daily,backfill}.py, tests/test_pipeline.py
- Open: pantau job harian pertama; panggilan pertama `/headline/check` lambat (muat model saat start bila mengganggu); tes pipeline berbasis DB belum dijalankan ulang setelah perubahan ini.

## 2026-12-07 (pelabelan 100 headline Alpaca + folder frontend)
- 100 headline Alpaca relevan (sampel deterministik) dilabeli **oleh Claude (AI), bukan manusia**, tanpa melihat prediksi model; kolom `human_verified` masih kosong. Terhadap label itu: akurasi DeBERTa 0,80, macro F1 0,661 (neg 0,471 / neu 0,868 / pos 0,645). Jangan dilaporkan sebagai anotasi manusia; perlu diverifikasi tim dan ditulis di AI Usage Log.
- Temuan: "NUE Power Corp" dianggap relevan untuk NUE (Nucor): false positive filter alias ticker.
- `app/frontend/` dibuat (README saja; Flutter SDK belum terpasang).
- Files: experiment/app_labels/{labels_100.csv,evaluate.py}, app/frontend/README.md

## 2026-12-07 (CORS + preload DeBERTa di api)
- CORS dari env `CORS_ORIGINS` (dipisah koma, kosong = tidak ada origin), GET/POST, header Content-Type/X-Client-Id, tanpa credentials. Penanganan 500 dipindah dari `exception_handler(Exception)` ke middleware supaya respons 500 membawa header CORS; `CORSMiddleware` harus tetap middleware yang ditambahkan paling akhir.
- `PRELOAD_MODEL=1` (default mati, dinyalakan di service api compose) memuat DeBERTa di thread latar saat lifespan; `ml/sentiment._load` tidak lagi meninggalkan state setengah jadi kalau gagal.
- Files: backend/api/main.py, backend/ml/sentiment.py, backend/tests/{test_cors.py,conftest.py}, docker-compose.yaml
- Open: image api perlu di-build ulang dan waktu panggilan pertama dicek; `Retry-After` belum di-expose ke browser (`expose_headers`) kalau frontend memerlukannya.

## 2026-12-07 (Bab 6 BE: backtest, backup, panduan tunnel)
- `worker/backtest.py::run_backtest(params, progress)`: forecast as_of_day = tanggal mulai, κ terakhir valid_from <= tanggal mulai, harga beli = close hari bursa sebelumnya, z dan rata-rata σ 252 hari (h > 21) hanya dari hari < tanggal mulai; return {fan, metrics, actual:{values, percentile}}; error = ValueError berbahasa Indonesia. Syarat akhir dibaca harfiah: hari bursa ke-(indeks mulai + horizon) harus punya harga (satu hari lebih ketat dari yang dibutuhkan jalur aktual).
- `backup_db.ps1` (pg_dump -Fc di dalam container lalu `docker compose cp`) ke `app/backups/` (di-ignore); sudah dijalankan, dump 12,6 MB terbaca penuh oleh pg_restore. `DEPLOY.md`: named/quick tunnel, CORS_ORIGINS, backup/restore. Tunnel TIDAK dinyalakan.
- Diuji: `tests/test_backtest.py` (termasuk tes SQL anti-kebocoran di DB sementara `volty_test_bt`, sudah di-drop); run read-only ke DB live mulai 2026-06-01: 0,15–0,36 s, persentil 10,9 (NVDA/AAPL/XOM, 21 hari) dan 15,5 (10 saham, 63 hari). Tanggal mulai paling awal saat ini 2026-01-12.
- Files: backend/worker/backtest.py, backend/tests/test_backtest.py, backup_db.ps1, DEPLOY.md, ../.gitignore, MEMORY.md.
- Open: restore dan tunnel belum diuji; integrasi dengan job runner dikerjakan agent lain; median simulasi 63 hari cukup tinggi (+10% untuk 10 saham alfabetis pertama) karena z memuat drift historis, layak dicek saat evaluasi coverage.
- Review keamanan terfokus (skill security-audit, mode guidance): query memakai bind parameter; ditambah batas portofolio 1-10, nominal > 0, skenario 1-10000 di run_backtest.

## 2026-12-07 (Bab 5 BE: simulator job, WebSocket, peluang stop)
- `POST /simulations` (201, `{job_id}`), `GET /simulations/{id}`, `/ws`, `hit_prob_1m` di `/stoploss`. Worker: thread `worker/simulation.py` (LISTEN `job_created` + polling 5 s, SKIP LOCKED, requeue `running` > 5 menit saat start dan saat idle). Hasil forward `{fan:{p5..p95}, metrics}`, sama bentuknya dengan backtest. Event `sim.done` membawa `status` done/failed.
- `/ws`: pesan subscribe MENGGANTI daftar topik; topik `sim:{job_id}` selalu di-replay walau tanpa `last_event_id`; ping `{"type":"ping"}` setelah 30 s sunyi; batas 100 koneksi, 20 topik, 2 KB per pesan, 10 pesan/menit, wajib subscribe dalam 10 s.
- Keamanan (skill security-audit tidak bisa dipanggil; SKILL.md dibaca dan diterapkan sebagai review terfokus): batas body 16 KB bisa dilewati request chunked -> `api/body_limit.py`; frame WS default 16 MB -> `--ws-max-size 4096` (compose + Dockerfile). Sisa: slot WS dan limiter global bisa dihabiskan satu penyerang; `sim_jobs`/`events` belum dibersihkan berkala.
- Diuji: venv 117 lulus, 16 skip (DB); di container dengan DB sementara `volty_test_sim` 133 lulus + uji e2e uvicorn + thread worker + client WS (5000x63x10 = 0,26 s; stoploss 18-32 ms; reconnect setelah koneksi DB diputus). DB sudah di-drop.
- Files: backend/api/{ws,body_limit,main,queries,schemas}.py, api/routers/{simulations,forecast}.py, core/z_history.py, db/session.py, worker/{simulation,main}.py, tests/{test_simulations,test_api}.py, docker-compose.yaml, backend/Dockerfile.
- Open: image api dan worker perlu di-build ulang dan container dibuat ulang; belum diuji dengan data asli, Flutter, atau lewat tunnel. Pesan error backtest (ValueError) hanya disimpan di DB, API mengirim teks generik. Peluang stop memakai close harian (bukan low intraday), mulai dari close terakhir.

## 2026-12-07 (verifikasi CORS, Bab 5, Bab 6 di data asli)
- pytest 117 lolos, 16 dilewati; image di-rebuild, api + worker dinyalakan ulang. Smoke test: headline check pertama 81 ms (preload), CORS localhost:3000 ok, `/stoploss` dengan `hit_prob_1m`, simulasi forward dan backtest (2026-06-01) `done`.
- Temuan: simulasi punya drift positif (forward 21 hari NVDA/AAPL/XOM median +5,3%) karena z tidak dikurangi rata-ratanya (sesuai PLAN 6.10), padahal PLAN §10 menyatakan drift sekitar nol. Memengaruhi fan chart, peluang rugi, VaR, hit_prob. Menunggu keputusan user.
- Open: commit/push belum; tunnel belum diuji; PRD §5 menggambar `fan` sebagai array padahal objek {p5..p95} (beri tahu FE).

## 2026-12-07 (drift simulasi dihilangkan, commit + push)
- `core/simulator.standardized_returns` mengurangi rata-rata z per saham (dipakai forward, backtest, stop-loss); PLAN 6.10 diperbarui. Forward 21 hari NVDA/AAPL/XOM: median +5,3% → +0,7%, peluang rugi 35% → 48%, VaR95 14,9% → 17,3%, `hit_prob_1m` naik.
- Angka percentile backtest yang dilaporkan sebelum perubahan ini tidak berlaku lagi; evaluasi coverage harus dijalankan dengan kode ini.
- Files: app/backend/core/simulator.py, tests/test_simulator.py, PLAN.md

## 2026-12-07 (butir 1–5: evaluasi, perbaikan kecil, tinjauan keamanan)
- Evaluasi di `experiment/app_eval/RESULTS.md`: rentang harga 80% mencakup 82–86%, 95% mencakup 94–96%; simulator terlalu lebar (p5–p95 mencakup 93–97%, p25–p75 58–70%). Ambang badge ±0,15 dipertahankan. Sentimen backfill dan Alpaca tidak sebanding.
- Perbaikan: "NUE Power" bukan Nucor (3 baris ditandai tidak relevan, 3 hari `sentiment_daily` dihitung ulang; forecast lama tidak dihitung ulang); alasan backtest gagal diteruskan (`core/errors.UserError`); event > 7 hari dan job > 30 hari dihapus di job harian; bentuk `fan` di PRD §5; fetch berita langsung saat worker start.
- Keamanan (skill security-audit, mode panduan, BUKAN audit penuh): token Finnhub pindah ke header (sebelumnya bisa masuk log saat error; belum pernah terjadi); api tidak lagi menerima key Alpaca/Finnhub/tunnel dan tidak me-mount cache HF; rate limit global `/stoploss`.
- Terbuka (risiko diterima/belum diperbaiki): container jalan sebagai root; slot WebSocket dan limit global bisa dihabiskan satu penyerang; `GET /simulations/{id}` hanya dilindungi UUID; `/docs` terbuka; port 8000 terbuka ke LAN; Flutter harus hanya membuka URL berita http(s).
- Belum di-commit.

## 2026-12-07 (hasil tester dan auditor)
- Tes `test_db_failed_job` diperbarui: pesan UserError ditampilkan (perubahan yang disengaja), bukan pesan umum.
- Antrean simulasi maks 20 (dari 100); limiter global simulasi 10/menit (dari 30); koneksi WebSocket dibatasi 30 menit.
- Belum diperbaiki (menunggu keputusan): rate limit per client_id bisa dilewati; kemungkinan solusinya login Google (client_id diganti user id terverifikasi) atau limiter per IP lewat CF-Connecting-IP; port 8000 dan deploy ditunda sampai frontend siap.
- Belum diukur: latensi /headline/check 4,3 detik pada panggilan pertama (ulangi saat worker idle).
- Auth Google bertentangan dengan PRD §2 (login di luar scope) dan perlu persetujuan sebelum diubah.

## 2026-12-07 (hasil tester dan auditor, lanjutan)
- Tes `test_db_failed_job` diperbarui: UserError ditampilkan (perubahan disengaja). Tes `test_rate_limit_per_client_and_global` disesuaikan ke limit global 10.
- Antrean simulasi maks 20 (dari 100); limit global simulasi 10/menit (dari 30); koneksi WebSocket dibatasi 30 menit.
- Belum diperbaiki (menunggu keputusan): rate limit per client_id bisa dilewati (solusi: login Google atau limit per IP lewat CF-Connecting-IP); port 8000 dan deploy ditunda sampai frontend siap; latensi /headline/check 4,3 detik perlu diukur ulang saat worker idle.
- Login Google bertentangan dengan PRD §2 (login di luar scope); perlu persetujuan sebelum diubah.

## 2026-12-07 (samakan preprocessing dan versi inference dengan training)
- `clean_text` dari `experiment/main.ipynb` dipindah ke `core/cleaning.py` dan dipakai `score_texts` (api dan worker). torch/transformers/tokenizers/dll dikunci ke versi `experiment/requirements-local.txt`.
- Skrip baru `experiment/app_eval/check_parity.py` membandingkan prediksi aplikasi dengan `preds/..._tw_test.npy`.
- Files: `backend/core/cleaning.py`, `backend/ml/sentiment.py`, `backend/requirements.txt`, `backend/tests/test_core.py`, `experiment/app_eval/check_parity.py`.
- Teruji: 121 passed, 16 skipped; clean_text identik dengan notebook pada 17.950 teks. Belum: build image Docker, dan check_parity dengan model asli (bobot tidak ada di mesin ini).
- Open: `docker compose build`, jalankan check_parity (perintah ada di docstring), cek forecast Chronos-2 masih jalan dengan transformers 5.24.1. Headline lama di database masih memakai skor tanpa clean_text (belum di-skor ulang).
