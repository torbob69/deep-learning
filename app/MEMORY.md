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

## 2026-12-07 (endpoint volatilitas historis untuk grafik)
- `GET /stocks/{ticker}/volatility?from=&to=` mengembalikan deret σ harian dari `vol_daily` (default 1 tahun, maks 10 tahun). Ditambahkan di `api/routers/read.py` dan `api/queries.py::sigma_rows`. Tes ditambahkan di `tests/test_api.py`.
- Files: app/backend/api/routers/read.py, app/backend/api/queries.py, app/backend/tests/test_api.py

## 2026-12-07 (frontend Flutter lengkap)
- Dibuat di `frontend/volty_app`: Berita Hari Ini, daftar Saham, Detail Saham (rentang, stop-loss, meter, grafik), Simulator + backtest (WebSocket + polling), Cek Headline; tema dan logo dari DESIGN.md/brand, font Inter, ikon web/Android. Langsung ke API asli (tanpa mock).
- Tanpa Riverpod/dio/go_router/fl_chart (saran ARCH 5): setState, `http`, Navigator, CustomPainter. Penamaan snake_case (lint terkait dimatikan). Paket Material = `material_ui`.
- Diverifikasi: `flutter analyze` bersih, `flutter test` 12 lulus (layout 360 dan 1280 px), web di port 3000 dengan data asli (berita, detail NVDA, simulasi forward + backtest, cek headline). Review keamanan terfokus (skill security-audit mode panduan), bukan audit penuh.
- Files: app/frontend/volty_app/**, app/MEMORY.md
- Open: APK belum di-build; tampilan HP belum dicek di perangkat asli; date picker masih berbahasa Inggris; tidak ada dark mode; `earliest_backtest` di-hardcode 2026-01-12; APK release butuh API https (`--dart-define=API_URL=`); tiap halaman berita/detail di tumpukan navigasi memegang satu koneksi WebSocket (batas server 100); deploy Vercel belum.

## 2026-12-07 (audit antislop UI, mode after)
- Audit UI Flutter: 17 temuan (7 HIGH, 3 MEDIUM, 7 LOW). Kode tidak diubah.
- Files: app/anti-slop/audit-001-2026-12-07.md, app/MEMORY.md
- Open: user memilih nomor temuan yang diperbaiki; setelah itu tulis laporan lanjutan.

## 2026-12-07 (redesign frontend: layout feed ala Stockbit, logo emiten)
- Pilihan user: layout sosial feed (Stockbit), warna violet + warna sektor (naik/turun tetap violet/abu-abu), unduh logo, font seperti slides_apple.html (Inter dengan opsz Display). Sidebar + feed + panel Trending/sektor; halaman Pasar dengan sparkline; header detail berwarna sektor; logo terbang ke detail; grafik digambar bertahap.
- 50 logo dari github.com/nvstly/icons di `assets/logos` (merek dagang pemiliknya, hanya penanda saham).
- Diverifikasi: analyze bersih, 27 tes (lebar 320/360/800/1000/1280), dicek di browser 360 px dan screenshot headless 1000/1440 px.
- Dari audit antislop 001 ikut teratasi: #2, #8, #9, #10; sebagian #3 (cincin fokus) dan #11 (sumbu sentimen). Masih terbuka: #1 (acuan harga vs close terakhir), #4, #5, #6, #7, #12-#17.
- Files: app/frontend/volty_app/{lib,assets,test,pubspec.yaml}, app/DESIGN.md, app/PRODUCT.md, app/MEMORY.md
- Open: halaman Pasar memanggil /prices 50 kali (endpoint ringkasan di backend akan lebih ringan); animasi belum dicek di perangkat asli; APK belum di-build.

## 2026-12-07 (UI bahasa Inggris)
- Seluruh teks UI, format angka (1,234.56), tanggal, dan rute (`/stocks`, `/check`) jadi bahasa Inggris. Komentar kode tetap Indonesia.
- Pesan error backend masih Indonesia, diterjemahkan di `lib/data/api.dart::english_error` (pesan tak dikenal tampil apa adanya). Lebih bersih kalau nanti diubah di backend.
- Files: app/frontend/volty_app/{lib,web,test,pubspec.yaml}, app/PRODUCT.md, app/MEMORY.md
- Open: user masih kurang suka desain redesign; menunggu arahan spesifik.

## 2026-12-07 (dashboard padat + 4 menu baru)
- Menu atas + pita harga di desktop; beranda 3 kolom (watchlist, sektor, heatmap, feed, gainers/losers/volatil/diberitakan); HP: bar bawah + "More". Halaman baru: Sectors, Movers, Watchlist (lokal, tanpa login), Learn.
- Watchlist dan Learn di luar PRD, atas permintaan user. Tanpa perubahan backend: dashboard memanggil /prices dan /stocks/{ticker} untuk 50 saham (~100 permintaan, di-cache).
- Diverifikasi: analyze bersih, 59 tes (320-1600 px), screenshot headless 1000/1440/1600 px dan uji watchlist + pita di browser lewat proxy lokal port 3100 (port 3000 dipakai flutter run user).
- Files: app/frontend/volty_app/{lib,test}, app/DESIGN.md, app/MEMORY.md
- Open: Flutter web tidak membaca prefers-reduced-motion (klaim sebelumnya salah untuk web); endpoint ringkasan pasar di backend akan mengurangi permintaan; APK dan perangkat asli belum diuji; temuan audit antislop #1 (acuan harga vs close terakhir) masih terbuka.

## 2026-12-07 (tema gelap Twitch, font Railway, 10 revisi user)
- Tema gelap ala Twitch; IBM Plex Serif (judul) + Inter, sesuai yang dibaca dari railway.com; menu teks tanpa ikon, aktif = teks ungu; sudut 4px tanpa kartu; semua progress bar/meter dihapus; foto sektor Unsplash di heatmap (`assets/sectors/SOURCES.md`); logo/wordmark dihapus; pita harga selalu berjalan kecuali dijeda.
- Banner disclaimer DIHAPUS atas permintaan user; bertentangan dengan PLAN.md §5 ("wajib tampil") dan TIMELINE Bab 1. Satu kalimat dipindah ke Learn > Limitations.
- DESIGN.md ditulis ulang mengikuti keputusan ini. `flutter_svg` dan assets/brand tidak lagi dipakai aplikasi.
- Files: app/frontend/volty_app/{lib,assets,test,pubspec.yaml}, app/DESIGN.md, app/MEMORY.md
- Open: judul tab browser, favicon, dan ikon Android masih volty; APK belum di-build; audit antislop #1 (acuan harga vs close terakhir) masih terbuka.

## 2026-12-07 (tipografi satu keluarga)
- Judul serif (IBM Plex Serif) diganti Inter karena user merasa tidak cocok; judul 700, tanpa override w800. `flutter analyze` bersih, 59 tes lolos, halaman News dicek visual.
- Files: lib/theme.dart, lib/features/*.dart, pubspec.yaml (family PlexSerif dihapus), DESIGN.md.
- Open: file IBMPlexSerif-* masih ada di assets/fonts (tidak ikut dibundel); hapus kalau sudah pasti.

## 2026-12-07 (font Google Sans Flex)
- Font aplikasi diganti Inter -> Google Sans Flex (OFL, dari google/fonts, disetujui user). Symbols.ttf (subset Inter: panah dan kappa) jadi fallback. `flutter analyze` bersih, 59 tes lolos; News (desktop, 500px) dan detail NVDA dicek visual.
- Files: lib/theme.dart, lib/main.dart, pubspec.yaml, assets/fonts/, DESIGN.md.
- Open: Inter.ttf dan IBMPlexSerif-*.ttf tidak terpakai lagi di assets/fonts (hapus sebelum commit; simpan Inter-LICENSE.txt untuk Symbols.ttf). Font baru 3,9 MB, memperberat muat pertama web.

## 2026-12-07 (semi bold)
- Semua tebal 700 diturunkan ke 600 (judul, angka besar, item terpilih). `flutter analyze` bersih, tes lolos; belum dicek visual.
- Files: lib/theme.dart, lib/main.dart, lib/features/stock_detail.dart, lib/widgets/common.dart, DESIGN.md.
- Open: sama seperti entri sebelumnya.

## 2026-12-07 (warna semantik, sudut lunak, market pulse)
- Warna makna hijau/merah/kuning (disetujui user, menggantikan aturan tanpa merah/hijau); radius 4 -> 10.
- News: grafik rata-rata 50 saham 1 bulan, histogram perubahan harga sesi terakhir, donat label headline hari ini (menggantikan angka positive/neutral/negative di feed). Tanpa perubahan backend.
- Files: lib/widgets/pulse.dart (baru), charts.dart, common.dart, market.dart, logo.dart, theme.dart, features/{news,stock_detail,simulator,headline_check,sectors}.dart, test/app_test.dart, DESIGN.md. 60 tes lolos; News (desktop, 500px) dan detail NVDA dicek visual.
- Open: simulator, check, sectors belum dicek visual dengan warna baru; di HP berita jadi jauh di bawah grafik.

## 2026-12-08 (audit tampilan "vibecoded", tanpa ubah kode)
- Delapan halaman dilihat lewat screenshot (News dari build yang sama sehari sebelumnya); temuan dilaporkan di chat, menunggu user memilih yang diperbaiki.
- Files: MEMORY.md saja.
- Open: bug peringkat "10" di Movers pecah dua baris (lib/widgets/market.dart, SizedBox width 20); sparkline berwarna sektor bertabrakan dengan hijau/merah; "Popular picks" di Watchlist bukan data nyata.

## 2026-12-08 (perbaikan audit "vibecoded", karakter ala Stockbit)
- 13 temuan + bug peringkat "10" dikerjakan: tabel saham berkolom, cashtag di stream, satu panel Movers bertab, heatmap warna tanpa foto, tanpa warna sektor/pil, isian berlabel di atas, Learn tanpa ikon, subtitle pengisi dan "Popular picks" dibuang, angka besar diperkecil. Ungu dan judul tab "volty" dipertahankan (pilihan user).
- Files: lib/{theme.dart,features/*,widgets/*}, test/app_test.dart, pubspec.yaml, DESIGN.md. 60 tes lolos; semua halaman dicek visual.
- Open: assets/sectors/, Inter.ttf, IBMPlexSerif-* tidak terpakai (hapus sebelum commit); hasil simulasi dan hasil Check belum dicek visual; backup lib di scratchpad (lib_before_stockbit).

## 2026-12-08 (gaya komponen dan logo lingkaran)
- Logo emiten jadi lingkaran. Isian bergaris tipis, form maks 720px, kotak cari berikon, heatmap satu blok bergaris 1px, tanpa kotak berita utama, tanpa arsiran grafik/sparkline, batang histogram siku, tanpa riak Material, menu/dialog/tooltip diberi tema.
- Files: lib/{theme.dart,main.dart,features/{news,simulator}.dart,widgets/*}, DESIGN.md. 60 tes lolos; News, Markets, Simulator dicek visual.
- Open: dropdown terbuka, dialog, dan tooltip belum dicek visual; aset tak terpakai masih ada; belum commit.

## 2026-12-08 (Price changes dan Headline mood)
- Histogram memakai hijau/merah redup dengan garis nol; Headline mood jadi tabel (label, jumlah, porsi), donat dihapus.
- Files: lib/widgets/pulse.dart, lib/theme.dart, DESIGN.md. 60 tes lolos; News dicek visual (desktop dan 500px).
- Open: sama seperti entri sebelumnya; belum commit.

## 2026-12-08 (tren sentimen 30 hari, heatmap violet)
- News: histogram Price changes dan tabel Headline mood dihapus; ditambah garis sentimen rata-rata 50 saham 30 hari (50 permintaan tambahan, di-cache). Heatmap sektor violet (positif) / violet tua (negatif).
- Files: lib/widgets/{pulse,market}.dart, lib/data/api.dart, lib/theme.dart, lib/features/{news,sectors}.dart, test/app_test.dart, DESIGN.md. 60 tes lolos; News desktop dicek visual.
- Open: News kini ~150 permintaan saat dibuka (butuh endpoint ringkasan kalau lambat); lebar HP belum dicek ulang; belum commit.

## 2026-12-08 (grafik sentimen hijau/merah)
- Garis "News sentiment, 30 days" hijau di atas nol, merah di bawah, dengan garis nol. Heatmap sektor tetap violet.
- Files: lib/widgets/{charts,pulse}.dart, DESIGN.md. 60 tes lolos; dicek visual.
- Open: sama seperti entri sebelumnya; belum commit.

## 2026-12-08 (perbandingan palet teks)
- User belum puas dengan warna teks (hijau/merah terasa "vibecoded", violet kurang jenuh). Dibuat gambar perbandingan: A teal/merah TradingView, B hijau/merah bursa, C violet pekat/jingga. Kode aplikasi belum diubah.
- Files: MEMORY.md saja (gambar di scratchpad).
- Open: menunggu user memilih A/B/C.

## 2026-12-08 (palet A diterapkan)
- Naik teal #26A69A, turun merah #EF5350, violet teks #A970FF. Warna hanya pada perubahan harga, grafik, dan panah sentimen; skor, label, cashtag, volatilitas, stop-loss, dan metrik risiko putih.
- Files: lib/theme.dart, lib/widgets/{common,pulse}.dart, lib/features/{news,sectors,simulator,stock_detail,headline_check}.dart, DESIGN.md. 60 tes lolos; News dan detail NVDA dicek visual.
- Open: hasil simulasi dan hasil Check belum dicek visual; aset tak terpakai masih ada; belum commit.

## 2026-12-08 (animasi)
- Kilau tiap 4 detik pada petak sektor berskor positif; isi memudar masuk, transisi warna tab, garis pilihan heatmap, bintang watchlist. Tombol jeda pita harga kini menjeda semua gerak berulang.
- Koreksi: Flutter web MEMBACA prefers-reduced-motion (disableAnimations); catatan lama yang menyebut sebaliknya salah. Animasi baru dan grafik mati kalau pengguna mematikan efek animasi; pita harga tetap jalan.
- Files: lib/widgets/motion.dart (baru), market.dart, common.dart, test/app_test.dart, DESIGN.md. 61 tes lolos; kilau dicek lewat screenshot.
- Open: kelancaran di HP asli belum diuji; belum commit.

## 2026-12-08 (pita harga saat pindah halaman)
- Harga tidak diambil ulang saat navigasi (sudah di-cache); yang terjadi pita baru sempat "Loading prices…". Kini data terakhir dipakai sebagai initialData; ada tes regresinya. 62 tes lolos.
- Files: lib/widgets/market.dart, test/app_test.dart.
- Open: kelancaran di mode release belum diukur; halaman daftar membangun semua baris sekaligus (pakai ListView.builder kalau masih lag); belum commit.

## 2026-12-08 (skala tipografi)
- Lima ukuran huruf (13/15/17/22/28) dengan peran tetap di semua halaman; header tabel dan istilah Learn dibedakan dari isinya.
- Files: lib/{theme,main}.dart, lib/widgets/{common,market,pulse,search,logo}.dart, lib/features/*.dart (kecuali sectors.dart), DESIGN.md. 64 tes lolos, analyze bersih.
- Open: belum dicek visual; belum commit.

## 2026-12-08 (sidebar, pencarian global, ungu iris, tombol, layout, typeset, 3D)
- Web: sidebar teks + pencarian di kiri atas (halaman, saham, berita hari ini) dengan saran bergaya kaca; ungu #5E4B9E / #B4A2E8; tombol solid ramping. 4 subagent Sonnet merapikan layout Movers/Watchlist/Simulator/Learn, 1 subagent typeset semua halaman.
- Simulator: adegan three.js r128 (web/office3d, MIT, diunduh dari cdnjs dengan persetujuan user) di iframe; progres dari postMessage. pubspec: `web` jadi dependency langsung.
- Files: lib/{main,theme}.dart, lib/features/*, lib/widgets/{search,office3d*,common,market}.dart, web/office3d/*, test/app_test.dart, DESIGN.md. analyze bersih, 64 tes lolos; Simulator (dijalankan sampai hasil), Movers, Watchlist, Learn, pencarian dicek di Chrome.
- Open: pertanyaan subagent belum dijawab (tab Movers; metrik median dobel). Lebar HP, News/Markets/Sectors/Check/detail setelah typeset, dan dialog di atas iframe belum dicek visual. Belum commit.

## 2026-12-08 (jeda animasi bot)
- Di web, hasil simulasi ditahan 3 detik setelah job selesai supaya animasi bot terlihat (tidak ditahan saat error atau reduced motion).
- Files: lib/features/simulator.dart, web/office3d/office.js.
- Open: sama seperti entri sebelumnya.

## 2026-12-08 (hasil di layar 3D)
- Hasil simulasi digambar di layar dinding adegan 3D dan kamera meluncur ke layar; klik untuk keluar, klik layar untuk masuk lagi. Hasil teks di bawah adegan tetap ada.
- Files: web/office3d/office.js, lib/widgets/office3d*.dart, lib/features/simulator.dart. 64 tes lolos; dicek di Chrome sampai hasil.
- Open: user minta font seperti railway.com/dashboard (butuh sesi login; tunggu izin).

## 2026-12-08 (hasil penuh di layar 3D, font Railway)
- Di web lebar, seluruh hasil (metrik, kipas skenario, backtest, kontribusi risiko) hanya ada di layar dinding 3D; panel teks tampil sebagai cadangan kalau 3D tidak jalan atau layar sempit. Ringkasan untuk pembaca layar lewat Semantics.
- Font aplikasi dan adegan 3D -> Inter (dicek di railway.com/dashboard dengan izin user: hanya Inter, h1 28/400).
- Files: web/office3d/*, lib/features/simulator.dart, lib/widgets/{office3d*,common}.dart, lib/theme.dart, pubspec.yaml, DESIGN.md. 64 tes lolos; simulasi dicek di Chrome.
- Open: GoogleSansFlex.ttf, Symbols.ttf, IBMPlexSerif-*, assets/sectors tidak terpakai (hapus sebelum commit); backtest di layar 3D dan 10 saham belum dicek visual; belum commit.

## 2026-12-08 (News dua kolom, tipografi, ikon + logo sidebar, bersih-bersih)
- News jadi dua kolom (stream berita kiri; pasar, sentimen, sektor, dan panel Stocks bertab kanan). Tracking Inter mengikuti ukuran; bobot 600 judul, 500 label/angka kecil, 400 isi.
- Sidebar: logo mark (tanpa nama, digambar dari brand/volty-mark.svg, ungu iris) dan ikon Phosphor (diunduh dengan persetujuan user).
- Dihapus (disetujui user): GoogleSansFlex, IBMPlexSerif, Symbols.ttf, assets/sectors. Tab Movers disetujui user.
- Files: lib/{main,theme}.dart, lib/features/{news,stock_detail}.dart, lib/widgets/{brand,common,market}.dart, assets/fonts, pubspec.yaml, DESIGN.md. 64 tes lolos; News dan Markets dicek visual.
- Open: lebar HP belum dicek; favicon/ikon Android masih lama; assets/brand tidak dipakai; belum commit.

## 2026-12-08 (shell ala Railway)
- Sidebar lebih gelap (#070708) tanpa garis; area utama jadi panel bersudut 14px dengan garis 1px, berjarak 8px.
- Files: lib/{main,theme}.dart, DESIGN.md. 64 tes lolos; News dicek visual.
- Open: sama seperti entri sebelumnya; belum commit.

## 2026-12-08 (News lebih ringkas, warna panel)
- Item berita jadi dua baris (ticker, waktu, sentimen + tombol bendera; lalu judul lebih besar). Nama perusahaan, sumber, dan skor pindah ke tooltip. Subtitle dan nilai grafik diringkas.
- Panel utama web sewarna sidebar (#070708).
- Files: lib/widgets/{common,pulse,charts,market}.dart, lib/features/news.dart, lib/data/format.dart, lib/main.dart, DESIGN.md. 64 tes lolos; News dicek visual.
- Open: tooltip tidak tersedia tanpa hover (HP: tekan lama); belum commit.

## 2026-12-08 (violet lebih terang, penanda pilihan heatmap)
- Violet -> #6E56CF / #BAA7FF (aplikasi, logo, adegan 3D). Petak sektor terpilih: yang lain diredupkan 58%, tanpa garis tepi.
- Files: lib/theme.dart, lib/widgets/market.dart, web/office3d/office.js, DESIGN.md. 64 tes lolos; Sectors dicek visual (pada 42%).
- Open: belum commit.

## 2026-12-08 (commit dan push)

- Frontend, dokumen, perubahan backend, dan penghapusan frontend/README.md di-commit lalu di-push ke origin/torbob atas permintaan pengguna, tanpa co-author.
- Tidak ikut: app/anti-slop/ dan experiment/app_labels/alpaca_classification_report.txt.

## 2026-12-08 (DESIGN.md diperbarui)

- DESIGN.md ditulis ulang sesuai kondisi aplikasi, ditambah daftar hal yang tidak disukai pengguna (bagian 9).
- File: DESIGN.md, MEMORY.md. Di-commit dan di-push ke origin/torbob atas permintaan pengguna, tanpa co-author.

## 2026-12-08 (Simulator: order diisi di dalam adegan 3D)

- Isian portofolio pindah ke monitor pengguna di adegan 3D; robot jadi pegawai kantor; layar mereka memakai harga penutupan asli; klik pegawai melihat layarnya; tekstur dicicil supaya mulus.
- File: web/office3d/{index.html, office.js, desk.js}, lib/features/simulator.dart, lib/widgets/{office3d_web, office3d_stub, search}.dart, test/app_test.dart, DESIGN.md.
- Di-commit dan di-push ke origin/torbob atas permintaan pengguna, tanpa co-author. Terbuka: portofolio 10 saham dan saran pencarian di atas iframe belum dicek di browser.

## 2026-12-08 (docker-compose: frontend)
- Menjelaskan kenapa tidak ada container frontend: Flutter web di Vercel, APK dibagikan langsung; container `web` (nginx) hanya untuk skenario tanpa domain (quick tunnel). Tidak ada file diubah.
- Open (ditunda user): service `web` cadangan dengan profile; port api `"8000:8000"` → `"127.0.0.1:8000:8000"`; `cloudflared` tambah `depends_on: api`.

## 2026-12-08 (Simulator: layar hasil diputar hari demi hari)

- Layar dinding memutar rentang skenario, bisa digeser/panah, ada Replay; tekstur dinding 80% supaya mulus; batas tunggu adegan 3D 8 s -> 25 s (muat pertama sempat jatuh ke form cadangan).
- File: web/office3d/{result.js, office.js, index.html}, lib/features/simulator.dart, DESIGN.md.
- Terbuka: belum di-commit; reduced motion untuk layar baru belum dilihat di browser.

## 2026-12-08 (Simulator di HP, Android, iOS)

- Adegan punya versi tegak untuk HP; Android memuatnya lewat WebView (webview_flutter, server aset 127.0.0.1); iOS mode datar tanpa 3D.
- File: web/office3d/{bridge, flat, office, desk, result}.js + index.html, lib/widgets/office3d{,_base,_native,_web}.dart (stub dihapus), simulator.dart, pubspec.yaml, AndroidManifest.xml + network_security_config.xml, ios Info.plist, test, DESIGN.md.
- Terbuka: Android dan iOS belum pernah dijalankan di perangkat/emulator; keyboard HP belum diuji; APK perlu --dart-define=API_URL ke alamat backend yang bisa dijangkau HP; belum di-commit.

## 2026-12-08 (News: filter sektor di atas, grafik area, ticker kaca, chip sentimen)

- Peta sektor ringkas dipindah ke atas sebagai filter; grafik pasar dan sentimen bergaya area bercahaya; pita harga kaca buram di semua halaman; label sentimen jadi chip berisi skor.
- File: lib/features/news.dart, lib/widgets/{market, common, charts, pulse}.dart, lib/main.dart, DESIGN.md.
- Terbuka: belum di-commit; build APK dari tugas sebelumnya belum menghasilkan file.

## 2026-12-08 (News: judul berwarna sentimen)

- Judul berita dan skor mentahnya diwarnai sesuai sentimen; kata sentimen, panah, dan chip dihapus dari daftar berita.
- File: lib/widgets/common.dart, DESIGN.md.
- Terbuka: belum di-commit.

## 2026-12-08 (perbaikan 16 temuan tampilan)

- Chip sentimen jadi skor polos; pendar dan kilau dihapus; sumbu grafik angka bulat; sparkline netral; satu kotak cari di Markets; bintang di Most covered; penjelasan harga acuan dan batas stop-loss; Learn, Check, Movers, Sectors dirapikan.
- File: lib/widgets/{common, charts, market, motion}.dart, lib/features/{stocks, stock_detail, sectors, movers, watchlist, learn, headline_check}.dart, test/app_test.dart, DESIGN.md.
- Terbuka: harga acuan stop-loss/rentang berasal dari backend (close sebelum forecast; peluang kena juga dari harga itu), perlu diputuskan di backend; belum di-commit.

## 2026-12-08 (harga acuan rentang dan stop-loss = close terakhir)

- p0 rentang, default entry_price stop-loss, dan harga awal peluang tersentuh kini close terakhir di database (sama dengan header saham); respons /range dan /stoploss punya field baru p0_day. Forecast, kappa, kumpulan z, simulator, backtest, evaluasi tidak diubah. pytest: 125 lolos, 16 dilewati (DB).
- File: backend/api/routers/forecast.py, backend/api/queries.py (close_before dihapus), backend/tests/{test_api, test_simulations}.py, PRD.md, PLAN.md, ERD.md.
- Terbuka: menggantikan keputusan lama PLAN 6.8 (P0 = close sebelum forecast), user boleh membatalkan; coverage di Learn/PLAN diukur dengan P0 lama; kalau close lebih baru dari as_of_day, sigma h=1.. tidak digeser; frontend (teks 'close before the forecast', jangkar grafik, pakai p0_day) dan DESIGN.md baris Copy belum disesuaikan; server perlu di-rebuild/restart; belum di-commit.

## 2026-12-08 (angka besar tidak tebal; frontend memakai p0_day)

- Angka 17px ke atas jadi regular; rentang dan stop-loss di frontend berangkat dari p0_day; Learn menjelaskan cara klaim cakupan diukur.
- File: lib/theme.dart, lib/widgets/common.dart, lib/features/{stock_detail, learn}.dart, web/office3d/{result.js, index.html}, DESIGN.md.
- Terbuka: API harus di-restart; cakupan rentang belum diukur untuk p0 = close terbaru; belum di-commit.

## 2026-12-08 (merah digelapkan)

- loss #EF5350 -> #C95552 di aplikasi dan adegan 3D; teks negatif tidak lagi diterangkan.
- Terbuka: rekomendasi hybrid harga acuan menunggu keputusan; belum di-commit.

## 2026-12-08 (harga acuan hybrid)

- /range kembali ke close sebelum as_of_day (mengirim p0_day); /stoploss tetap close terbaru; layar memperingatkan kalau ada harga lebih baru.
- File: backend/api/{queries.py, routers/forecast.py}, tests/test_api.py, PRD.md, PLAN.md, ERD.md, stock_detail.dart, app_test.dart, DESIGN.md.
- Terbuka: API perlu `docker compose up -d --build api`; belum di-commit.

## 2026-12-08 (merah anggur)

- loss #C95552 -> #C0556C (aplikasi dan adegan 3D).
- Terbuka: belum di-commit.

## 2026-12-08 (warna naik/turun opsi E)

- Pengguna memilih pasangan Binance: loss #F6465D, gain #0ECB81 (aplikasi dan adegan 3D).
- Terbuka: belum di-commit.

## 2026-12-08 (commit terpisah dan push)

- Backend, frontend, dokumen, dan laporan evaluasi label di-commit terpisah lalu di-push ke origin/torbob atas permintaan pengguna, tanpa co-author.
- Tidak ikut: app/anti-slop/. Terbuka: API perlu `docker compose up -d --build api`.

## 2026-12-08 (lima perbaikan: 3D, halaman saham, grafik, Check, garis)

- Sub-agent Sonnet: adegan 3D diperhalus; halaman saham jadi tab + grafik candlestick; popup berita per hari; /news/today menerima `day`; Check didesain ulang. Garis horizontal dihapus di semua halaman.
- File: web/office3d/{office, result}.js + index.html, lib/widgets/{price_chart, day_news}.dart (baru), charts, pulse, common, market, lib/features/*, data/api.dart, main.dart, tes, backend read.py + test_api.py, PRD.md, DESIGN.md.
- Terbuka: API perlu `docker compose up -d --build api`; adegan 3D di aplikasi terukur median 30 ms per frame (dulu 17), penyebab belum diketahui; popup berita belum dilihat dengan data asli; belum di-commit.

## 2026-12-08 (filter berita, warna sektor, Check; 3D tertunda)

- News: filter sentimen dan urut skor. Petak sektor hijau/merah diredam (#1E5645/#7C3440), ungu saat dipilih. Check: tanpa placeholder dan slot kosong.
- Terbuka: tiket order tanpa fade dan aktivitas bot (agen 3D gagal karena batas pemakaian); ketebalan teks menunggu pilihan dari scratchpad; DESIGN.md/PRODUCT.md belum diperbarui; belum di-commit.

## 2026-12-08 (ketebalan C, dokumen diperbarui, agen 3D dilanjutkan)

- Judul 450, judul bagian/label 500, headline biasa 400, tidak ada 600. DESIGN.md dan PRODUCT.md disesuaikan (petak sektor hijau/merah, Check, filter News).
- File: lib/theme.dart, widgets/common.dart, features/headline_check.dart, main.dart, web/office3d/{index.html, result.js}, DESIGN.md, PRODUCT.md.
- Terbuka: tiket order tanpa fade dan aktivitas bot sedang dikerjakan sub-agent; belum di-commit.

## 2026-12-08 (keterangan petak sektor dihapus)

- Teks "tap to filter · green positive..." di News dihapus. File: lib/features/news.dart. Belum di-commit.

## 2026-12-08 (bot beraktivitas saat menganggur, tiket tanpa fade)

- Sub-agent Sonnet: tiket order tanpa transisi dan tanpa salinan ganda; bot punya aktivitas acak sendiri-sendiri, termasuk berjalan dan mengobrol.
- File: web/office3d/{office.js, index.html}, DESIGN.md.
- Terbuka: belum dilihat di GPU/HP asli; satu senggolan lengan sesaat masih ada; belum di-commit.

## 2026-12-08 (Check: jeda anti-spam)

- Penilaian headline berjeda minimum 1,5 s dengan animasi kata, lalu jeda 3 s sebelum boleh kirim lagi (tombol, pintasan, contoh).
- File: lib/features/headline_check.dart, test/check_test.dart.
- Terbuka: belum di-commit.

## 2026-12-08 (saran fitur tambahan)
- Memberi daftar saran fitur gaya aplikasi saham (kalender earnings, status bursa WIB, compare, portofolio lokal, 52 minggu, korelasi, track record rentang, konversi rupiah); belum ada yang diputuskan.
- Files changed: MEMORY.md
- Open: user pilih fitur; yang menyentuh "di luar scope" PRD (rupiah, akurasi) perlu persetujuan sebelum PRD diubah.

## 2026-12-08 (commit terpisah dan push, putaran kedua)

- Backend, frontend, dan dokumen di-commit terpisah lalu di-push ke origin/torbob atas permintaan pengguna, tanpa co-author.
- Tidak ikut: app/anti-slop/. Terbuka: API perlu `docker compose up -d --build api`.

## 2026-12-08 (fitur Compare saham)

- Tombol Compare di halaman saham: sampai 3 pembanding, grafik perubahan persen dan tabel.
- File: lib/widgets/compare.dart (baru), lib/features/stock_detail.dart, lib/theme.dart, test/app_test.dart, DESIGN.md.
- Terbuka: belum dilihat di browser; fitur belum ada di PRD.md; belum di-commit.

## 2026-12-08 (Compare: sentimen dan volatilitas)

- Mode perbandingan menambah grafik sentimen 30 hari dan volatilitas harian per saham.
- File: lib/widgets/compare.dart, lib/features/stock_detail.dart, test/app_test.dart, DESIGN.md.
- Terbuka: belum dilihat di browser; belum di-commit.

## 2026-12-08 (Compare: satu panel)

- Saat membandingkan, panel bertab disembunyikan; tampilan perbandingan selebar halaman.
- File: lib/features/stock_detail.dart, test/app_test.dart, DESIGN.md. Belum di-commit.

## 2026-12-08 (News: judul sektor tidak bergeser)

- Judul dan tombol "show all" disamakan tingginya. File: lib/features/news.dart, test/app_test.dart. Belum di-commit.

## 2026-12-08 (tampilan HP: tanpa bar atas, bar bawah ikon)

- Bar atas dihapus di HP; tombol cari di samping judul; bar bawah hanya ikon.
- File: lib/main.dart, lib/widgets/common.dart, lib/features/{stock_detail, simulator}.dart, test/app_test.dart, DESIGN.md.
- Terbuka: belum dilihat di browser/HP; belum di-commit.

## 2026-12-08 (HP: ikon cari disembunyikan saat mencari)

- File: lib/main.dart, test/app_test.dart. Belum di-commit.

## 2026-12-08 (News: menu urutan berefek kaca)

- Menu urutan jadi kaca buram; pilihannya Latest, Ascending, Descending.
- File: lib/features/news.dart, test/news_test.dart, DESIGN.md. Belum di-commit.

## 2026-12-08 (HP: tombol kembali di atas nama saham)

- File: lib/features/stock_detail.dart, test/app_test.dart, DESIGN.md. Belum di-commit.

## 2026-12-08 (News: baris status tinggal waktu pembaruan)

- "All sectors · N headlines" dihapus; tinggal "Updated ...".
- File: lib/features/news.dart, test/news_test.dart. Belum di-commit.

## 2026-12-08 (detail saham: panel ditukar)

- Grafik di kiri, panel bertab di kanan.
- File: lib/features/stock_detail.dart, test/app_test.dart, DESIGN.md. Belum di-commit.

## 2026-12-08 (push putaran ketiga)

- Frontend dan dokumen di-commit terpisah lalu di-push ke origin/torbob atas permintaan pengguna, tanpa co-author. Tidak ikut: app/anti-slop/.

## 2026-12-08 (bintang watchlist kuning)

- File: lib/theme.dart, lib/widgets/market.dart, DESIGN.md. Belum di-commit.

## 2026-12-08 (popup berita harian berefek kaca)

- File: lib/widgets/day_news.dart, DESIGN.md. Belum di-commit.

## 2026-12-08 (bar bawah HP: blur bertingkat)

- Bar bawah tanpa latar pekat; blur menguat ke bawah dengan tepi atas memudar; isi menggulir di belakangnya.
- File: lib/main.dart, DESIGN.md.
- Terbuka: belum dilihat di browser/HP; kinerja blur di HP belum diukur; belum di-commit.

## 2026-12-08 (blur bertingkat sungguhan di bar HP; skeleton loading)

- Bar bawah HP memakai progressive blur (web: CSS backdrop-filter + mask; app: lapisan tipis). Semua spinner dan teks "Loading" diganti kerangka.
- File: lib/widgets/{progressive_blur*, skeleton}.dart (baru), main.dart, common, market, pulse, compare, day_news, features/*, web/office3d/index.html, tes, DESIGN.md.
- Terbuka: blur di Android/iOS dan HP asli belum dilihat; belum di-commit.

## 2026-12-08 (push putaran keempat)

- Frontend dan dokumen di-commit terpisah lalu di-push ke origin/torbob atas permintaan pengguna, tanpa co-author. Tidak ikut: app/anti-slop/.

## 2026-12-08 (laci More berefek kaca)

- File: lib/main.dart, DESIGN.md. Belum di-commit.

## 2026-12-08 (Simulator HP memenuhi layar)

- Adegan selebar dan setinggi sisa layar; bar bawah pekat khusus halaman ini.
- File: lib/main.dart, lib/features/simulator.dart, DESIGN.md.
- Terbuka: belum dilihat di browser/HP; belum di-commit.

## 2026-12-08 (kaca More diperjelas; bar Simulator ikut blur)

- Laci More lebih tembus; adegan Simulator diteruskan ke belakang bar dengan inset supaya monitor tidak tertutup.
- File: lib/main.dart, features/simulator.dart, widgets/office3d_{base,web,native}.dart, web/office3d/{office, flat}.js, DESIGN.md.
- Terbuka: Android/iOS dan HP asli belum dilihat; belum di-commit.

## 2026-12-08 (kaca menu/popup tidak buram di web)

- Penyebab: BackdropFilter Flutter web tidak memburamkan isi di bawah elemen HTML. Laci More, menu urutan, dan popup berita memakai GlassBlur (CSS di web).
- File: lib/widgets/progressive_blur_{web,native}.dart, main.dart, features/news.dart, widgets/day_news.dart.
- Terbuka: belum di-commit.

## 2026-12-08 (laci More kembali berlatar biasa)

- Pengguna tidak suka efek kaca; laci More kembali ke bottom sheet bawaan berwarna surface.
- File: lib/main.dart, DESIGN.md.
- Terbuka: kaca di menu urutan, popup berita, pita harga, dan pencarian masih ada; belum di-commit.

## 2026-12-08 (dropdown kembali berlatar biasa)

- Menu urutan News dan saran pencarian tanpa efek kaca.
- File: lib/features/news.dart, lib/widgets/search.dart, DESIGN.md.
- Terbuka: kaca masih di pita harga, popup berita, dan bar bawah HP; belum di-commit.

## 2026-12-08 (push putaran kelima)

- Frontend dan dokumen di-commit terpisah lalu di-push ke origin/torbob atas permintaan pengguna, tanpa co-author. Tidak ikut: app/anti-slop/.

## 2026-12-08: Analisa "Updated 18:18" vs berita terbaru 10:02
- Bukan bug tampilan: `updated_at` = `finished_at` fetch_news sukses terakhir, bukan waktu berita terbaru. Cek langsung ke Alpaca (50 ticker): tidak ada artikel setelah 10:02 WIB.
- Files changed: hanya `MEMORY.md`.
- Open: usul ganti label jadi "Checked ..." (belum dikerjakan); Finnhub belum dicek, dan fallback hanya jalan saat Alpaca error, bukan saat hasilnya kosong.
- Cek lanjutan: jendela 10:03–18:20 WIB hanya berisi 0–1 artikel per hari pada 23 Nov–8 Des, jadi jeda ini pola normal. Finnhub punya berita lebih baru (Yahoo, SeekingAlpha, ChartMill), tetapi bukan Benzinga sehingga dibuang `fetch_finnhub_window`.
- Bug backend ditemukan: `headlines.url unique` + `on conflict do nothing` membuang artikel berbeda yang berbagi URL (5 dari 73 dalam 48 jam). Mengoreksi klaim "tidak ada yang terlewat". Bukan penyebab jeda: artikel terlewat terbaru juga 10:02. Belum diperbaiki.

## 2026-12-08: Perbaikan artikel hilang karena URL kembar
- Migration `0002` menghapus unique pada `headlines.url`; tes regresi ditambahkan (143 tes backend lolos di Postgres sementara); dokumen disesuaikan.
- Files changed: `backend/db/versions/0002_headline_url_not_unique.py`, `backend/tests/test_pipeline.py`, `ARCHITECTURE.md`, `ERD.md`, `PLAN.md`, `PRD.md`.
- Open: migration BELUM diterapkan ke DB live (akan jalan saat container api di-rebuild; backup dulu). Setelah itu tarik ulang berita (`python -m worker.news alpaca <start>`) dan hitung ulang `sentiment_daily` yang terdampak.
- 18:46 WIB (diizinkan pemilik): backup `backups/volty_20261208_184609.dump`, migration 0002 diterapkan, tarik ulang sejak 2026-12-06T11:00 UTC (5 artikel pulih), `sentiment_daily` 7 Des dihitung ulang (AMZN 0.21/n=5 menjadi 0.14/n=7). 16 berita baru terbit 18:31–18:32 WIB, jadi jeda 10:02–18:31 berasal dari sumber. Open item di atas selesai, kecuali riwayat sebelum 6 Des.

## 2026-12-08: Judul Simulator tidak sejajar di HP
- Jarak atas mode immersive disamakan dengan halaman lain (`ticker_height + 16`); tinggi adegan ikut disesuaikan (110 menjadi 118).
- Files changed: `lib/main.dart`, `lib/features/simulator.dart`, `test/app_test.dart` (103 tes lolos, analyze bersih).
- Open: belum dicek visual di browser/HP asli; belum di-commit.

## 2026-12-08: Teks menu aktif di sidebar desktop jadi putih
- Teks item aktif sidebar `Colors.white` (ikon tetap ungu). Halaman pembanding warna ungu dibuat di scratchpad; menunggu pilihan pemilik.
- Files changed: `lib/main.dart` (103 tes lolos).
- Open: terapkan ungu pilihan ke `lib/theme.dart`, `web/office3d/*`, `DESIGN.md`; belum di-commit.

## 2026-12-08: Ungu diganti ke opsi "Iris gelap"
- #6E56CF/#BAA7FF/#291F43 menjadi #5E35B1/#9D7BEA/#201540 (tema, adegan 3D, DESIGN.md).
- Files changed: `lib/theme.dart`, `web/office3d/{index.html,office.js,result.js}`, `DESIGN.md` (103 tes lolos, analyze bersih).
- Open: favicon, ikon PWA, dan SVG di `brand/` masih ungu lama yang berbeda; belum dicek visual; belum di-commit.

## 2026-12-08: Usulan animasi (/impeccable animate)
- Hanya audit dari kode; usul: berita baru dari WebSocket masuk dengan fade, filter sektor tanpa kedip skeleton, durasi grafik dan transisi detail dipendekkan, contoh headline hormati reduced motion.
- Files changed: hanya `MEMORY.md`.
- Open: menunggu pilihan pemilik.

## 2026-12-08: Animasi logo terbang dihapus
- `Hero` pada logo (daftar Markets ke detail saham) dihapus atas permintaan pemilik; halaman detail tetap memudar masuk.
- Files changed: `lib/features/{stocks,stock_detail}.dart`, `lib/main.dart`, `DESIGN.md`.
- Open: belum di-commit.

## 2026-12-08: Peta sektor berukuran sesuai skor dan berkilau
- Luas petak mengikuti |skor| (dasar 0,35), urut dari terkuat, tinggi total tetap; berlaku di News dan Sectors. Petak hijau berkilau tiap 3,6 detik; diam saat reduced motion atau ticker dijeda.
- Files changed: `lib/widgets/market.dart`, `test/app_test.dart`, `DESIGN.md`.
- Open: belum dicek visual; belum di-commit.
- Fade saat membuka/keluar halaman saham dihapus (`lib/main.dart`, `DESIGN.md`). Tinggi baris peta sektor sekarang murni sebanding bobot (dasar 0,5) supaya luas tidak terbalik.
- Peta sektor jadi treemap (belah dua berdasarkan bobot); tinggi blok News 200 px (HP 250), dasar bobot 0,25, Sectors 4 x row_height.

## 2026-12-09 (PLAN §13 Suggested features)
- Menambah PLAN.md §13: Akun Demo (paper trading) via Alpaca Market Data WebSocket (IEX, minute bars 50 saham), order di luar jam bursa antre dan terisi di harga open sesi berikutnya; plus daftar usulan lain (earnings, status bursa WIB, compare harga+sentimen+volatilitas, dll.).
- Files changed: PLAN.md, MEMORY.md
- Open: belum dipindah ke PRD.md/TIMELINE.md/ARCHITECTURE.md (tabel `live_quotes`, `GET /quotes`, kanal `quotes`); disclaimer PLAN perlu diubah kalau Akun Demo jadi dikerjakan.

## 2026-12-09: Tahap 1 harga live (worker)
- Migrasi `0003` (`prices_intraday`), job `fetch_prices` (scheduler sendiri, 5 menit, gerbang kalender NYSE + poll 16:05, upsert menimpa, event `price.updated`), purge, `last_price_update` di `/health`. Jalur harian tidak diubah.
- Files changed: `backend/db/versions/0003_prices_intraday.py`, `backend/worker/{live_prices,calendar,main,daily,news_sources}.py`, `backend/api/{queries,main}.py`, `backend/tests/{test_live_prices,test_api}.py`, `ARCHITECTURE.md`, `ERD.md`, `PRD.md` (145 tes lolos di Postgres sementara).
- Open: belum diterapkan ke DB/container live (butuh backup, rebuild api untuk migrasi, rebuild worker); belum dicoba ke Alpaca asli (cek akses `feed=iex`); belum di-commit. Tahap 2 menunggu persetujuan.

## 2026-12-09: Tahap 1 diterapkan ke live + Tahap 2 (event dan endpoint)
- Live: backup `backups/volty_20261209_210723.dump`, migrasi 0003 diterapkan (rebuild api), worker di-rebuild; api di-rebuild lagi untuk Tahap 2. Worker di-rebuild lagi untuk perbaikan filter sesi reguler.
- Tahap 2: topik/event `price` di ws (tanpa replay), `GET /stocks/live-prices`, `GET /stocks/{ticker}/intraday`, field `live` di `GET /stocks/{ticker}` (`price` tidak berubah), `/stoploss` memakai harga live segar (`price_source`, `fallback_reason`), limiter global `live_global`/`intraday_global`.
- Bug Tahap 1 ditemukan lewat data nyata: Alpaca mengembalikan bar pre-market/after-hours (bar 16:00 NY ada); kini `regular_session_only` membuangnya.
- Verifikasi data nyata (sesi 8 Des, NVDA/AAPL/XOM/CAT): IEX tidak membuat bar untuk interval tanpa transaksi (CAT 77 dari 79 bar SIP); volume IEX hanya 2-6% dari SIP; selisih high maks 0,2-0,5%, low maks 0,13-0,16%. Range h=1 NVDA: as_of_day = 2026-12-09, p0_day = 2026-12-08 (benar).
- Files changed: `backend/api/{ws,main,queries,ratelimit}.py`, `backend/api/routers/{live,read,forecast}.py`, `backend/worker/{calendar,live_prices}.py`, `backend/tests/{test_live_api,test_live_prices,test_api,test_simulations}.py`, `ARCHITECTURE.md`, `PRD.md` (155 tes lolos di Postgres sementara).
- Open: poll nyata pertama belum diamati (bursa buka 21:30 WIB); syarat penggunaan data Alpaca untuk menampilkan harga di API publik belum dicek; belum di-commit; Tahap 3 menunggu persetujuan.
- Update 21:36 WIB: poll nyata pertama terverifikasi (11.546 bar 4-8 Des untuk 50 ticker saja sesi reguler, lalu bar 09:30 NY hari ini; `/stocks/live-prices` stale=false, prev_close = close harian 8 Des, `prices_daily` tidak berubah). Item "poll nyata belum diamati" selesai.
- Catatan: halaman Today kosong setelah 21:00 WIB karena batas hari sentimen 09:00 NY (bukan bug); menunggu pilihan pemilik (label / fallback backend / tab).

## 2026-12-09: Tahap 3 (Flutter harga live)
- Satu koneksi WebSocket bersama dengan topik gabungan per pendengar (`Api.events` tetap sama untuk pemanggil); `LivePrices` store (REST `/stocks/live-prices` + event `price`, isi lubang saat reconnect); tab 1D baru (`IntradayChart`: candle 5 menit IEX, pita h=1 80%/95%, garis "Previous close", label sumber); `PriceChart` dapat tab "1D" dan `initial_preset`; pita harga, Movers, Markets/Watchlist, panel News, dan angka "Last price" memakai harga live; halaman detail tidak lagi dimuat ulang oleh event harga (hanya `news`/`forecast`). Simulator 3D tetap `load_quotes()` harian.
- Files changed: `lib/data/{api,live}.dart`, `lib/widgets/{intraday_chart,price_chart,market}.dart`, `lib/features/{stock_detail,movers,news,stocks}.dart`, `test/{live_test,app_test,chart_test}.dart`, `DESIGN.md`, `ARCHITECTURE.md` (109 tes lolos, analyze bersih, build web OK, dicek di browser dengan data live).
- Tidak dikerjakan: candle harian "sementara" dari bar IEX (opsional; tidak dicampur ke grafik harian). Panel News (Movers/Watchlist kecil) memakai harga live saat dimuat, tidak ikut berubah tiap event.
- Catatan: `dart format` sempat dijalankan ke `lib/features/stocks.dart` (gaya file ditulis ulang, hanya format) dan `movers.dart` (dikembalikan dari git lalu diedit ulang tanpa format). Perubahan format di `stocks.dart` ikut di diff.
- Open: belum di-commit; belum dilihat di HP/APK; hub WS belum punya tes otomatis (hanya diuji lewat browser).

## 2026-12-09: Polling harga tiap 1 menit + ikon navigasi
- `fetch_prices` kini jalan tiap menit (detik ke-15, jam 09-16 NY, gerbang kalender tetap); bar tetap 5 menit, bar berjalan ditimpa. Terverifikasi di live: event `price.updated` tiap menit (15:00-15:03 UTC), run 7-20 detik. Satu poll = satu request Alpaca (batas gratis 200/menit).
- Ikon sidebar/bar HP (Phosphor, `lib/widgets/brand.dart`): Sectors chart-pie-slice, Movers ranking, Simulator path, Check file-magnifying-glass (News newspaper, Markets chart-line-up, Watchlist star, Learn book-open tetap).
- Files changed: `backend/worker/main.py`, `ARCHITECTURE.md`, `ERD.md`, `lib/widgets/brand.dart` (109 tes lolos, analyze bersih, worker dan build web diperbarui).
- Open: ikon belum dilihat di browser; belum di-commit. Event kini terbit tiap menit walau harga tidak berubah (tidak ada filter perubahan).

## 2026-12-09: Tab rentang menentukan horizon forecast
- 1D=h1, 1W=h5, 1M=h21, 3M=h63, 6M=h63 (model maksimal 63 hari bursa; catatan tampil di 6M). Tab di chart dan "Time ahead" di panel Price range saling sinkron; tidak memuat ulang kalau horizon sama.
- Files changed: `lib/features/stock_detail.dart`, `lib/widgets/price_chart.dart`, `test/chart_test.dart`, `DESIGN.md` (110 tes lolos, analyze bersih, build web diperbarui).
- Open: belum dilihat di browser; belum di-commit.

## 2026-12-09: Tab 6M dihapus dari chart saham
- Tab chart sekarang 1D, 1W, 1M, 3M (`chart_ranges`); catatan 6M dihapus. 6M tetap ada di fitur Compare (tidak terkait forecast).
- Files changed: `lib/widgets/{price_chart,intraday_chart}.dart`, `lib/features/stock_detail.dart`, `test/chart_test.dart`, `DESIGN.md` (110 tes lolos, analyze bersih, build web diperbarui).

## 2026-12-09: Compare ikut tanpa 6M
- `range_days` tinggal 1W, 1M, 3M (dipakai chart harga, 1D, dan Compare); `chart_ranges` dihapus. Dugaan maksud "update compare" = ikut hapus 6M (tidak dikonfirmasi pemilik).
- Files changed: `lib/widgets/{price_chart,intraday_chart}.dart`, `DESIGN.md` (110 tes lolos, analyze bersih, build web diperbarui).

## 2026-12-09: Tahap 4 akun latihan uang virtual (kode selesai, BELUM di-deploy)
- Backend: migrasi `0004` (`paper_accounts/orders/positions/trades`), `worker/trading.py` (aturan isi limit/stop, `apply_fill` dengan kunci akun + Decimal, `match_orders` per order dalam savepoint, dipanggil setelah tiap poll harga), router `/paper/*` (header `X-Client-Id`; market diisi di api pada bar terakhir, 409 kalau pasar tutup/harga basi), topik WS `account:{token}` (event `account.updated` hanya berisi token acak, tanpa replay), purge event `account.updated` 1 hari.
- Frontend: halaman `/practice` + nav "Practice" (ikon wallet), tab "Trade" di halaman saham, tombol "Set as stop order" di saran stop-loss, "Simulate these positions" membuka Simulator (maks 10 saham, lewat argumen rute: hilang kalau halaman di-refresh), `Api.get/post` menerima header, topik `account:` di hub bersama.
- Files changed: `backend/db/versions/0004_paper_trading.py`, `backend/worker/{trading,live_prices,daily}.py`, `backend/api/{ws,main,deps,schemas,ratelimit}.py`, `backend/api/routers/paper.py`, `backend/tests/test_paper.py`; `lib/data/{api,paper}.dart`, `lib/features/{practice,stock_detail,simulator}.dart`, `lib/main.dart`, `lib/widgets/brand.dart`, `test/{practice_test,chart_test,app_test}.dart`; `ARCHITECTURE.md`, `ERD.md`, `PRD.md`, `DESIGN.md` (backend 165 tes lolos di Postgres sementara, Flutter 122 tes lolos, analyze bersih).
- Review keamanan (skill security-audit, mode panduan): IDOR, race saldo, uang, bocor WS, CSRF aman. Diperbaiki: satu order beracun tidak lagi menghentikan pencocokan semua klien (savepoint). Sengaja DITUNDA atas permintaan pemilik (akan memakai OAuth): pembuatan akun otomatis oleh GET dan tanpa batas pembuatan akun, rate limit khusus akun, retensi tabel paper. Saat ini `client_id` adalah satu-satunya kredensial akun.
- Setelah review agen backend: `match_orders(engine)` kini satu transaksi per order (bukan satu transaksi besar dengan savepoint), `GET /paper/account` membaca tanpa `for update`; tes rollback diperkuat (165 tes lolos). Harga market kini ditolak kalau poll harga terakhir > 3 menit atau bar bukan dari sesi hari ini (pilihan pemilik; masih tertinggal ~1 menit dari Alpaca). Temuan lain agen (harga limit/stop float dibulatkan, saham nonaktif, tes lemah) belum dikerjakan.
- Open: migrasi 0004 belum diterapkan ke DB live (butuh backup + rebuild api dan worker); belum dilihat di browser; belum di-commit. Order GTC tanpa kedaluwarsa; tombol reset akun tidak ada; syarat penggunaan data Alpaca untuk API publik belum dicek.

## 2026-12-09: Tahap 4 di-deploy ke container live
- Setelah review agen backend + perbaikan: harga limit/stop kini `Decimal` dengan maksimal 4 desimal (lebih dari itu ditolak 422, tidak dibulatkan diam-diam); tiga assertion tes yang lemah diperbaiki (dibandingkan per id, alasan penolakan, status isi). 166 tes backend lolos, 122 tes Flutter lolos.
- Live (permintaan pemilik): backup `backups/volty_20261209_225605.dump`, rebuild api (migrasi 0004 terpasang), rebuild worker, build web diperbarui. Smoke test dengan akun sementara: akun dibuat 100000, beli market 1 AAPL terisi di bar 15:55 UTC, limit menunggu, harga 5 desimal ditolak 422, poll worker `fills: 0` tanpa error; baris uji dihapus.
- Open: belum di-commit; `client_id` masih satu-satunya kredensial akun (OAuth direncanakan pemilik); pembuatan akun otomatis tanpa batas dan rate limit akun ditunda; belum ada retensi tabel paper; harga market tertinggal sekitar 1 menit dari Alpaca (batas poll 3 menit); syarat penggunaan data Alpaca untuk API publik belum dicek; tampilan Practice belum dilihat di browser.

## 2026-12-09: Warna, Home trading, simulator tanpa intro (tiga agen paralel)
- Warna: `gain` #1E5645 / `loss` #7C3440 (sama dengan petak sector) untuk isi; `gain_text` #55C4A2 / `loss_text` #E7556E (sebelumnya #CA818D, pink pucat, diperbaiki atas permintaan pemilik) untuk teks, panah, garis; adegan 3D dan CSS ikut. Kontras dihitung agen/koordinator, bukan alat MCP. Candle turun dan batang volume (warna isi gelap, sekitar 2,2:1 terhadap latar) di bawah 3:1 untuk grafis; diberi outline tint.
- Home: menu Practice dihapus; `/` = Home (dashboard portofolio: saldo aktif, total portofolio, untung-rugi, donut alokasi, posisi dengan Sell, order menunggu, riwayat, watchlist, movers, pulse, berita); News pindah ke `/news`; bar HP = Home, Markets, Watchlist, Simulator + More; `/practice` redirect ke Home; tiket order jadi bottom sheet (HP) / dialog (lebar) di `lib/widgets/order_ticket.dart`; `practice.dart` dihapus, `practice_test.dart` jadi `home_test.dart`. Tidak ada "P/L hari ini" (tidak ada nilai awal hari) dan tidak ada riwayat nilai portofolio.
- Simulator: kamera tidak lagi meluncur dari tampilan lantai ke layar utama; pesan status pertama langsung melompat ke pose `desk` (`jump_to_view` di `web/office3d/office.js`), perpindahan kamera berikutnya tetap beranimasi.
- Files changed: `lib/theme.dart`, `lib/widgets/*`, `lib/features/{home,stock_detail,simulator,...}.dart`, `lib/main.dart`, `web/office3d/{office.js,result.js,index.html}`, tes, `DESIGN.md` (132 tes Flutter lolos, analyze bersih, build web diperbarui).
- Open: tampilan Home, warna baru, dan kamera simulator belum dilihat di browser/HP (tidak ada yang memeriksa visual); kamera di webview Android tidak diuji.

## 2026-12-09: Kaca di semua dropdown menu
- Pemilik suka efek kaca popup berita harian (hover grafik "News sentiment, 30 days") dan minta semua background dropdown berkaca (membalik keputusan 2026-12-08 yang mengembalikan dropdown ke latar biasa). Widget baru `GlassSurface` + `GlassMenuButton`/`GlassMenuItem` (`lib/widgets/glass.dart`); dipakai di saran pencarian, menu Sort di News (`MenuAnchor` bawaan tidak menampilkan blur di web, jadi diganti menu overlay sendiri), dan pemilih saham (dua baris: ticker di atas nama; panel `RawAutocomplete` dibatasi selebar kolomnya). Dicek di browser: popup berita, menu Sort, saran pencarian, pemilih saham berkaca dengan benar. `TickerField` ditulis ulang dengan `RawAutocomplete` karena panel `DropdownMenu` bawaan tidak bisa dibungkus kaca (cari berdasarkan ticker dan nama, teks liar dikembalikan saat fokus hilang, "No stock" untuk opsional). Laci More dan dialog tetap polos.
- Files changed: `lib/widgets/{glass,common,search}.dart`, `lib/features/news.dart`, `test/glass_test.dart`, `DESIGN.md` (134 tes lolos, analyze bersih).
- Open: belum di-commit/push (push terakhir ke origin/torbob = e765a75).

## 2026-12-09: Laci More berkaca + perbaikan kedipan awal Simulator
- Laci More (bottom sheet HP) memakai `GlassSurface` dengan sudut atas membulat (`GlassSurface.corners`), panel bawaan transparan, handle sendiri; tes memastikan `GlassSurface` muncul dan item masih bisa diketuk. Tidak bisa dilihat di browser: jendela tidak menyempit ke lebar HP.
- Simulator: pemilik melihat animasi patah sepersekian detik di awal. Penyebab: adegan mulai menggambar dari pose lantai dan baru melompat ke layar utama saat status pertama dari aplikasi tiba. Perbaikan di `web/office3d/office.js`: `view` awal `desk`, kamera awal di pose `desk`, canvas disembunyikan (`visibility: hidden`) sampai status pertama menempatkan kamera, dengan cadangan 800 ms. Diperiksa: `node --check`, halaman terbuka langsung di "Your desk". Momen sepersekian detiknya tidak bisa ditangkap lewat screenshot; perlu dikonfirmasi pemilik.
- Files changed: `lib/main.dart`, `lib/widgets/glass.dart`, `web/office3d/office.js`, `test/app_test.dart`, `DESIGN.md` (135 tes lolos, analyze bersih, build web diperbarui).

## 2026-12-10: Perombakan alur seperti aplikasi broker (empat agen paralel, dua putaran)
- Putaran 1: Home dan News digabung; hero "Total portfolio" (label kecil, angka besar sebagai judul, "Active balance" kecil di bawahnya); halaman saham dibuat alur broker: Buy/Sell selalu terlihat (header di layar lebar, bar menempel di atas navigasi bawah di HP), kartu "Your position" dan "Open orders", tab Trade dihapus, tiket order 3 langkah (form, review, hasil) di `lib/widgets/order_ticket.dart` + `lib/widgets/trading.dart` (`TradingController`, `TradeButtons`, `PositionCard`, `OpenOrders`), "Set as stop order" membuka tiket. Kotak "Stocks" (Gainers/Losers/Volatile/Covered/Watchlist) dihapus (tab "Covered" hilang dari aplikasi).
- Putaran 2 (permintaan pemilik): Home = hero + Portfolio + kartu pratinjau halaman lain (Markets top 3 naik/turun, Watchlist, Sector sentiment, dua grafik News, Latest news) masing-masing dengan "See all"; News kembali jadi halaman sendiri (`/news`, heatmap sebagai filter + daftar berita, tanpa grafik dan tanpa kotak Stocks); Movers digabung jadi tab kedua di Markets (`MoversBoards` di `movers.dart`), `/movers` redirect ke Markets, `MoversPage` dihapus; menu: Home, Markets, News, Sectors, Watchlist, Simulator, Check, Learn; bar HP: Home, Markets, Watchlist, Simulator + More (News, Sectors, Check, Learn). `MarketPulse` dipecah jadi `MarketTrend` dan `SentimentTrend`.
- Dicek di browser lebar desktop (akun kosong, data live): hero, Portfolio, kartu Home, tab Movers, halaman News, halaman saham, tiket Buy (sampai review, tidak ada order dibuat). Tidak dicek: tata letak HP (jendela browser tidak bisa disempitkan), halaman Home dengan posisi nyata, alur Confirm di live.
- Status: 161 tes Flutter lolos, analyze bersih, build web diperbarui; DESIGN.md diperbarui. Belum di-commit/push (push terakhir ke origin/torbob = 08ae039).
- Catatan: ada 1 order menunggu di akun browser pemilik (bukan dari saya; baris uji saya sudah dihapus).

## 2026-12-10: Home dua kolom penuh, News dengan kalender dan paginasi
- Home lebar (>= 900 px): kolom kiri Portfolio, Markets, Watchlist; kolom kanan sejajar dengan Portfolio berisi heatmap sektor ringkas, grafik Market dan News sentiment, Latest news; akun tanpa posisi menaruh heatmap di sebelah angka hero. Selisih tinggi kolom di data nyata sekitar 100 px.
- News: bar tanggal (hari sebelum/berikut, label hari + catatan jendela 09:00 NY, Today, kalender hanya hari yang punya berita), paginasi 20 per halaman. Heatmap hanya untuk hari terbaru (`/sectors/today` cuma punya hari terakhir); hari lain memakai chip sektor. Backend: `GET /news/days` + `NEWS_LIMIT` 300 -> 1500 (hari tersibuk 30 Apr 2026: 310 baris, 289 headline; batas lama memotong 10 baris).
- Deploy: container api di-rebuild (tanpa migrasi) untuk `/news/days`; `/news/days` diverifikasi di live (250 hari). Web dibangun ulang. 170 tes backend dan 170 tes Flutter lolos (angka dari laporan agen + jalankan ulang Flutter), analyze bersih.
- Tidak diuji: tata letak HP, hari lain selain 3 dan 10 Des di kalender, per-hari heatmap (butuh endpoint baru). Belum di-commit/push (push terakhir ke origin/torbob = 08ae039).

## 2026-12-10: Home tanpa tombol Buy, search di News, bar tanggal ringkas
- Home: tombol Buy di hero dihapus (Sell hanya muncul kalau ada posisi); "Buy your first stock" jadi "Browse stocks" dan membuka Markets (tiket order tidak lagi bisa dibuka dari Home tanpa posisi; Buy ada di halaman saham).
- News: kolom search (judul, simbol ticker, atau nama perusahaan; seluruh database) lewat `GET /news/search` (parameterized, wildcard di-escape, q 2-100 karakter, page_size maks 50), mode hasil menyembunyikan bar tanggal dan heatmap, tab sentimen/urutan tidak tampil di mode hasil, respons lama yang terlambat diabaikan. Bar tanggal satu baris kecil rata kiri dengan catatan di bawahnya.
- Deploy: api di-rebuild lagi (tanpa migrasi); `/news/search?q=nvda` diverifikasi di live (1552 hasil). Web dibangun ulang. 172 tes Flutter lolos, analyze bersih; backend 181 tes lolos (laporan agen, tidak dijalankan ulang oleh saya).
- Belum: rate limit untuk `/news/search` (ILIKE tanpa indeks, sekitar 25 ribu baris), tata letak HP, commit/push (push terakhir ke origin/torbob = 08ae039).

## 2026-12-10: Celah di atas Portfolio dan disclaimer Home dihapus
- Penyebab celah: hero berupa baris selebar penuh yang tingginya mengikuti kartu heatmap di kanan (akun baru). Perbaikan: hero masuk kolom kiri; dua kolom (3:2) berdiri sendiri dan keduanya mulai dari atas. Donut alokasi menumpuk legenda di bawahnya kalau slotnya < 280 px (sempat overflow 9,7 px di 1280 px).
- Teks disclaimer "Practice account with virtual money..." dihapus dari Home atas permintaan pemilik (membalik aturan DESIGN sebelumnya); disclaimer tetap ada di tiket order. Tes Home diperbarui (disclaimer tidak ada di Home; kolom kanan sejajar hero; Portfolio < 60 px di bawah teks hero).
- 172 tes Flutter lolos, analyze bersih, web dibangun ulang, dicek di browser (akun kosong). Belum di-commit/push (push terakhir = 08ae039).

## 2026-12-10: Styling Dart dipindah ke wind_kit (branch wind-kit)
- `wind_kit` 1.15.0 dipasang; `lib/theme.dart` punya `volty_wind_theme()` (token warna app/surface/ink/muted/line/brand/gain/loss, ukuran text-meta..hero, rounded-panel, dark-only) dan `main.dart` dibungkus `WindTheme`. Lima agen paralel mengubah Container/Padding/Row/Column/Text bertema menjadi WDiv/WText di fitur, widget bersama, Shell, dan tiket order.
- Tetap Dart biasa: chart/painter/office3d/progressive_blur/motion, glass, `Text` dengan tracking + tabular figures (`display_style`), `Text.rich`, TextField, Tappable, Column berisi widget mentah (Wind tidak stretch), lebar hitungan. `tracking` bentrok dengan wind_kit, jadi file yang mengimpornya memakai `hide tracking`. WText tidak membawa letter-spacing/line-height tema (selisih kecil).
- Tes: widget yang kini butuh `WindTheme` dibungkus; helper `test/wind_app.dart` (`wind_app(theme:, home:)`) dan `test/wind_tokens_test.dart`. 173 tes lolos, analyze bersih.
- Files changed: `pubspec.yaml`, `pubspec.lock`, `lib/theme.dart`, `lib/main.dart`, 10 file di `lib/features/`, 9 file di `lib/widgets/`, 8 file tes.
- Belum: cek visual di browser/HP (selisih piksel, spacing, tampilan sempit), commit/push branch wind-kit, merge ke torbob.

## 2026-12-10: Sidebar, wizard order kaca, paper trading saat pasar tutup, perbaikan order macet
- Sidebar: nama "volty" di kanan logo. Wizard Buy/Sell dirombak (header logo+harga, switch Buy/Sell, input jumlah besar dengan chip 25/50/75/Max, ringkasan, review, hasil) dengan latar `GlassSurface` di dialog dan bottom sheet. Laci More HP: barrier dilonggarkan ke black12, blur BELUM terverifikasi di lebar HP.
- Order macet: poll harga worker berhenti jam 12:00 New York karena `CronTrigger` tanpa timezone (UTC kontainer), jadi `match_orders` tidak jalan setelah itu; `price_trigger` di `worker/main.py` kini `America/New_York` (+ test). Cron `run_daily` (hour=9) punya bug timezone yang sama dan BELUM diubah.
- Pasar tutup: order buy/sell diterima dan diantre (`paper_orders.queued`, migrasi 0005, `worker/queued.py`, `next_session` di calendar, `next_open` di /paper/account); market order terisi di buka bar pertama sesi berikutnya; tombol Review aktif saat tutup, pesan "queued".
- Files changed: `backend/api/routers/paper.py`, `worker/{main,live_prices,calendar,queued}.py`, `db/versions/0005_*`, `tests/test_paper.py`, `PRD.md`, `lib/main.dart`, `lib/widgets/order_ticket.dart`, `test/{trade,home}_test.dart`.
- Belum: deploy (`alembic upgrade head`, rebuild api + worker), perbaikan timezone `run_daily`, cek visual wizard dan laci More di HP, commit/push.

## 2026-12-10: Opsi wordmark volty dan logo berwarna terkini (impeccable typeset)
- Halaman pilihan: `brand/index.html` (http://127.0.0.1:5500/brand/index.html). Enam opsi wordmark dari Inter variabel milik aplikasi (wght + opsz), di-outline dengan kerning GPOS asli: A Current (500, opsz 14, -1,3%), B Display tight (560, opsz 32, -4,5%), C Light (380, opsz 32, -3%), D Caps spaced "VOLTY" (540, opsz 14, +20%), E Title case "Volty" (600, opsz 32, -4%), F Airy (450, opsz 24, +4,5%). Setiap opsi punya `wordmarks/option-x-{dark,light}.svg` dan `lockups/option-x-{dark,light}.svg`.
- Logo diwarnai ulang ke palet saat ini: ubin `#5E35B1` datar, sirip `#E9DDFF`, paruh `#9D7BEA`, mata `#5E35B1` (sama dengan `AppMark` di `lib/widgets/brand.dart`); `volty-mark.svg`, `volty-app-icon.svg`, `volty-app-icon-dark.svg` (ubin `#201540`) diganti. `volty-logo*.svg` dan `volty-wordmark.svg` sementara mengikuti opsi A sampai pemilik memilih.
- Belum diubah: teks "volty" di sidebar aplikasi (`lib/main.dart`), `web/favicon.png` dan `web/icons/*` (masih ungu lama). Menunggu pilihan pemilik. Opsi B, C, E, F bisa ditiru di Flutter lewat `fontVariations` (`wght`, `opsz`) dan `letterSpacing`.
- Generator (python + fontTools, tanpa harfbuzz): di scratchpad sesi (`brandgen/wordmark.py`, `build.py`), tidak masuk repo.

## 2026-12-10: Wordmark opsi B diterapkan
- Pilihan pemilik: B (Inter display cut opsz 32, wght 560, tracking -4,5%). `wordmark_style` di `lib/theme.dart` (20 px, `fontVariations` wght 560 + opsz 32, letterSpacing -0.9), dipakai di sidebar `lib/main.dart` dengan padding bawah 3,5 px supaya tinggi-x sejajar tengah logo. `brand/volty-logo*.svg` dan `volty-wordmark.svg` kini opsi B; index brand menandai "Chosen: B".
- Ikon web dirender ulang dari mark terkini dengan Pillow (`web/favicon.png` 48, `icons/Icon-192/512` ubin bulat, `Icon-maskable-192/512` ubin penuh dengan burung di zona aman 78%); `manifest.json`: theme `#5E35B1`, background `#0E0E10`. Tidak ada ikon Android/iOS native yang diubah (belum dicek apakah proyek punya).
- Dicek di browser: sidebar menampilkan "volty" baru. 173 tes Flutter lolos, analyze bersih. Belum di-commit/push (push terakhir = 08ae039).

## 2026-12-10: Blur kaca di sheet HP dan jadwal run_daily
- Akar masalah blur: `showModalBottomSheet` membungkus isi dengan `ClipRect` -> di web jadi `flt-clip` dengan `clip-path`, yang menjadi backdrop root sehingga `backdrop-filter` GlassBlur hanya melihat isinya sendiri. Perbaikan: `show_glass_sheet` (showGeneralDialog + slide-up, tanpa clip) di `lib/widgets/glass.dart`, dipakai `_more` di `main.dart` dan wizard order di HP. Diverifikasi dengan screenshot Playwright 390x844. Efek samping: geser-turun untuk menutup hilang (barrier dan back tetap menutup).
- `run_daily` kini `daily_trigger` Senin-Jumat 09:00 America/New_York (`worker/main.py`) + tes DST; worker sudah di-rebuild.
- Files changed: `lib/widgets/glass.dart`, `lib/main.dart`, `lib/widgets/order_ticket.dart`, `backend/worker/main.py`, `backend/tests/test_paper.py`.
- Belum: bar harga 9 Des 12:00-16:00 NY kemungkinan hilang (bug lama), cek backfill; build ulang web Flutter oleh pemilik.

## 2026-12-10: Blur wizard desktop dan wordmark opsi C
- Akar masalah blur desktop: `showDialog` memudar dialog lewat opacity CSS pada pembungkus elemen blur; pembungkus ber-opacity < 1 membuat `backdrop-filter` tidak melihat halaman (backdrop root). Perbaikan: `show_glass_dialog` di `lib/widgets/glass.dart` (buka dengan scale saja, elemen blur memudar sendiri), barrier jadi black 0.35 (juga di HP). Chip dan segmen Buy/Sell memakai nama kelas yang tidak bisa diparse wind_kit (warna ber-tanda hubung, `rounded-[..]`); diganti hex dan kelas radius. Diverifikasi dengan screenshot Playwright desktop 1440x900 dan 1024x700 serta HP.
- Wordmark sidebar diganti ke opsi C (Light): weight 380, opsz 32, tracking -3,0% (`wordmark_style` di `lib/theme.dart`, DESIGN.md diperbarui).
- 403 WebSocket di log api: berasal dari browser otomatis agen (origin selain `http://localhost:3000`); `localhost:3000` diterima. Tidak ada perubahan kode.
- Files changed: `lib/widgets/{glass,order_ticket,progressive_blur_web,progressive_blur_native}.dart`, `lib/theme.dart`, `lib/main.dart`, `test/glass_test.dart`, `DESIGN.md`. 174 tes Flutter lolos.
- Belum: commit/push (terakhir di origin/torbob = 070dec7), cek tampilan HP asli, backfill bar harga 9 Des 12:00-16:00 NY.

## 2026-12-10: Wizard order minimalis (arah A, tanpa kotak)
- Wizard Buy/Sell: tidak ada lagi kotak berborder, segmen berlatar, chip ungu, atau ringkasan berkotak. Buy/Sell dan Market/Limit/Stop berupa tab teks dengan garis bawah (2 px hijau/merah untuk sisi, 1 px ink untuk tipe), jumlah saham satu baris ringan (tombol - dan + 36 px, angka 22 px, "shares"), persen 25/50/75/Max jadi tautan teks, ringkasan berupa baris polos, kolom harga limit/stop bergaris bawah, baris "Last price" untuk order market dibuang (sudah ada di header). Kunci tes (`side-buy`, `shares`, tooltip Fewer/More shares, teks "Review order") dipertahankan.
- Files changed: `lib/widgets/order_ticket.dart`. 174 tes lolos. Dicek dengan screenshot Playwright desktop; tampilan HP belum dicek ulang (tes 320 px lolos).
- Belum: commit/push.

## 2026-12-10: Wizard order, karakter pasar
- Header wizard: logo, nama, sparkline 45 hari (warna arah harga) dan harga live dengan panah + perubahan harian; "Estimated cost/proceeds" jadi angka utama 28 px (berat 400, tabular) yang menghitung naik/turun 200 ms; garis bawah tab bergeser 150 ms. DESIGN.md baris Order ticket diperbarui. 174 tes lolos.
- DESIGN.md bagian 9 masih berisi dua baris usang: "glass effect on the More sheet and dropdown menus" dan "app name next to the logo" (keduanya sudah diputuskan sebaliknya oleh pemilik). Belum diubah.
- Belum: commit/push.

## 2026-12-10: Wizard order jadi step wizard
- Permintaan pemilik: wizard kurang kekinian dan terlalu banyak teks; maunya wizard "next steps". `order_ticket.dart` kini punya langkah `kind` (tab Buy/Sell + tiga baris Market/Limit/Stop, ketuk langsung lanjut), `amount` (angka jumlah besar + tombol bulat -/+, tautan 25/50/75/Max, kolom harga limit/stop bergaris bawah, estimasi biaya, tombol Next), `review` (baris ringkas + Confirm), `done`. Header (logo, sparkline, harga + panah) dan Back + tiga titik selalu tampil; tanpa cross-fade. Draft dengan harga (Stop-loss) mulai di `amount`. Teks disclaimer hanya di review; di langkah lain satu baris singkat.
- Tes disesuaikan (`trade_test`, `home_test`, `chart_test`): ketuk `type-market`/`type-limit`, "Review order" jadi "Next", ganti sisi/tipe lewat Back. 174 tes lolos. DESIGN.md baris Order ticket ditulis ulang.
- Belum: tampilan HP, commit/push.

## 2026-12-10: Alur beli/jual jadi halaman `/trade`
- Pemilik tidak suka garis bawah kecil di tab Buy/Sell dan ukuran wizard yang melompat antar langkah, dan minta halaman penuh, bukan popup. `show_order_ticket` kini memanggil `Navigator.pushNamed('/trade', arguments: TradeArgs(...))`; `lib/features/trade.dart` (`TradePage`: `PageTitle` + `OrderTicket` maks 480 px) terdaftar di `main.dart` (tab Markets, tombol back Shell). Tab Buy/Sell berupa teks polos (hijau/merah saat dipilih), badan langkah memakai tinggi minimal 360 px. Dialog/sheet order dihapus; `show_glass_dialog` di glass.dart tinggal dipakai `glass_test` saja.
- Tes: tombol tutup dialog diganti `BackButton`. 174 tes lolos, analyze bersih. DESIGN.md diperbarui.
- Belum: restart server port 3000 (dibatalkan pemilik), tampilan HP, commit/push (perubahan wizard bertahap + halaman belum di-commit).

## 2026-12-10: Halaman /trade diperbesar, backend login Google
- `/trade`: kolom 600 px di tengah, tombol Buy (hijau #0ECB81) dan Sell (merah #F6465D) besar sejajar dengan label gelap (kontras 9.07 dan 5.47), Next dan Confirm mengikuti warna sisi, tombol Close (X) di atas judul (hilang di langkah done), -/+ menahan untuk mengulang dan menyusut saat ditekan, isian sisi ber-animasi 180 ms (mati pada reduced motion). Token baru `gain_bright`, `loss_bright`, `on_bright` di `theme.dart`. 175 tes Flutter lolos.
- Login Google (backend, BELUM di-deploy): migrasi `0006_auth.py` (users, auth_identities, sessions, `paper_accounts.user_id`), `api/auth.py` (verifikasi ID token RS256 lewat JWKS, sesi bearer opak 30 hari geser / 90 hari maksimum), `api/routers/auth.py` (`/auth/google`, `/auth/me`, `/auth/logout`, `/auth/logout-all`, `/auth/account/delete` hanya dari sesi < 10 menit), klaim akun anonim tanpa merge, `/paper/*` menulis wajib login, `worker/sessions.py` membersihkan sesi. Audit keamanan (agen `security-auditor`) tanpa temuan kritis; 9 perbaikan sudah masuk (limit per IP, `TRUST_PROXY_HEADERS`, timeout JWKS, pin PyJWT/cryptography, tes memakai migrasi asli dan JWKS asli, dll.). 177 tes backend lolos (230 dengan tes DB).
- Syarat deploy: backup, `alembic upgrade head`, rebuild api dan worker (PyJWT), `GOOGLE_WEB_CLIENT_ID` sudah ada di `.env`; set `TRUST_PROXY_HEADERS=1` hanya di belakang tunnel Cloudflare. Belum diuji dengan token Google asli.
- Belum: sambungan Flutter (tombol sign-in, gerbang Buy/Sell, sign out, hapus akun), commit/push, restart server port 3000.

## 2026-12-10 (malam): dihentikan sebelum update Windows
- Di-push ke origin/torbob sampai `9e094d2` (backend login Google, klien login Flutter, wizard `/trade`, docs). Belum di-deploy: container api/worker masih image lama (7 jam) jadi `/auth/*` masih 404; laptop tanpa internet saat build (Docker Hub/PyPI timeout), containers `app-*` sempat hilang dan dinyalakan lagi dengan `docker compose up -d --no-build --pull never` (volume `app_pgdata` utuh, alembic 0005, backup terakhir `backups/volty_20261210_201457.dump`).
- Belum di-commit (kerja agen yang dihentikan, BELUM direview, tes belum dijalankan; `flutter analyze` bersih): `order_ticket.dart` + `trade_test.dart` (langkah jumlah: slider saham, input uang USD dibulatkan ke saham bulat), `trade.dart` + `trade_context.dart` + `trade_context_test.dart` (panel konteks di kanan halaman `/trade`). Perlu `flutter test` penuh dan cek visual sebelum commit.
- Belum di-commit, backend: `Dockerfile` + `requirements-auth.txt` (PyJWT/cryptography di layer terpisah supaya layer torch tetap ter-cache; `requirements.txt` dikembalikan ke isi lama).
- Langkah berikutnya: (1) internet hidup, (2) `docker compose up -d --build api worker` lalu cek `/auth/me` = 401 dan alembic 0006, (3) restart server web port 3000 dengan `--dart-define=GOOGLE_WEB_CLIENT_ID=...`, (4) `flutter build apk --debug --dart-define=API_URL=http://<IP-LAN>:8000 --dart-define=GOOGLE_WEB_CLIENT_ID=...` (APK lama berisi 192.168.1.7), (5) uji login Google dengan akun Test user, (6) cek bar harga/berita Alpaca, (7) bersihkan DESIGN.md bagian 9 (dua baris usang).

## 2026-12-10 (malam, lanjutan): Settings, History, username
- Backend: `PATCH /auth/me` (username 2-24 karakter, kosong menghapus; login tidak menimpa) + migrasi `0007_username.py`; deploy dijalankan setelah backup (lihat entri deploy berikutnya bila ada). Frontend: halaman `/settings` (username, sign out, delete account, About volty), ikon gear di baris akun, Learn dihapus dari sidebar dan More (`/learn` dialihkan), Allocation Home didekatkan ke angka, tabel Positions disejajarkan, tab "Recent trades" jadi "History" (`lib/widgets/history.dart`: kelompok per hari NY, logo, qty x harga, total, P/L jual, order batal/ditolak, ringkasan bulanan). 228 tes Flutter, 179 tes backend (238 dengan DB) lolos.
- Belum: uji login Google asli (browser dan HP), push commit terbaru, DESIGN.md bagian 9 masih berisi dua baris usang (glass di sheet/dropdown dan nama app di samping logo), limit/stop order mungkin menaruh tombol Next di bawah lipatan pada layar pendek.

## 2026-12-11: brand/index.html jadi catatan desain
- `brand/index.html` ditulis ulang dari halaman pilihan wordmark menjadi satu halaman catatan desain: produk dan prinsip (dengan file:line), token warna/tipografi/jarak/radius/gerak, layout dan rute, replika komponen dari token asli, nada teks, daftar inkonsistensi, kritik/pertanyaan terbuka, dan hal yang tidak bisa ditentukan. Enam opsi wordmark lama tetap di bagian akhir.
- Koreksi isi lama agar cocok dengan kode: halaman bilang "Chosen: B" dan sidebar mengikuti B, padahal `wordmark_style` (theme.dart:83-92) dan DESIGN.md memakai C (berat 380, tracking -3,0%); catatan opsi A "dipakai sidebar sekarang" juga diganti. File logo `volty-logo*.svg` tampaknya masih B (lebar viewBox 107,68, kesimpulan dari ukuran).
- Tidak ada kode Dart yang diubah, tidak ada commit.
- Files changed: `brand/index.html`, `MEMORY.md`.
- Open issues: DESIGN.md masih usang di beberapa tempat (glass di sheet/dropdown bagian 9, batas lebar 1400 untuk News padahal kode memakainya di Home, baris akun yang membuka menu kaca vs Settings, nama app di samping logo). Adegan 3D Simulator (`web/office3d`), `order_ticket.dart`, `trade_context.dart`, `day_news.dart`, dan chart tidak dibaca penuh. Replika HTML dibuat dari membaca kode, belum dibandingkan dengan tangkapan layar aplikasi. File logo SVG (B) dan sidebar (C) perlu diputuskan satu.

## 2026-12-12: brand/revisions.html (opsi revisi desain)
- `brand/revisions.html` baru: opsi ungu (5 + saklar warna yang mengubah seluruh halaman), bentuk tombol (4) dengan Buy `#1E5645` dan Sell `#7C3440`, input non-search (4, tanpa outline penuh), tombol Sell di Positions (3), error dengan burung volty beranimasi (3 + inline), Allocation dengan logo emiten (3), copy yang dipersingkat tanpa pemisah titik (3 gaya detail).
- Burung diambil dari path `volty-mark.svg`; logo dari `frontend/volty_app/assets/logos`. AAPL putih sehingga chip-nya gelap. Kontras ungu dihitung (teks di atas bg 5,7-6,9:1).
- Files changed: `brand/revisions.html`, `MEMORY.md`. Tidak ada Dart yang diubah, tidak ada commit.
- Open issues: pemilik memilih huruf per bagian, baru diterapkan ke `theme.dart` dan widget. Copy "dot separator" diterapkan ke ~12 tempat (stock_detail.dart:470, history.dart:210, order_ticket.dart:775, dll.). Bird belum diuji di Flutter (perlu CustomPainter atau SVG asset).

## 2026-12-12: revisi desain diterapkan ke Dart
- Diterapkan: ungu Amethyst (primary `#5B2C9E`, teks `#A87FE6`, soft `#1F1338`), tombol Chunky (radius 12, tinggi 44, tepi bawah 3px, label turun 2px saat ditekan), input Inset well (kecuali search bar), semua Buy/Sell memakai `#1E5645`/`#7C3440` (token `gain_bright`, `loss_bright`, `on_bright` dihapus), Sell solid kompak di tabel Positions, 10 teks dipersingkat, pemisah titik diganti label/nilai (`lib/widgets/label_value.dart`) atau kata biasa, error jaringan dengan burung tersangkut kabel (`volty_error.dart`, tanpa jambul, animasi mati saat reduce motion), Allocation donut slim ring dengan logo di dalam slice (`allocation_donut.dart`).
- Files changed: `lib/theme.dart`, `lib/widgets/{common,trading,order_ticket,history,charts,logo,search,sign_in,pulse,trade_context}.dart`, `lib/features/{home,stock_detail,learn,news,headline_check}.dart`, `lib/data/{api,live}.dart`, file baru `allocation_donut.dart`, `volty_error.dart`, `label_value.dart`, tes terkait, `DESIGN.md`, `brand/revisions.html`. `flutter analyze` bersih, 237 tes lolos. Belum di-commit.
- Open issues: tampilan belum dilihat di aplikasi yang berjalan (burung dan donut hanya diuji lewat tes widget); placeholder `#6E6E78` hanya 3,7:1 di atas `#121215`; field username (Settings) dan harga (order ticket) masih garis bawah, belum inset well; Sell di tabel Positions kompak datar, bukan Chunky; "$" Cash di donut tidak putus-putus; warna tiang kabel `#3A3A42` dan sayap `#E9DDFF` masih literal; paragraf panjang di learn.dart, disclaimer order ticket dan konfirmasi hapus akun belum dipersingkat; DESIGN.md bagian 9 masih berisi baris usang; `brand/index.html` belum diperbarui ke nilai baru (ungu, tombol, input).

## 2026-12-12 (lanjutan): bug tombol Sell di tabel Positions
- Bug: Sell di tabel tampil ungu dengan tepi Chunky, bukan `#7C3440`. Penyebab: tema tombol memakai `backgroundBuilder` Chunky yang menggambar `primary`; `FilledButton.styleFrom(backgroundColor: loss)` tidak menggantinya. Tes lama hanya memeriksa jenis widget.
- Perbaikan: `compact_solid_style` di `theme.dart` (builder diganti, datar, 30 px, radius 6, area ketuk 44 px), dipakai di `home.dart`; tes `test/compact_button_test.dart` memeriksa warna yang benar-benar tergambar.
- Files changed: `lib/theme.dart`, `lib/features/home.dart`, `test/compact_button_test.dart`, `MEMORY.md`.
- Open issues: server port 3000 harus di-rebuild (`flutter run --release` tidak hot reload) untuk melihat perbaikan; cek ulang tombol lain yang memakai `styleFrom(backgroundColor: ...)` di atas tema Chunky.

## 2026-12-12 (lanjutan 2): Sell di Positions langsung ke jumlah, preview halaman /trade
- Sell di baris Positions tidak bisa direproduksi sebagai "hanya ke halaman saham": tes mouse menunjukkan tiket jual terbuka (/trade). Kemungkinan kesan keliru karena /trade mulai dari "Order type" dan menampilkan chart saham di sampingnya. Perbaikan: `OrderDraft.skip_type` dan parameter `skip_type` di `show_order_ticket`, dipakai Sell di baris (`home.dart`): langsung ke langkah jumlah, tipe market, jumlah = seluruh posisi. 239 tes lolos.
- `brand/revisions.html`: bagian baru #trade dengan 3 opsi wizard beranimasi burung (A burung sebagai indikator langkah, B maskot di bubble samping form, C burung bertengger di tepi kartu), keadaan Normal/Submitting/Done/Rejected/Market closed; Amethyst jadi default saklar ungu. Submitting dan Rejected belum dilihat di screenshot.
- Files changed: `lib/widgets/order_ticket.dart`, `lib/features/home.dart`, `test/home_test.dart`, `brand/revisions.html`, `MEMORY.md`.
- Open issues: Sell/Sell all di halaman saham dan kartu posisi /trade masih mulai dari "Order type" (belum `skip_type`); pilihan opsi /trade belum diambil; server port 3000 perlu rebuild untuk melihat semua perubahan.

## 2026-12-12 (lanjutan 3): opsi A halaman /trade, animasi pengantaran
- Pemilik memilih opsi A (burung sebagai indikator langkah) untuk halaman /trade dan minta transisi Review ke Done berbeda: burung keluar dari bar, terbang ke tengah wizard dan mengantar paket pesanan. `brand/revisions.html` (bagian #trade, opsi A) kini punya 3 variasi pengantaran (A1 terbang dan turun, A2 jatuh dengan parasut, A3 serah terima di pintu), jalur ditolak ("Order not placed") dan pasar tutup (pintu tertutup, paket di keset), klik kartu untuk skip, dan reduced motion (cross-fade ke Done).
- Files changed: `brand/revisions.html`, `MEMORY.md`. Dart belum diubah untuk halaman /trade.
- Open issues: variasi pengantaran belum dipilih (A1/A2/A3); gerak real-time belum terlihat (hanya posisi akhir tiap fase yang dicek di Chrome headless); layar sempit dan beberapa keadaan belum diperiksa; opsi A belum diterapkan ke `trade.dart`/`order_ticket.dart` (perlu CustomPainter/Ticker untuk burung dan paket, termasuk skip dan reduced motion).

## 2026-12-12 (lanjutan 4): baris Positions tanpa tombol Sell
- Tombol Sell per baris di tabel Positions dihapus (Sell tetap ada di hero Home dan halaman saham); `compact_solid_style` dan `compact_button_test.dart` dihapus karena tidak terpakai. Hover baris diberi padding 12 px (bleed 12) supaya ungu tidak dempet ke samping. Untung/rugi (panah, nilai, persen) diberi warna eksplisit `gain_text`/`loss_text` lewat `textStyle`, dengan tes yang memeriksa warna tiap teks panah di baris.
- Files changed: `lib/features/home.dart`, `lib/theme.dart`, `test/home_test.dart`, `test/compact_button_test.dart` (dihapus), `MEMORY.md`. `flutter analyze` bersih, `home_test.dart` lolos (18); tes penuh belum dijalankan karena agen trade-bird masih mengedit.
- Open issues: `OrderDraft.skip_type` dan parameter `skip_type` di `show_order_ticket` (order_ticket.dart) tidak terpakai lagi sejak Sell baris dihapus, hapus setelah agen trade-bird selesai; hover baru belum dilihat di browser; preview opsi halaman Settings sedang dibuat di `brand/revisions.html` (#settings).

## 2026-12-12 (lanjutan 5): wizard /trade dengan burung kurir (A3), preview Settings
- Wizard /trade: indikator 4 langkah dengan burung (`lib/widgets/trade_bird.dart`, `TradeStepBar`: hop ke depan, menghadap kiri saat Back, menunduk saat error) dan pengantaran paket hand-off A3 saat Confirm (`lib/widgets/trade_delivery.dart`: `DeliveryController` satu Ticker dengan jam virtual, `DeliveryScene`, `DeliveryDim`), sekitar 4,4 s; request `Paper.place` berjalan paralel dan tidak ditunda (burung menunggu di pintu jika respons lambat); jalur ditolak (cap x, "Order not accepted"), pasar tutup (pintu tertutup, bulan, paket di keset), tap kartu untuk skip, reduced motion (cross-fade 250 ms). `volty_error.dart` mengekspor `parse_svg_path` dan path burung. `OrderDraft.skip_type` dihapus. 245 tes lolos (7 baru), analyze bersih.
- Preview Settings di `brand/revisions.html` (#settings, opsi A/B/C); pemilik memilih A tetapi minta disederhanakan (tanpa kotak berborder), About dan ikon diganti, dan animasi burung menangis sambil mengusap air mata dengan sayap di dialog hapus akun; revisi A2 sedang dibuat.
- Files changed: `lib/widgets/{trade_bird,trade_delivery,volty_error,order_ticket}.dart`, `test/{trade_delivery,trade,home}_test.dart`, `brand/revisions.html`, `MEMORY.md`.
- Open issues: wizard dan burung kurir belum dilihat di browser (arc, anggukan, ayunan pintu, bulan); wizard sekarang sekitar 80 px lebih tinggi; warna tanpa token: `0xFFE9DDFF`, `0xFFD6C6F3`, `0xFFC9B3F2`; setelah order ditolak burung `ErrorBox` kompak beranimasi terus (perilaku lama); hover Positions dan semua perubahan belum dilihat di server port 3000 (perlu rebuild); belum di-commit.

## 2026-12-12 (lanjutan 6): tombol Sell di hero Home dihapus
- Tombol Sell di hero total portfolio dihapus (`home.dart`); Home kini tanpa tombol Buy/Sell, jual hanya dari halaman saham dan kartu posisi /trade. Tes Home diubah menjadi pemeriksaan ketiadaan tombol. 245 tes lolos, analyze bersih.
- Files changed: `lib/features/home.dart`, `test/home_test.dart`, `MEMORY.md`.
- Open issues: baris DESIGN.md yang menyebut Sell di hero/Home (jika ada) perlu diperbarui; preview Settings A2 dan Waiting orders (`brand/revisions-orders.html`) masih dibuat agen.

## 2026-12-12 (lanjutan 7): preview Settings A2 dan Waiting orders
- `brand/revisions.html` (#settings): "A2, simplified" ditambahkan di depan (tanpa kotak berborder, header ungu satu-satunya bentuk kuat, grup Account/Session/Danger zone), dengan 3 variasi ikon (i1 Phosphor polos, i2 tanpa ikon, i3 duotone), 3 variasi About (a1 footer, a2 burung di garis, a3 baris + sheet) dan 2 animasi burung menangis di dialog hapus (c1 sesenggukan dengan tangis dan usap sayap, c2 tenang). Opsi A lama diberi label "A (first draft)"; B dan C tetap. Kodepoint Phosphor diverifikasi dari tabel ligature font (user e4c2, sign-out e42a, trash e4a6, info e2ce, pencil-simple e3b4, check e182, caret-right e13a).
- `brand/revisions-orders.html` baru: 3 opsi Waiting orders (A tabel sejajar Positions, B baris berkelompok dengan rel warna dan bar kedekatan, C timeline menuju pembukaan pasar), tiap opsi dengan mock desktop dan HP, keadaan With orders/Empty/Cancelling/Market open.
- Files changed: `brand/revisions.html`, `brand/revisions-orders.html`, `MEMORY.md`.
- Open issues: pemilik belum memilih varian Settings A2 (ikon, About, animasi menangis) maupun opsi Waiting orders; gerak animasi belum dilihat live; data baru yang dibutuhkan Waiting orders (harga sekarang per order, nilai perkiraan, hitung mundur pembukaan 09:30 New York) belum ada di aplikasi; Dart untuk Settings dan Waiting orders belum diubah.

## 2026-12-12 (lanjutan 8): Settings A2 di Dart
- `settings.dart` ditulis ulang mengikuti "A2, simplified" dengan ikon duotone (i3, hanya header dan judul grup), About sebagai baris + sheet (a3) dan burung menangis tenang (c2) di dialog hapus akun; tanpa ikon kalender. File baru `lib/widgets/crying_bird.dart` (CustomPainter + Ticker, pose diam saat reduced motion) dan `lib/widgets/duotone_icon.dart`; `account.dart` (dialog hapus dan toast), tes settings/auth dan DESIGN.md diperbarui. 252 tes lolos, analyze bersih.
- Header menampilkan nama dan email (foto Google bila ada https, selain itu burung); "Member since" tidak ditampilkan karena `AuthUser` tidak punya tanggal pembuatan. About: logo, versi, Glossary (isi `LearnContent` di dalam sheet), Close; Contact dibuang karena tidak ada tujuan. Versi `app_version = '1.0.0'` konstanta manual di `settings.dart` (tidak ada package_info).
- Open issues: tampilan belum dilihat di browser; judul grup 15 px ink (preview i3), bukan label 13 px redup; kartu About inline hilang (konten hanya lewat About volty > Glossary); warna tanpa token: tetes `#9CC8FF`, tepi `#5E93DA`, sayap dekat `#EADFFF`, isi duotone `0x9ECDB9F5`, hover `0x0AFFFFFF`, chip versi `0x14FFFFFF`; agen Allocation (tiga tampilan chart) dan pagination Portfolio masih berjalan.

## 2026-12-12 (lanjutan 9): Allocation tiga tampilan dan pagination Portfolio
- Allocation (`lib/widgets/allocation_donut.dart`): switcher Donut / Bars / Treemap (ikon Phosphor chart-donut e152... lihat kode: donut 0xeaa6, bars 0xe152, squares-four 0xe464 sebagai pengganti treemap), treemap squarify, pilihan disimpan di shared_preferences (kunci `allocation_view`, dimuat di `main.dart` sebelum `runApp`), cross-fade 200 ms (mati saat reduce motion), legenda hanya di Donut.
- Portfolio: pagination 5 per halaman untuk Positions, Waiting orders dan History, tanpa pager bila <= 5 (`lib/widgets/pager.dart`: `Pager`, `page_items`, `clamp_page`; caret e138/e13a). Halaman disimpan di `_HomePageState` (bertahan saat reload dan ganti tab, di-clamp bila daftar menyusut). History tanpa batas 20; `history_groups` mengembalikan satu halaman dan judul hari diulang bila hari berlanjut. Tidak ada "Show more"/batas lama di Positions dan Waiting orders (yang ada hanya limit 20 di History).
- Files changed: `lib/widgets/{allocation_donut,pager,history}.dart`, `lib/features/home.dart`, `lib/main.dart`, `test/{allocation_donut,pager,history}_test.dart`, `DESIGN.md`, `MEMORY.md`.
- Open issues: kedua fitur belum dilihat di browser; panjang bar di Bars diskalakan ke batang terpanjang (bukan porsi dari total); empat nada tile masih konstanta lokal; Waiting orders belum didesain ulang (menunggu pilihan opsi A/B/C di `brand/revisions-orders.html`); belum di-commit.

## 2026-12-12 (lanjutan 10): Simulator satu monitor, glass untuk semua pop-up, perbaikan burung dialog hapus
- Simulator: monitor meja user kini menampilkan form, progres dan hasil (tombol Edit inputs, Run again, Replay di monitor; link "Last result" setelah edit); kamera dan tab Result dihapus (nav: Your desk, Floor); layar dinding jadi heatmap pasar (hiasan). File baru `web/office3d/monitor.js`, `test/simulator_scene_test.dart`; ubah `index.html`, `office.js`, `desk.js`, `flat.js`, DESIGN.md. Bridge tidak berubah. Hanya dicek lewat screenshot headless; belum diuji klik/hover/replay/WebView/GPU. Server port 3000 menyajikan `build/web` lama dan perlu rebuild.
- Bug burung dialog hapus: painter menggambar sebesar lebar dialog (400 px) padahal slot 82 px dan tidak di-clip; kini lebar maks 112, rasio 205:160, `clipRect`, dialog `GlassDialogBody` yang scroll; tes mengukur rect (1280, 320, keyboard 300 px).
- Glass: semua pop-up melayang (dialog, sheet, menu, kalender, toast, popover bantuan chart, dialog Search/About/Delete/Wrong label/Compare) memakai helper `glass.dart` (62% surface, blur 18, tepi putih 12%; 92% saat high contrast). Helper baru: `GlassDialogBody`, `show_glass_date_picker`, `show_toast`. DESIGN.md: aturan "Floating pop-ups" ditulis sekali; PRODUCT.md diberi satu baris. Date picker Simulator ikut dikonversi; `glass_test.dart` memindai `lib/` untuk API terlarang (showDialog, AlertDialog, showSnackBar).
- Files changed: `lib/widgets/{glass,crying_bird,account,common,compare,sign_in,day_news,price_chart}.dart`, `lib/features/{settings,news,simulator}.dart`, `lib/main.dart`, `web/office3d/*`, tes terkait, `DESIGN.md`, `PRODUCT.md`, `MEMORY.md`.
- Open issues: pertanyaan untuk pemilik (heatmap dinding dipertahankan atau dihapus; robot tidak terlihat saat run kecuali di tab Floor; "Last result" setelah edit input); tooltip satu baris (~20 tempat) tetap solid karena Flutter Tooltip tidak bisa blur; kontras `primary_strong` dan `loss_text` di atas glass 62% tidak dijamin (hanya `ink`/`muted`); blur asli dan keyboard layar nyata belum diuji; agen Home (layout, tab Watchlist, Allocation di kanan) masih berjalan dan `home_test.dart` sedang tidak stabil.

## 2026-12-12 (lanjutan 11): layout Home, tab Watchlist, tinggi tetap 5 baris
- Home: gap kolom kiri/kanan 56 px (`column_gap`, rasio 3:2, satu kolom di bawah 900 px); panel Portfolio punya tab utama Portfolio dan Watchlist (kartu Watchlist dihapus; tab Watchlist: logo, ticker, nama, harga, perubahan, bintang, 5 per halaman, "See all", empty state "Browse all stocks"); teks panel diperbesar (tab utama 20, sub-tab dan baris 16, heading dan meta 14, konstanta khusus panel); hero: total 40, blok angka 264 px, Allocation rata kanan dengan `hero_gap` 32 px, donut tumbuh 150 sampai 220 px, menumpuk di bawah 570 px; area daftar tiap tab setinggi 5 baris (`ReservedRows` di `pager.dart`; baris: Positions 60/76, Waiting 64, Watchlist 60, History 62/80 + judul hari 40) sehingga pager tidak melompat. State (tab, sub-tab, 4 penghitung halaman) di `_HomePageState`.
- Files changed: `lib/features/home.dart`, `lib/widgets/{allocation_donut,pager,history,common,label_value}.dart`, `lib/theme.dart`, `test/{home,pager}_test.dart`, `test/home_layout_test.dart` (baru, memuat Inter asli), `DESIGN.md`, `MEMORY.md`. 328 tes lolos, analyze bersih.
- Open issues: belum dilihat di browser (keseimbangan visual, legenda donut melebar di 1100 dan 1920, baris History 80 px di HP); di 1280 kolom kiri hanya sekitar 574 px, sedikit di atas ambang 570 px (jendela lebih sempit menumpuk hero); keadaan signed-out menampilkan panel "Watchlist" biasa tanpa tab; Enter/fokus keyboard pada tab tidak diuji (hanya semantik); total di atas sekitar 1 juta dolar mengecil/membungkus; pilihan desain Waiting orders belum diambil; semua perubahan belum di-commit.

## 2026-12-12 (lanjutan 12): tombol Sell dan Sell all di /trade dihapus
- Kartu "Your position" di `/trade` kini hanya menampilkan angka; `PositionCard` menerima `on_sell`/`on_sell_all` opsional (tombol hanya tampil bila keduanya ada, dipakai halaman saham). Plumbing `on_sell` dihapus dari `TradeContext`, `TradePosition` dan `trade.dart`. Tes baru di `trade_test.dart` memeriksa tidak ada Sell/Sell all di `/trade` tetapi ada di halaman saham; DESIGN.md diperbarui.
- Files changed: `lib/widgets/{trading,trade_context}.dart`, `lib/features/trade.dart`, `test/{trade,trade_context}_test.dart`, `DESIGN.md`, `MEMORY.md`.
- Open issues: `test/tmp_probe_test.dart` adalah file sementara agen (bukan untuk di-commit, hapus bila masih ada).

## 2026-12-12 (lanjutan 13): Sell dan Sell all di halaman saham dihapus
- Kartu "Your position" (halaman saham dan /trade) hanya menampilkan angka; `PositionCard` kehilangan parameter `on_sell` dan `on_sell_all`. Satu-satunya jalan menjual kini tombol Sell di bar Buy/Sell halaman saham (Sell di Home, baris Positions, /trade dan kartu posisi sudah dihapus). Tes `trade_test.dart` diperbarui. 384 tes lolos, analyze bersih.
- Files changed: `lib/widgets/trading.dart`, `lib/features/stock_detail.dart`, `test/trade_test.dart`, `DESIGN.md`, `MEMORY.md`. Belum di-commit.
- Open issues: Stop-loss "Set as stop order" tetap membuka tiket jual; tanpa tombol Sell di bar, user tanpa saham tidak punya jalan lain menjual selain bar itu.

## 2026-12-12 (lanjutan 14): status hero dan Waiting orders ringkas
- Hero Home: baris status dipecah jadi Invested, Market status, Last session (bila data sesi lama) dan Prices ("IEX, 15:59 NY"), `LabelValue` kini `FittedBox` satu baris (tidak membungkus) dengan padding vertikal 3.
- Waiting orders: tabel lebar baru muncul dari 940 px padahal kolom kiri Home hanya sekitar 570 sampai 800 px, jadi di laptop user melihat baris bertumpuk ala HP. Ditambah tabel ringkas untuk 540 sampai 940 px (Est. value di bawah Trigger, Cancel ikon X); di bawah 540 px tetap bertumpuk.
- Files changed: `lib/features/home.dart`, `lib/widgets/{label_value,waiting_orders}.dart`, `DESIGN.md`, `MEMORY.md`. Hanya `dart analyze` yang dijalankan; tes TIDAK dijalankan (permintaan pemilik, usage terbatas).
- Open issues: tes lama yang mengharapkan tampilan bertumpuk di lebar 540 sampai 940 (mis. `waiting_orders_test.dart`, `pager_test.dart`, `home_test.dart`) kemungkinan perlu disesuaikan; strip status pasar di atas tabel pada HTML ("Market closed, Opens in 38 h 12 min") belum ada di aplikasi; belum dilihat di browser; belum di-commit.

## 2026-12-12 (lanjutan 15): Waiting orders, nav HP, kolom 1 month
- Waiting orders: kolom Stock kini lebar tetap (156 px, 124 px di tabel ringkas) dan kolom Distance yang fleksibel menyerap sisa ruang, sehingga Trigger dan Distance tidak kejepit; baris HP disederhanakan jadi empat baris (saham + nilai, "Buy Limit, 10 shares at $118.50", jarak + bar, Placed + Cancel), tinggi 152 px (sebelumnya 184).
- Nav bar HP: Home, Markets, News, Simulator (`_phone_tabs = [0, 1, 2, 5]`); Sectors, Watchlist dan Check ada di laci "More" (nama tetap "More", bukan "Others").
- Markets: judul kolom "1 month" menjadi "1M" (label semantik "1 month") di layar sempit supaya tidak 2 baris di Samsung S23.
- Files changed: `lib/main.dart`, `lib/features/stocks.dart`, `lib/widgets/waiting_orders.dart`, `test/{app,home}_test.dart` (tooltip yang diharapkan hilang: Watchlist, bukan News). Hanya `dart analyze`; tes tidak dijalankan.
- Open issues: tinggi tetap 5 baris Waiting orders di HP (760 px) dan tes `waiting_orders_test.dart`/`pager_test.dart` yang mengasumsikan baris 184 px perlu disesuaikan; belum dilihat di browser atau perangkat; belum di-commit.

## 2026-12-12
- Waiting orders phone row now follows option A of `brand/revisions-orders.html`: Order / Qty / Trigger (or Price) pairs instead of one sentence; row height 176 -> 180.
- Main panel background changed from `shell` (#070708) to `background` (#0E0E10) as in the HTML mock; sidebar stays `shell`.
- Files: `frontend/volty_app/lib/widgets/waiting_orders.dart`, `lib/main.dart`, `test/waiting_orders_test.dart`.
- Open: `waiting_orders_test.dart` "on Home at 1920: cancel through Paper" failed before this change too; not looked into.
- Follow-up: user saw no change because the left Home column is only ~570-890 px, so the old 940 px wide table never showed. Replaced the fixed-width wide and compact tables with one proportional grid (flex 17/15/5/10/13/11 like the HTML mock) from 540 px up; Cancel is icon-only below 760 px. Removed the compact-only constants. Tests: `waiting_orders_test.dart`, `pager_test.dart` updated (Cancel icon count). Not yet seen in a browser; not committed.

## 2026-12-12 (Queued)
- Waiting orders: market orders now show a dim "Queued" (option A3 in `brand/revisions.html`) instead of "Fills at the next open/price"; drops the moon icon. Placed removed from the desktop Type column. Added Waiting orders section to `brand/revisions.html`.
- Files: `lib/widgets/waiting_orders.dart`, `test/waiting_orders_test.dart`, `brand/revisions.html`.
- Open: `app_test.dart` menu test fails (HP nav tabs, not this change); not committed.

## 2026-12-12 (CORS PATCH, hero HP)
- Backend CORS now allows PATCH, so the username change (`PATCH /auth/me`) passes the preflight; test added. Needs an `api` container rebuild.
- Home on phone: status rows under Total portfolio span the full width, aligned with Allocation. Phone tabs test updated.
- Files: `backend/api/main.py`, `backend/tests/test_auth.py`, `lib/features/home.dart`, `test/app_test.dart`.

## 2026-12-12 (stock page HP)
- Stock detail on phone: the bottom icon nav is gone (`Shell.hide_nav`), the Buy/Sell bar now sits at the bottom edge with safe-area padding. Leaving the page is via the back button; More drawer is not reachable from there.
- Files: `lib/main.dart`, `lib/features/stock_detail.dart`, `test/{app,trade}_test.dart`.
- Open: not seen in a browser; not committed.
- Stock page HP follow-up: Buy/Sell now sit inside the same glass blur bar as the normal nav (`GlassBar` moved to `lib/widgets/glass_bar.dart`, used by `Shell` and `stock_detail.dart`) instead of a flat bar. Not committed.

## 2026-12-13 (solid surfaces)
- `GlassSurface` is now solid by default (opaque, no blur); `glass: true` keeps the glass. Only search suggestions (`search.dart`, `common.dart` autocomplete) opt in. Mobile nav bar, Buy/Sell bar (`GlassBar`) and stock carousel (`market.dart`) untouched.
- Files: `lib/widgets/glass.dart`, `lib/widgets/search.dart`, `lib/widgets/common.dart`.
- Open: not seen in a browser; tests not rerun (analyze is clean); not committed.

## 2026-12-16 (pitch slides)
- Added `experiment/slides.html`: 15-slide startup-pitch deck for the final project, only the `main_colab.ipynb` headline-sentiment pipeline (data, prep, 5 models, results, error analysis, generalisation, Alpaca rule v4, decision) plus system architecture and tech stack. Follows DESIGN.md (dark, one violet, Inter, no cards or dividers). Keys: arrows, F fullscreen, P print to PDF.
- Files: `experiment/slides.html`.
- Open: team member names are not on the title slide; numbers copied from `main_colab.ipynb` outputs and `REPORT.md` sections 12.x; not committed.

## 2026-12-16 (slides rebuilt to the report structure)
- `experiment/slides.html` rebuilt: 21 slides in the order of `documents/Deep Learning Report.pdf` (problem, dataset, preprocessing, model, experiment plan, implementation with architecture and tech stack, results, limits, conclusion, references), with the latest headline-trained results. Text replaced by icons, bars and diagrams; charts draw once, numbers count up. Added train/val/test per model and a model x dataset scorecard (headline, PhraseBank, Twitter, FiQA, Alpaca).
- Font: same `Inter.ttf` as the app, now pinned to the text cut (opsz 14), tabular figures only on numbers, letter-spacing from the app's `tracking()` formula. Before, global tabular figures and optical sizing made it look different.
- Files: `experiment/slides.html`. Open: `slides.html?still` turns animation off (for screenshots); E-trained models have no headline-test or Alpaca scores except DeBERTa (not run); not committed.

## 2026-12-20 (Simulator page removed)
- Simulator page, `/simulator` route, nav entry, Home "Simulate these positions" button, `Paper.simulator_holdings` and the Learn blurb are gone. Watchlist replaces Simulator in the phone bottom bar (`_phone_tabs = [0,1,2,4]`); Check is tab 5, `settings_tab` is 6, `destination_icons` lost `routing-2`. Glass test updated for solid-by-default surfaces.
- Files: `lib/main.dart`, `lib/widgets/brand.dart`, `lib/features/{home,learn}.dart`, `lib/data/paper.dart`, deleted `lib/features/simulator.dart` + `test/simulator_scene_test.dart`, tests `{app,home,pager,glass}_test.dart`.
- Open: `widgets/office3d*.dart`, `web/office3d/`, and backend simulate endpoints are now unused; `web/office3d/index.html` has an uncommitted `<base>` line that is not from this change. Full `flutter test` passes (374). Not committed.

## 2026-12-20 (web deploy workflow)
- Added `.github/workflows/deploy-web.yml`: on push to main (frontend changes) builds Flutter web with `API_URL=https://volty-api.duckdns.org`, adds the SPA rewrite `vercel.json`, deploys `build/web` with the Vercel CLI. Needs secrets `VERCEL_TOKEN`, `VERCEL_ORG_ID`, `VERCEL_PROJECT_ID`.
- Open: not committed or run yet; Vercel project must not also build from Git (set Ignored Build Step to `exit 0` or disconnect Git).

## 2026-12-21 (audit fitur vs endpoint Alpaca)
- Hanya membaca kode: cocokkan daftar fitur broker (endpoint Alpaca) dengan isi app. Sudah ada: grafik candlestick harian (1W/1M/3M) dan 5 menit, top gainers/losers, ticker tape, watchlist, order market/limit/stop, antrean order, riwayat, portofolio, jam bursa dan status buka/tutup, berita dan sentimen, WebSocket internal (`/ws`). Belum: snapshot Alpaca, bid/ask, screener movers/most-actives Alpaca, WebSocket data Alpaca, `/v2/assets`, corporate actions, fundamental, earnings, IDR, kripto, kurva ekuitas.
- Tidak ada file kode diubah.

## 2026-12-21 (Most active, bid/ask, chart 6M/1Y/5Y, dividen dan split, kurva ekuitas)
- Backend: migrasi 0008 (`quotes_latest`, `corporate_actions`); worker mengisi bid/ask di poll harga dan dividen/split via Alpaca `corporate-actions` (job harian 06:00 NY + saat start); API `GET /stocks/{t}/quote`, `/stocks/{t}/dividends`, `/calendar/dividends`, `/paper/equity` (dihitung dari `paper_trades` + `prices_daily`, `core/equity.py`), `live-prices` kini memuat `volume`. Key Alpaca tetap hanya di worker.
- Frontend: Most active di Markets > Movers, bid/ask dan "Dividends and splits" di halaman saham, tab Dividends di Markets, grafik nilai portofolio di Home, rentang chart 6M/1Y/5Y (data harian dimuat 5 tahun).
- Diuji: Alpaca free plan (screener, snapshot, quote, corporate-actions OK; WebSocket IEX hanya 30 simbol, 405 di atasnya). Migrasi naik-turun-naik dan semua query baru dicoba di Postgres 16 sementara. Backend 201 tes lolos, Flutter 378 lolos, `flutter analyze` bersih. Tampilan belum dilihat di browser.
- Files: `backend/{db/versions/0008*,core/equity.py,worker/{corporate_actions,live_prices,main}.py,api/{queries,ratelimit,main}.py,api/routers/{actions,live,paper}.py,tests/{test_api,test_market_extras}.py}`, `frontend/volty_app/lib/{data/{live,paper}.dart,widgets/{stock_extras,price_chart,compare}.dart,features/{home,movers,stocks,stock_detail}.dart}`, tests `{extras_mock,markets,home,home_layout,chart,app}_test.dart`, ERD.md, ARCHITECTURE.md.
- Open: belum di-commit; migrasi jalan otomatis saat api start; worker harus di-restart supaya bid/ask dan dividen terisi. Most active memakai volume IEX (sebagian kecil volume pasar). Perluasan emiten (NASDAQ/NYSE/ETF) belum dikerjakan: pipeline sentimen/forecast dibuat untuk 50 saham.

## 2026-12-21 (perluasan emiten dibatalkan, kembali ke 50 saham)
- User memutuskan tetap 50 saham. Commit da7cf66 (saham tambahan, Explore, browse) di-revert (2e628bd); pekerjaan penggabungan Markets yang belum di-commit dibuang (cadangan diff ada di scratchpad sesi, bukan di repo). Kode kembali sama dengan 6de1199: Most active, bid/ask, 6M/1Y/5Y, kalender dividen, kurva ekuitas tetap ada.
- Database lokal: 535 saham tambahan dan 661.189 baris `prices_daily`-nya dihapus, migrasi diturunkan ke 0008 sebelum kode dikembalikan (tanpa itu api gagal start karena revisi 0009 hilang). Tidak ada order/posisi user di saham tambahan.
- Open: revert belum di-push (remote masih berisi da7cf66); container api/worker lokal dibangun ulang dari kode ini.

## 2026-12-21 (halaman Portfolio dan Calendar)
- Sidebar jadi Home, Portfolio, Markets, News, Sectors, Watchlist, Calendar, Check (`settings_tab` 8, tab HP `[0,2,3,5]`). Tab Dividends di Markets dihapus; kalendernya pindah ke Calendar.
- Backend: migrasi 0009 `earnings_calendar`; `worker/earnings.py` (Finnhub per saham, thread saat start + 06:15 NY, ~4-5 menit per run karena jeda dan latensi); `worker.calendar.market_notes` (libur dan penutupan lebih awal NYSE); `GET /calendar/events` menggantikan `/calendar/dividends`; `core/performance.py` + `GET /paper/performance` (win rate, profit factor, hari terbaik/terburuk, drawdown, laba per saham).
- Frontend: `features/portfolio.dart`, `features/calendar.dart`; label sumbu kurva ekuitas dalam dolar utuh karena "$100,000.00" terpotong dua baris.
- Diuji: backend 196 tes lolos, Flutter 386 lolos; migrasi, job earnings (58 tanggal, 49 dari 50 saham), events, dan performance di Postgres 16 sementara; kedua halaman dilihat di localhost:3000 dengan data akun nyata.
- Open: belum di-commit. Web dibuka dengan hash routing, jadi buka halaman lewat sidebar (alamat /portfolio langsung membuka Home). Info pemakaian memori: build Docker dan web sebaiknya satu per satu.

## 2026-12-21 (burung terbang di grafik Home dan Portfolio)
- `Chart` punya opsi `bird`: burung (`paint_bird`) terbang di ujung garis, miring mengikuti kemiringannya (±40°), mengepak selama garis digambar lalu meluncur diam. Dipakai di `MarketTrend` (Home) dan `EquityCurve` (Portfolio); grafik sentimen tidak (garisnya naik-turun melewati nol).
- Files: `widgets/charts.dart`, `widgets/pulse.dart`, `widgets/stock_extras.dart`.
- Diuji: `flutter analyze` bersih. Open: belum dilihat di browser, ukuran burung (`scale = 0.55`) dan offset di `paint_flyer` mungkin perlu disetel; belum di-commit.

## 2026-12-21 (grafik burung: gabungan opsi A dan E)
- User memilih A (jejak angin) + E (hinggap) dari `app/chart-options.html` (mockup 5 opsi, hanya referensi). `Chart(bird: true)` kini: garis memudar di pangkal dengan cahaya lembut (`paint_bird_line`), area gradien, burung mengepak (amplitudo ×1,4, periode 140 ms, jam linear `time`), goresan angin, label nilai yang ikut terbang; lalu mendarat (badan lurus, sayap berhenti), garis putus-putus jatuh ke dasar dan balon nilai akhir + selisih. Animasi 2,2 dtk. `Chart.delta` opsional untuk teks selisih (Portfolio: persen; Market: "since <tanggal>").
- Files: `widgets/charts.dart`, `widgets/stock_extras.dart`, `app/chart-options.html`.
- Diuji: `flutter analyze` bersih, 387 tes lolos, dilihat di localhost:3000 (Portfolio, saat terbang dan setelah mendarat). Open: chart Market di Home belum dilihat ulang; belum di-commit.

## 2026-12-21 (opsi layout halaman Portfolio)
- Mockup HTML 4 arah di `app/portfolio-options.html` (A kartu ikon, B bento, C laporan, D tab); angka Kinerja adalah contoh karena akun belum punya penjualan. Belum dipilih; `features/portfolio.dart` belum diubah.
- Catatan: mockup memakai `--hint` #8A8A95 (bukan #6E6E78 milik app) supaya label kecil lolos kontras; Inter tetap karena ditetapkan di DESIGN.md (temuan font dari hook dianggap tidak relevan).
- Open: menunggu pilihan user, lalu implementasi di Flutter.

## 2026-12-21 (Portfolio opsi B dirapikan sesuai DESIGN.md)
- User suka B (bento) tapi bilang masih menentang DESIGN.md. Dibuat ulang di `app/portfolio-b.html` (mockup, dibuka lewat server lokal dari folder `app` supaya font Inter dari `assets/fonts` terbaca): tanpa kartu/garis/pil/gauge, dua kolom 3:2, ukuran 13/15/17/22/28 (+40 hero), bobot 400/450/500, ikon Solar duotone dari `assets/icons` (mask), Allocation dengan tab teks Donut/Bars/Treemap, Positions 5 per halaman dengan pager, grafik A+E dengan grid dan baris hover.
- Keputusan yang masih menunggu user: (1) glow dan burung di grafik vs aturan "no glow" di DESIGN.md, (2) ikon di label empat angka utama, (3) DESIGN.md belum mencatat halaman Portfolio dan Calendar.
- Files: `app/portfolio-b.html`. `portfolio-options.html` (4 opsi lama) tetap sebagai catatan. `features/portfolio.dart` belum diubah.

## 2026-12-21 (Portfolio B ringkas dan interaktif)
- Revisi dari `portfolio-b.html` jadi `app/portfolio-b2.html` (mockup, buka lewat server lokal dari folder `app`): lebih ringkas (jarak 28 px, baris 48 px, grafik 190 px, dua kolom 3:2 dengan grafik dan Performance di kiri, Allocation dan Best/Worst di kanan), ikon goresan tanpa latar (ikon duotone Solar punya lingkaran/kotak di belakangnya, jadi tidak dipakai di isi halaman; sidebar tetap ikon app), hijau/merah hanya di angka untung rugi (token `gain_text`/`loss_text` sudah dipakai sejak awal, jadi yang dikurangi adalah pemakaiannya).
- Input pengguna di mockup: tab 1W/1M/3M/All, tombol tanggal dengan kalender kaca (hanya hari bursa), tab Positions/History/Profit by stock, filter All/Gainers/Losers dan All/Buys/Sells (tab teks, bukan chip), kolom cari (inset well), urut lewat judul kolom, pager 5 baris. Rentang tanggal mengubah grafik dan History. Statistik Kinerja tidak ikut rentang (data contoh tetap).
- Open: user belum memutuskan menerapkan ke `features/portfolio.dart`; backend `GET /paper/performance` dan `/paper/equity` belum punya parameter rentang tanggal, jadi filter tanggal di app asli butuh perubahan API. History butuh endpoint daftar order/fill (cek yang dipakai Home). Pengecualian glow/burung dan baris 48 px (DESIGN.md bilang 60) perlu dicatat di DESIGN.md.

## 2026-12-21 (sayap burung terus bergerak)
- Setelah mendarat burung di grafik dulu diam; sekarang sayapnya mengepak pelan terus (periode 520 ms, amplitudo ~19°) lewat Ticker di `_ChartState` (`widgets/charts.dart`, `clock` dikirim ke painter lewat `repaint`). Tanpa animasi sistem tidak ada Ticker dan burung diam. Mockup `portfolio-b2.html` memakai simbol `bird-idle` untuk hal yang sama.
- DESIGN.md menulis "No looping decoration on the data pages" tapi juga tidak suka "Characters that sit still"; kepakan ini perlu dicatat sebagai pengecualian bersama glow burung.
- Diuji: analyze bersih, 387 tes lolos, web dibuild ulang di localhost:3000 dan beberapa frame setelah mendarat terlihat berbeda. Belum di-commit.

## 2026-12-21 (kedua sayap mengepak)
- Sebelumnya hanya sayap dekat yang bergerak. `paint_bird` (`widgets/trade_bird.dart`) kini memutar sayap jauh juga (0,85 dari sudut sayap dekat, poros di pangkal (138,148)); ini berlaku di semua tempat yang memakai `paint_bird` (grafik, pengiriman order, hop di wizard trade). Mockup `portfolio-b2.html` ikut (animateTransform di sayap jauh).
- Diuji: analyze bersih, 387 tes lolos, web dibuild ulang di localhost:3000; frame setelah mendarat memperlihatkan kedua sayap dengan sudut berbeda (burung kecil di screenshot). Belum di-commit.

## 2026-12-21 (desain portfolio-b2 diterapkan ke portfolio.dart)
- `features/portfolio.dart` ditulis ulang mengikuti `portfolio-b2.html`: judul + tab 1W/1M/3M/All + tombol tanggal (dua kalender kaca berurutan, From lalu To, hanya hari bursa); dua kolom 3:2 (kiri: total, Cash/Invested/Unrealized/Realized, grafik `EquityChart` 190 px, Performance; kanan: `Allocation` dan Best and worst); lalu tab Positions/History/Profit by stock dengan filter (All/Gainers/Losers + kolom cari, All/Buys/Sells), urut lewat judul kolom, baris 48 px, pager 5 baris. Nilai total/Invested/Unrealized memakai `Portfolio` dari home.dart (harga live, sama dengan Home).
- Baru: `widgets/stroke_icon.dart` (`StrokeIcon`, ikon garis tanpa latar lewat flutter_svg); `EquityChart` dipisah dari `EquityCurve` di `widgets/stock_extras.dart` (menerima `from`/`to`).
- Rentang tanggal dan filter dikerjakan di klien: `/paper/equity` mengembalikan semua titik, `/paper/trades` dan `/paper/orders` dimuat sekali; tanpa perubahan backend. Statistik Performance dan Profit by stock tidak ikut rentang (data dari `/paper/performance` seluruh periode). "Biggest drop" disembunyikan kalau 0.
- Tes: `pages_test.dart` diperbarui (teks baru, tab Profit by stock) dan satu tes baru untuk rentang, filter, cari, History; 388 tes lolos, analyze bersih; dilihat di localhost:3000 (kalender dua langkah dan tab History jalan).
- Open: DESIGN.md belum diperbarui (halaman Portfolio/Calendar, baris 48 px, glow+burung+kepakan permanen, ikon garis). Belum di-commit.

## 2026-12-21 (perataan tab dan judul di Portfolio, Markets, stock detail)
- Baris tab teks menjorok 10 px dari judul dan isi (padding `TextTab`). Widget baru `TabsEdge` (`widgets/common.dart`) menggeser baris tab 10 px ke kiri; `FilterStrip` melakukannya sendiri. Dipakai di Markets (All stocks/Movers dan filter sektor), Movers, Calendar, News (sentimen dan chip sektor), grafik harga/intraday/compare di stock detail, tab News/Price range/Stop-loss, dan pilihan di tab Price range. Grup tab di ujung kanan (Likely range, MA dan info di atas grafik) digeser 10 px ke kanan. `side_tab_inset` dihapus karena isi tab kini tidak perlu menjorok.
- Judul Portfolio turun ±4 px karena baris kontrol 44 px; sekarang `Align(heightFactor: 34/44)` supaya tinggi baris sama dengan judul halaman lain. "Your position" diberi `pt-2.5` supaya sejajar dengan baris tab grafik di sebelahnya.
- DESIGN.md: bullet baru "Tab rows share the content edge". Diuji: analyze bersih, 388 tes lolos, dilihat di localhost:3000 (Markets, Portfolio, AAPL). Belum di-commit.

## 2026-12-21 (isi tabel Markets dan Movers sejajar dengan tab)
- Setelah tab digeser ke tepi judul, isi tabel di bawahnya masih menjorok (bintang +16 px karena area ketuk 48 px, kolom "#" di Movers +10 px). `StockRow` (`features/stocks.dart`, juga dipakai Watchlist dan Sectors) dan `_RankTable` (`features/movers.dart`) kini memakai `bleed(..., 10)` dengan padding dalam 10, judul kolom tanpa padding, dan bintang digeser -14 px lewat `Transform.translate`. Catatan "All high compared..." tidak lagi diberi padding.
- Jangan jalankan `dart format` di file lib: lebar baris repo bukan 80 dan hasilnya menulis ulang seluruh file.
- Diuji: analyze bersih, 388 tes lolos, dilihat di localhost:3000 (Markets dan Movers). Watchlist dan Sectors memakai baris yang sama tapi belum kulihat. Belum di-commit.

## 2026-12-21 (tinggi baris tab kedua di Markets dan Movers)
- Baris tab papan Movers (Top gainers, Most volatile, ...) lebih rendah ±9 px daripada filter sektor di All stocks karena `board()` di `features/movers.dart` memakai `Panel` (padding atas 12 px). Sekarang `Material(type: transparency)` tanpa padding; kedua baris tepat di y=213 pada layar 1568 px. Diuji: 388 tes lolos, dilihat di localhost:3000. Belum di-commit.
- Catatan alat: klik koordinat di browser kadang meleset karena aplikasi memulihkan rute terakhir (Portfolio) setelah dimuat; `location.hash = '#/stocks'` lewat javascript_tool lebih andal untuk pindah halaman.

## 2026-12-21 (View portfolio, ungu seragam, opsi Calendar)
- Setelah order, tombol "View portfolio" di `widgets/order_ticket.dart` (`view_portfolio`) sekarang membuka `/portfolio`, bukan Home (`/`). Tes `trade_test.dart` diperbarui (cek tab Positions, bukan "Total portfolio").
- Ungu: tile logo di sidebar (`AppMark`) sudah persis `primary` #5B2C9E (diukur dari screenshot). Yang berbeda adalah aset lain: favicon, ikon PWA (`web/icons/*`), `manifest.json` theme_color, `brand/*.svg` dan HTML, serta adegan 3D `web/office3d` memakai #5E35B1 dan #9D7BEA. Semuanya disamakan ke #5B2C9E dan #A87FE6 (soft #1F1338); PNG dirender ulang dari SVG lewat Chrome headless (ukuran dan posisi burung sama dengan yang lama). DESIGN.md: bullet "One violet family everywhere". `web/office3d/index.html` juga memuat perubahan `<base href>` milik user yang belum di-commit.
- Opsi redesain Calendar: `app/calendar-options.html` (mockup interaktif, data contoh): A agenda dengan tanggal di kiri, B kalender bulan + agenda hari, C pekan per sesi, D radar kepadatan + dua kolom. Belum dipilih; `features/calendar.dart` belum diubah.
- Open: belum di-commit; web perlu di-build ulang agar favicon dan perbaikan View portfolio terlihat.

## 2026-12-21 (Calendar opsi E)
- `app/calendar-options.html` kini punya opsi E: radar kepadatan (D) di atas, grid bulan + agenda hari (B) di bawah, dengan tab "Calendar / Agenda" yang pindah ke tampilan A. Rentang, filter, dan kolom cari dibagi di kedua tampilan; klik batang radar memindahkan grid ke bulannya. Diuji di browser (klik batang 13 Jan membuka Jan 2027; pindah ke Agenda dengan pencarian "gs" tetap tersaring).
- Open: menunggu keputusan user untuk menerapkan E ke `features/calendar.dart`; butuh `/calendar/events` dengan `from`/`to` (grid bulan) dan penyimpanan pilihan tampilan lewat `shared_preferences`.

## 2026-12-22 (Calendar E + A diterapkan ke Dart)
- `features/calendar.dart` ditulis ulang: tab "Calendar / Agenda" (pilihan disimpan di `shared_preferences`, kunci `calendar_view`, default Calendar). Calendar = `_Radar` (batang kepadatan, CustomPainter) + `_MonthGrid` + panel hari terpilih + "Coming up"; Agenda = daftar per hari dengan gutter tanggal. Filter, rentang 7/30/90 hari, dan kolom cari dibagi kedua tampilan. Server hanya dipanggil sekali dengan `days=90`; rentang dan filter dikerjakan di klien, jadi backend tidak berubah. Baris acara memakai `bleed` dan ikon `StrokeIcon` baru (earnings, split, closed, clock); di bawah 440 px acara ditumpuk di bawah saham.
- Tes: `pages_test.dart` diperbarui (agenda memakai pref `agenda`, test baru untuk tampilan Calendar dan toggle, tanpa overflow di 320/900/1600 px); catatan: `find.byTooltip` tidak menemukan Tooltip di proyek ini, pakai `byWidgetPredicate`. 392 tes lolos, analyze bersih, dilihat di localhost:3000 dengan data nyata (kedua tampilan).
- Open: tanggal lampau tidak punya data karena endpoint hanya mengembalikan hari ini ke depan; grid menampilkan hari lampau bulan berjalan dalam warna redup tanpa acara. Belum di-commit.
