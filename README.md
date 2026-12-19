<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="app/brand/volty-logo-dark.svg">
  <img src="app/brand/volty-logo.svg" alt="volty" width="320">
</picture>

**Understand the news and the risk behind 50 popular US stocks.**

[Open the app: voltyapp.vercel.app](https://voltyapp.vercel.app) · [Architecture](app/ARCHITECTURE.md) · [Experiment report](experiment/REPORT.md) · [Deployment](app/DEPLOY.md)

</div>

---

## What is volty

volty is built for Indonesian retail investors who buy US stocks. It collects news headlines, scores their sentiment with a **DeBERTa-v3-base** model that we fine-tuned ourselves, and feeds that score into **Chronos-2** (zero-shot) to forecast daily **volatility** 1 to 21 trading days ahead. From that forecast the app shows price ranges, a *smart stop-loss*, and a portfolio simulation.

| Feature | What it does |
|---|---|
| **Headline Check** | Paste one English headline and get a label (negative, neutral, positive) with probabilities |
| **Today's News** | News for 50 stocks, with a sentiment score per headline and per stock, refreshed every 30 minutes |
| **Volatility and price range** | Price range for 1 to 63 days at 80% or 95% confidence, plus a volatility meter |
| **Smart Stop-Loss** | Three stop levels (conservative, moderate, aggressive) from the forecast volatility, and the chance the stop is hit |
| **Portfolio simulator** | Monte Carlo (block bootstrap) with a fan chart, VaR, CVaR, max drawdown, and a backtest mode |
| **Practice account** | 100,000 USD of virtual money; market, limit, and stop orders matched against 5-minute prices |
| Also | Watchlist, movers, sectors, a learning page, Google sign-in |

> volty is not investment advice and does not place real orders.

The app interface and the design documents in `app/` are written in Indonesian. The experiment report and notebooks are in English.

---

## Architecture

A *modular monolith* that runs as two processes from one codebase, `api` and `worker`. PostgreSQL stores the data, serves as the job queue, and carries events (`LISTEN/NOTIFY`). There is no Redis or Kafka.

```mermaid
flowchart TB
    subgraph Client
        web["Flutter web (Vercel)"]
        apk["Android APK"]
    end

    web -- "HTTPS (REST) + WebSocket" --> proxy
    apk -- "HTTPS (REST) + WebSocket" --> proxy

    subgraph Server["Server (Docker Compose)"]
        proxy["Caddy / Cloudflare Tunnel<br/>HTTPS"]
        api["api (FastAPI)<br/>REST, WebSocket hub,<br/>Headline Check, Stop-Loss"]
        worker["worker (APScheduler)<br/>news, prices, daily job,<br/>Chronos-2, simulations"]
        db[("PostgreSQL<br/>data, job queue, events")]
        proxy --> api
        api <--> db
        worker <--> db
    end

    worker --> alpaca["Alpaca News + 5-minute prices"]
    worker --> finnhub["Finnhub (news fallback)"]
    worker --> yf["yfinance (daily prices)"]
```

**Who does what**

- **`api`** answers requests as fast as possible: reading data, Headline Check (DeBERTa inference), stop-loss, and forwarding events to clients over WebSocket. Anything that takes more than about a second is not done here.
- **`worker`** does everything heavy or scheduled. If the worker is busy, the API stays responsive.

**Worker schedule**

| Job | When | What |
|---|---|---|
| News | every 30 minutes | fetch new headlines, score them with DeBERTa, compute the 8-hour live sentiment |
| Live prices | every minute while NYSE is open | 5-minute bars for display and the practice account |
| Daily job | 09:00 New York time | close the daily sentiment, compute volatility, run Chronos-2 for all 50 stocks |
| Catch-up | when the worker starts | fill in news, prices, and forecasts that were missed |

**Stack:** Flutter (web and Android), FastAPI, PostgreSQL 16, Docker Compose, Alembic, PyTorch + Transformers, Chronos-2 (`amazon/chronos-2`).

More detail (in Indonesian): [`ARCHITECTURE.md`](app/ARCHITECTURE.md) (data flow, tables, deployment), [`PLAN.md`](app/PLAN.md) (business logic and formulas), [`PRD.md`](app/PRD.md) (API contract), [`ERD.md`](app/ERD.md) (database).

---

## Pipeline

```mermaid
flowchart LR
    A["Headlines<br/>Alpaca / Finnhub"] --> B["Clean, assign sentiment day<br/>(09:00 NY cutoff)"]
    B --> C["Per-stock relevance<br/>and dedup"]
    C --> D["DeBERTa-v3<br/>s = p_pos - p_neg"]
    D --> E["Daily summary<br/>S and N per stock"]
    E --> F["Chronos-2<br/>target ln sigma,<br/>covariate S"]
    P["yfinance prices"] --> G["Daily volatility sigma"]
    G --> F
    F --> H["sigma_hat = kappa x exp(q50)"]
    H --> I["Price range,<br/>stop-loss, simulator"]
```

A headline's sentiment is `s = p_pos − p_neg` (between −1 and 1). `S` is the daily average per stock and `N` the number of headlines. Chronos-2 forecasts **ln σ**, so `exp(q50)` is a median and always sits below the mean. A single scale factor **κ**, refitted every week on the last 60 trading days, corrects for that.

---

## Sentiment model experiment: `experiment/main_colab.ipynb`

This notebook trains and compares five models for classifying financial headline sentiment (negative, positive, neutral). It is designed for Google Colab with a GPU.

```mermaid
flowchart LR
    subgraph Prep["Preprocessing"]
        direction TB
        P1["4 sources<br/>Mendeley, SentFin,<br/>Investing.com, Canadian"] --> P2["Unify columns<br/>text, sentiment"]
        P2 --> P3["Text cleaning<br/>html, urls, mentions,<br/>cashtags, emoji"]
        P3 --> P4["Drop empty,<br/>contradicting labels,<br/>duplicates"]
        P4 --> P5["Labels<br/>neg 0, pos 1, neu 2"]
        P5 --> P6["Stratified split<br/>70 / 15 / 15"]
    end
    subgraph Train["Training (5 models)"]
        direction TB
        T1["Tokenize<br/>truncate to 64 tokens,<br/>dynamic padding"] --> T2["Fine-tune<br/>AdamW, lr 2e-5, 5 epochs,<br/>weighted CE + label smoothing"]
        T2 --> T3["Keep epoch with best<br/>validation macro-F1"]
    end
    subgraph Eval["Evaluation"]
        direction TB
        E1["Test split<br/>macro-F1, report,<br/>confusion matrix"] --> E2["Per-source scores"]
        E2 --> E3["Extra sets<br/>PhraseBank, Twitter,<br/>FiQA, 150 Alpaca headlines"]
    end
    Prep --> Train --> Eval
```

### 1. Preprocessing

1. **Load four sources.** Mendeley (only the first 10,957 headlines; the rest are generated paraphrases with unreliable labels), SentFin, Investing.com, and Canadian. Each is reduced to two columns, `text` and `sentiment`, and the four are concatenated, keeping a `source` column for later per-source scores.
2. **Clean the text** (`clean_text`):
   - `html.unescape` first (`&amp;` becomes `&`)
   - remove URLs
   - normalize `@mentions` to `@user` and cashtags such as `$AAPL` to `$ticker`
   - drop the `#` from hashtags
   - remove stray spaces before punctuation and after `(`
   - convert emoji to their English names
   - collapse repeated whitespace and trim
3. **Remove bad rows.** Empty texts are dropped. Then headlines whose lowercase text appears with **different labels** are removed entirely, and the remaining **duplicates** (case-insensitive) are reduced to one copy.
4. **Encode labels.** `negative = 0`, `positive = 1`, `neutral = 2`. This order matters: the app reads the same mapping from the model's `config.json`.
5. **Split.** 33,108 headlines remain after cleaning, split 70% train, 15% validation, 15% test (4,967 test headlines), stratified by class, `random_state=42`. Class weights are computed from the train split only.

### 2. Training

Five models are fine-tuned with identical settings: `bert-base-uncased`, `yiyanghkust/finbert-pretrain`, `yiyanghkust/finbert-tone`, `roberta-base`, and `microsoft/deberta-v3-base`.

- **Tokenization:** each model's own tokenizer, truncation at 64 tokens, and padding per batch (`DataCollatorWithPadding`) instead of padding everything to 64.
- **Model head:** a 3-class sequence-classification head. The FinBERT repositories use an older file format, so they load with the plain BERT classes. FinBERT-tone already has a classifier ordered `[neutral, positive, negative]`, so its rows are reordered to our `[negative, positive, neutral]`.
- **Loss:** cross-entropy with **class weights** (`balanced`, so a rarer class counts more) and **label smoothing 0.1**, passed to the `Trainer` as a custom loss.
- **Settings:**

| Setting | Value |
|---|---|
| Learning rate | 2e-5 |
| Batch size | 32 |
| Epochs | 5, keep the epoch with the best validation macro-F1 |
| Optimizer | AdamW, weight decay 0.01 |
| Schedule | 10% warmup, then linear decay |
| Max length | 64 tokens |
| Seed | 45 (model initialization and data order) |

- **Model selection inside a run:** the model is evaluated on both the train and validation splits after every epoch. `load_best_model_at_end` restores the epoch with the highest validation macro-F1, and only that epoch is saved to `models/<model>_headlines_seed45_cw_ls0.1`, together with the tokenizer and a `history.json` of the per-epoch losses and scores for the training curves.

### 3. Evaluation

1. **Training curves:** train versus validation loss and macro-F1 per epoch, to check for overfitting.
2. **Test split:** every saved model predicts the 4,967 held-out headlines. The notebook prints a per-class classification report (precision, recall, F1) and plots macro-F1 and a confusion matrix per model.
3. **Per-source scores:** the four sources have very different label mixes, so one combined score can hide a weak source. Test macro-F1 is also reported for each source.
4. **Extra test sets** that are in none of the train or validation splits: PhraseBank, Twitter, FiQA (at several thresholds), and 150 hand-labelled Alpaca headlines from the app.
5. **Choosing the model:** by **validation** macro-F1, never by the test score.

**Results (headline test split):**

| Model | Validation macro-F1 | Test macro-F1 | Test accuracy |
|---|---|---|---|
| BERT-base | 0.8391 | 0.8394 | 0.8377 |
| FinBERT-pretrain | 0.8367 | 0.8420 | 0.8393 |
| FinBERT-tone | 0.8390 | 0.8410 | 0.8391 |
| RoBERTa-base | 0.8505 | **0.8533** | 0.8512 |
| **DeBERTa-v3-base** | **0.8510** | 0.8499 | 0.8484 |

The best model is picked by **validation** macro-F1, not by the test score, which is why the app uses DeBERTa-v3-base (`deberta-v3-base_headlines_seed45_cw_ls0.1`). On the headline test, RoBERTa-base is 0.003 higher, which is within single-seed noise (with about 5,000 test headlines, differences under about 0.005 are ties).

**Other test sets** (macro-F1; none of these texts are in the train or validation splits):

| Model | Headline test | PhraseBank | Twitter | FiQA (±0.05) | App's 150 Alpaca headlines |
|---|---|---|---|---|---|
| BERT-base | 0.839 | 0.726 | 0.704 | 0.526 | 0.628 |
| FinBERT-pretrain | 0.842 | 0.701 | 0.696 | 0.521 | 0.651 |
| FinBERT-tone | 0.841 | 0.777 | 0.697 | 0.518 | 0.646 |
| RoBERTa-base | **0.853** | 0.788 | 0.725 | 0.556 | 0.677 |
| **DeBERTa-v3-base** | 0.850 | **0.804** | **0.738** | **0.584** | **0.748** |

What the comparison shows:

- **Domain pretraining does not help overall.** Both FinBERT models score below RoBERTa and DeBERTa on the headline test and win only on the Mendeley source.
- **DeBERTa-v3-base leads on four of the five sets**, and it overfits less than the FinBERT models (train minus validation F1 gap of 0.091, against 0.146 and 0.148).
- **The Canadian source is the weakest** for every model (0.59 to 0.67 test macro-F1), because its press-release titles are labelled differently from the other sources.
- **Overfitting starts early:** validation loss is lowest at epoch 2 for all five models.
- **Limits:** one training seed; the 150 Alpaca labels were made with AI assistance under the app's labelling convention, so that column measures agreement with the convention and its 95% intervals are about ±0.1; scores on PhraseBank and Twitter drop for every headline-trained model because those are full sentences and tweets, not headlines.

**Running it.** Open the notebook in Colab with a GPU runtime, put the datasets in a `dataset/` folder as the data cells expect, and run the cells in order. The cells that copy results to Google Drive and the DeBERTa training cell are commented out on purpose: enable them as needed. Dependencies are in [`experiment/requirements-colab.txt`](experiment/requirements-colab.txt).

### Chronos-2 experiment: `experiment/chronos.ipynb`

Tests whether Chronos-2 can forecast the volatility of 50 stocks without any training, and whether the sentiment score helps. The notebook holds the main zero-shot and bias-correction experiment; the longer-history comparisons with other news sources are in `experiment/chronos_scripts/`.

- Raw Chronos-2 **loses to EWMA**, because `exp(q50)` is a median. With one scale factor (κ ≈ 1.21, fitted on the tuning period) it **beats EWMA by about 6%** (QLIKE) in both the tuning and test periods. κ is not constant (1.21 to 1.41 across periods), so the app refits it every week.
- Adding the sentiment score **S** as a covariate gives a **small gain of about 1 to 2% QLIKE**: it is better in five of six evaluation splits (significantly in four), across two news sources and three periods. In one split (Alpaca news only, tuning period) it is significantly worse.
- Adding the headline count **N** on top of S does not help consistently, so the app feeds Chronos-2 with S only. N is still used for display (badges, "most covered").
- The gain is small and not uniform, so we do not claim that news improves volatility forecasts by a large or guaranteed amount. The app keeps sentiment as a covariate because that was a product design decision made before any results.

Full details are in section 9 of [`REPORT.md`](experiment/REPORT.md).

---

## Running it

### Quick way: open it directly

**[voltyapp.vercel.app](https://voltyapp.vercel.app)**

This is the frontend only. The data comes from a backend that runs separately, so if the page opens but no data loads, the backend is currently down.

### Run locally

**You need:** Docker Desktop, the Flutter SDK, and free [Alpaca](https://alpaca.markets) and [Finnhub](https://finnhub.io) accounts for news and price data. An NVIDIA GPU is optional.

**1. Backend (folder `app/`)**

```bash
cd app
cp .env.example .env
# fill in POSTGRES_PASSWORD, ALPACA_API_KEY, ALPACA_API_KEY_SECRET, FINNHUB_API_KEY
```

Put the model folder in `app/models/deberta-v3-base_headlines_seed45_cw_ls0.1/`. It is not in git (about 0.7 GB); produce it with the notebook above. Chronos-2 is downloaded from Hugging Face the first time it is used.

```bash
docker compose up -d --build
```

This starts `db`, `api`, and `worker`; database migrations run automatically when `api` starts. The API is at http://localhost:8000 (check `http://localhost:8000/health`).

Without a GPU, remove the `deploy:` block (the `nvidia` reservation) from the `api` and `worker` services in `docker-compose.yaml`.

An empty database needs to be filled first (prices since 2018, news, and historical forecasts):

```bash
docker compose run --rm worker python -m worker.backfill
```

**2. Frontend (folder `app/frontend/volty_app/`)**

```bash
cd app/frontend/volty_app
flutter pub get
flutter run -d chrome --web-port=3000
```

Use port **3000** and open `http://localhost:3000` (not `127.0.0.1`), because the backend CORS only allows that address. To point at a different backend:

```bash
flutter run -d chrome --web-port=3000 --dart-define=API_URL=https://your-api-address
```

**3. Tests**

```bash
cd app/backend && pytest                    # backend
cd app/frontend/volty_app && flutter test   # frontend
```

### Deploying to a server

The full guide for installing the whole stack (api, worker, db, and Caddy for HTTPS) on a VPS is in [`app/DEPLOY.md`](app/DEPLOY.md) (in Indonesian).

---

## Repository layout

```
.
├── app/
│   ├── backend/            FastAPI (api), worker, core (formulas), db (Alembic), tests
│   ├── frontend/volty_app/ Flutter (web + Android)
│   ├── brand/              logo and brand assets
│   ├── docker-compose.yaml        local stack
│   ├── docker-compose.prod.yaml   server additions (no GPU, HTTPS through Caddy)
│   ├── ARCHITECTURE.md  PLAN.md  PRD.md  ERD.md  DEPLOY.md
├── experiment/
│   ├── main_colab.ipynb    training and evaluation of the 5 sentiment models
│   ├── chronos.ipynb       Chronos-2 and sentiment covariate experiment
│   ├── REPORT.md           full report of every experiment stage
│   └── slides.html         presentation slides
└── documents/              proposal and final report
```
