# Finnhub /company-news for the 50 tickers. Free tier: ~1 year of history, max ~250 articles per call, 60 calls/min.
# A window that returns >= CAP articles is split in half (recursively) until it is one day. Run from experiment/.
import os, sys, time, datetime as dt, requests, pandas as pd
for l in open('.env'):
    if '=' in l: k, v = l.strip().split('=', 1); os.environ[k] = v.strip().strip('"\'')
KEY = os.environ['FINNHUB_API_KEY']; CAP = 240
START, END = dt.date(2025, 12, 10), dt.date(2026, 4, 30)     # Alpaca covers from 2026-04-29
TICKERS = "AAPL MSFT NVDA AMD AVGO INTC ORCL GOOGL META NFLX DIS VZ AMZN TSLA HD NKE MCD SBUX WMT COST KO PEP JPM BAC GS V MA PYPL LLY UNH JNJ PFE MRK XOM CVX COP OXY BA CAT LMT UPS FCX NEM NUE AMT PLD O NEE DUK SO".split()
rows, calls, last = [], 0, 0.0
def call(sym, a, b):
    global calls, last
    while True:
        time.sleep(max(0, 1.05 - (time.time() - last))); last = time.time()
        try: r = requests.get('https://finnhub.io/api/v1/company-news', params={'symbol': sym, 'from': a.isoformat(), 'to': b.isoformat(), 'token': KEY}, timeout=30)
        except requests.RequestException as e: print('retry', type(e).__name__, flush=True); time.sleep(5); continue
        calls += 1
        if r.status_code == 429 or r.status_code >= 500: time.sleep(15); continue
        r.raise_for_status(); return r.json()
def fetch(sym, a, b):
    j = call(sym, a, b)
    if len(j) >= CAP and a < b:
        mid = a + (b - a) // 2; fetch(sym, a, mid); fetch(sym, mid + dt.timedelta(days=1), b); return
    rows.extend({'ticker': sym, 'ts': pd.to_datetime(x['datetime'], unit='s', utc=True), 'headline': x['headline'], 'summary': x.get('summary', ''), 'source': x.get('source'), 'url': x.get('url')} for x in j)
    if len(j) >= CAP: print('CAP hit on a single day', sym, a, len(j), flush=True)   # single-day window still capped: earliest hours of that day may be missing
for i, sym in enumerate(TICKERS):
    a = START
    while a <= END:
        b = min(a + dt.timedelta(days=6), END); fetch(sym, a, b); a = b + dt.timedelta(days=1)
    print(i + 1, sym, len(rows), 'rows', calls, 'calls', flush=True)
df = pd.DataFrame(rows).drop_duplicates(['ticker', 'url', 'headline'])
df.to_parquet('dataset/chronos/news_finnhub_raw.parquet'); print('done', df.shape, df.ts.min(), df.ts.max(), flush=True)
