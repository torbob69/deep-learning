# Stream FNSPID (5.7 GB) from Hugging Face and keep only our 50 tickers. Run from experiment/:
#   curl -s -L https://huggingface.co/datasets/Zihan1004/FNSPID/resolve/main/Stock_news/All_external.csv | python chronos_scripts/fnspid_filter.py
import sys, pandas as pd
T = set("AAPL MSFT NVDA AMD AVGO INTC ORCL GOOGL META NFLX DIS VZ AMZN TSLA HD NKE MCD SBUX WMT COST KO PEP JPM BAC GS V MA PYPL LLY UNH JNJ PFE MRK XOM CVX COP OXY BA CAT LMT UPS FCX NEM NUE AMT PLD O NEE DUK SO".split())
parts, n = [], 0
for ch in pd.read_csv(sys.stdin.buffer, usecols=['Date', 'Article_title', 'Stock_symbol', 'Url', 'Publisher'], chunksize=200_000, on_bad_lines='skip', dtype=str):
    n += len(ch); parts.append(ch[ch['Stock_symbol'].isin(T)])
    print(n, sum(map(len, parts)), flush=True)
out = pd.concat(parts, ignore_index=True)
out.to_parquet('dataset/chronos/news_fnspid_raw.parquet'); print('done', out.shape, out.Date.min(), out.Date.max(), flush=True)
