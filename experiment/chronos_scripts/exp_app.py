# Experiment 2 (app conditions): Finnhub (2025-12-10..2026-04-30) + Alpaca (2026-04-29..) headlines, 50 tickers, same pipeline as exp_fnspid.py.
# Zero-shot Chronos-2 (chronos2, +s, +s+n) vs naive / EWMA / HAR. tuning 2026-01-02..2026-06-30, test 2026-07-01..2026-12-04. Run from experiment/.
import re, json, time, numpy as np, pandas as pd, pandas_market_calendars as mcal, torch
from transformers import AutoTokenizer, AutoModelForSequenceClassification
from chronos import Chronos2Pipeline
OUT = 'dataset/chronos'; H, CTX = 21, 512
EVAL_START, TUNE_END, EVAL_END = pd.Timestamp('2026-01-02'), pd.Timestamp('2026-06-30'), pd.Timestamp('2026-12-04')
nb = json.load(open('chronos.ipynb', encoding='utf-8'))
exec(next(''.join(c['source']) for c in nb['cells'] if c['cell_type'] == 'code' and 'stocks = [' in ''.join(c['source'])))  # stocks_df (aliases)
ALIAS = {r.ticker: re.compile(r'(?<![A-Za-z0-9])(' + '|'.join(re.escape(n) for n in [r.ticker] + list(r.aliases)) + r')(?![A-Za-z0-9])', flags=0 if len(r.ticker) <= 2 else re.I) for r in stocks_df.itertuples()}

# ---- news: Finnhub + Alpaca articles, deduplicated, then the SAME alias filter (headline + summary) across all 50 tickers
fh = pd.read_parquet(f'{OUT}/news_finnhub_raw.parquet')
fh = fh[fh.source == 'Benzinga'][['ts', 'headline', 'summary']]   # all-source Finnhub gives ~12.7 relevant headlines/stock/day (mostly Yahoo) vs 2.1 for Alpaca; Benzinga-only gives ~1.7, so N does not jump when the source switches
al = pd.read_parquet(f'{OUT}/news_alpaca_raw.parquet')[['ts', 'headline', 'summary']]
art = pd.concat([fh.assign(src='finnhub'), al.assign(src='alpaca')], ignore_index=True)
art['ts'] = pd.to_datetime(art['ts'], utc=True); art = art.dropna(subset=['headline']).sort_values('ts')
art['norm'] = art.headline.str.lower().str.replace(r'\s[-|]\s[^-|]+$', '', regex=True).str.replace(r'[^a-z0-9 ]', '', regex=True).str.strip()
art = art[~(art.groupby('norm')['ts'].diff() < pd.Timedelta(hours=48))]
print(f'articles after dedup: {len(art)} (finnhub {int((art.src == "finnhub").sum())}, alpaca {int((art.src == "alpaca").sum())})', flush=True)
text = art.headline.fillna('') + ' ' + art.summary.fillna('')
n = pd.concat([art.loc[text.str.contains(rx)].assign(ticker=t) for t, rx in ALIAS.items()], ignore_index=True)
print(f'(ticker, headline) rows after alias filter: {len(n)}, tickers {n.ticker.nunique()}', flush=True)
f = n   # for the ticker filter below

tok = AutoTokenizer.from_pretrained('models/deberta-v3-base_E_combined_seed45_cw_ls0.1')
mdl = AutoModelForSequenceClassification.from_pretrained('models/deberta-v3-base_E_combined_seed45_cw_ls0.1').cuda().eval()
uniq = n.headline.drop_duplicates().tolist(); P = []
with torch.no_grad():
    for i in range(0, len(uniq), 256):
        b = tok(uniq[i:i + 256], truncation=True, max_length=64, padding=True, return_tensors='pt').to('cuda'); P.append(mdl(**b).logits.softmax(-1).cpu().numpy())
P = np.concatenate(P); sc = pd.DataFrame({'headline': uniq, 's': P[:, 1] - P[:, 0], 'c': P.max(1)})
n = n.merge(sc, on='headline'); print('scored', len(uniq), 'unique headlines', flush=True)

# ---- S, N per (ticker, trading day): window 09:00 NY day t -> 09:00 next trading day
px = pd.read_parquet(f'{OUT}/prices_sigma.parquet'); px = px[(px.day <= EVAL_END)]
days = mcal.get_calendar('NYSE').valid_days('2015-01-01', EVAL_END).tz_localize(None)
wstart = (days + pd.Timedelta(hours=9)).tz_localize('America/New_York')
def row_day(ts):
    t = pd.to_datetime(ts, utc=True).dt.tz_convert('America/New_York'); i = wstart.searchsorted(t, side='right') - 1
    return pd.Series(np.where(i >= 0, days[i.clip(0)], pd.NaT), index=ts.index)
n['day'] = row_day(n['ts']); n = n.dropna(subset=['day']); n['cs'] = n.c * n.s
a = n.groupby(['ticker', 'day']).agg(cs=('cs', 'sum'), c=('c', 'sum'), N=('s', 'size')).reset_index(); a['S'] = a.cs / a.c
ds = px[['ticker', 'day', 'ln_sigma', 'sigma']].merge(a[['ticker', 'day', 'S', 'N']], on=['ticker', 'day'], how='left').fillna({'S': 0, 'N': 0})
ds['ln1pN'] = np.log1p(ds.N); ds = ds.sort_values(['ticker', 'day']).reset_index(drop=True); ds.to_parquet(f'{OUT}/dataset_app.parquet')
e = ds[(ds.day >= EVAL_START)]
print(f'eval rows {len(e)} | tickers {e.ticker.nunique()} | days with news {(e.N > 0).mean():.1%} | N mean (days with news) {e.loc[e.N > 0, "N"].mean():.2f} | S mean/std {e.loc[e.N > 0, "S"].mean():.3f}/{e.loc[e.N > 0, "S"].std():.3f}', flush=True)

# ---- walk-forward zero-shot
pipe = Chronos2Pipeline.from_pretrained('amazon/chronos-2', device_map='cuda')
CONF = {'chronos2': [], 'chronos2+s': ['S'], 'chronos2+s+n': ['S', 'ln1pN']}
ed = sorted(ds.loc[(ds.day >= EVAL_START), 'day'].unique()); res = []; t0 = time.time()
for j, d in enumerate(ed):
    c = ds[ds.day < d].groupby('ticker').tail(CTX).copy()
    c['timestamp'] = pd.Timestamp('2000-01-01') + pd.to_timedelta(c.groupby('ticker').cumcount(), unit='D'); c = c.rename(columns={'ticker': 'item_id', 'ln_sigma': 'target'})
    for name, cov in CONF.items():
        o = pipe.predict_df(c[['item_id', 'timestamp', 'target'] + cov], prediction_length=H, quantile_levels=[0.1, 0.5, 0.9], target='target'); o['h'] = o.groupby('item_id').cumcount() + 1
        res.append(o.assign(asof=d, config=name)[['asof', 'item_id', 'h', 'config', '0.1', '0.5', '0.9']])
    if j % 100 == 0: print(f'  {j}/{len(ed)} days, {time.time() - t0:.0f}s', flush=True)
fc = pd.concat(res).rename(columns={'item_id': 'ticker', '0.1': 'q10', '0.5': 'q50', '0.9': 'q90'}); fc.to_parquet(f'{OUT}/forecasts_app.parquet'); print('forecasts done', flush=True)

# ---- evaluation (same definitions as chronos.ipynb)
sig = ds.pivot(index='day', columns='ticker', values='sigma'); lsig = np.log(sig.clip(lower=1e-4)); ql = lambda t, h: (lambda r: r - np.log(r) - 1)((t / h) ** 2)
w = fc.pivot_table(index=['asof', 'ticker', 'h'], columns='config', values='q50').pipe(np.exp).reset_index()
pos = sig.index.get_indexer(w['asof']) + w['h'].to_numpy() - 1; ok = pos < len(sig); w = w[ok].copy(); pos = pos[ok]
w['true'] = sig.to_numpy()[pos, sig.columns.get_indexer(w['ticker'])]; key = pd.MultiIndex.from_arrays([w['asof'], w['ticker']])
w['naive'] = sig.shift(1).stack().reindex(key).to_numpy(); w['ewma'] = sig.pow(2).ewm(alpha=0.06, adjust=False).mean().pow(.5).shift(1).stack().reindex(key).to_numpy()
F = pd.concat([lsig.shift(1).stack(), np.log(sig.rolling(5).mean().shift(1)).stack(), np.log(sig.rolling(22).mean().shift(1)).stack()], axis=1, keys=['a', 'b', 'c']); har = np.full(len(w), np.nan)
for h in range(1, H + 1):
    X = F.join(lsig.shift(-(h - 1)).stack().rename('y')).dropna(); Xt = X[X.index.get_level_values(0) < EVAL_START]
    beta = np.linalg.lstsq(np.c_[np.ones(len(Xt)), Xt[['a', 'b', 'c']].to_numpy()], Xt['y'].to_numpy(), rcond=None)[0]
    m = (w['h'] == h).to_numpy(); har[m] = np.exp(beta[0] + F.reindex(pd.MultiIndex.from_arrays([w.loc[m, 'asof'], w.loc[m, 'ticker']])).to_numpy() @ beta[1:])
w['har'] = har; w['split'] = np.where(w['asof'] <= TUNE_END, 'tuning', 'test'); tu = w[w.split == 'tuning']; ks = np.arange(0.8, 2.0, .01); K = {}
for m in ['har', 'chronos2', 'chronos2+s', 'chronos2+s+n']:
    K[m] = ks[np.argmin([ql(tu['true'], tu[m] * k).mean() for k in ks])]; w[m + '_k'] = w[m] * K[m]
print('k (tuning):', {m: round(float(k), 2) for m, k in K.items()})
SHOW = ['naive', 'ewma', 'har_k', 'chronos2', 'chronos2_k', 'chronos2+s_k', 'chronos2+s+n_k']; se = lambda g, m: (np.log(g['true']) - np.log(g[m])) ** 2
rows = [{'split': sp, 'model': m, 'QLIKE': ql(g['true'], g[m]).mean(), 'MSE_ln(raw)': se(g, m.replace('_k', '')).mean()} for sp, g in w.groupby('split') for m in SHOW]
print(pd.DataFrame(rows).pivot(index='model', columns='split', values=['QLIKE', 'MSE_ln(raw)']).loc[SHOW].round(4).to_string())
rng = np.random.default_rng(0)
def boot(g, a, b, loss):
    d = (loss(g, a) - loss(g, b)).groupby(g['asof']).mean().to_numpy(); bs = rng.choice(d, (2000, len(d))).mean(1); return f'{d.mean():+.4f} CI [{np.percentile(bs, 2.5):+.4f},{np.percentile(bs, 97.5):+.4f}]'
qa = lambda g, m: ql(g['true'], g[m])
print('\nQLIKE differences (negative = first is better):')
for sp, g in w.groupby('split'):
    for a_, b_ in [('chronos2_k', 'ewma'), ('chronos2_k', 'har_k'), ('chronos2+s_k', 'chronos2_k'), ('chronos2+s+n_k', 'chronos2_k')]: print(f'  {sp:6s} {a_} - {b_}: {boot(g, a_, b_, qa)}')
print('\nMSE ln sigma differences (raw median):')
for sp, g in w.groupby('split'):
    for a_, b_ in [('chronos2', 'ewma'), ('chronos2+s', 'chronos2'), ('chronos2+s+n', 'chronos2')]: print(f'  {sp:6s} {a_} - {b_}: {boot(g, a_, b_, se)}')
w['month'] = w['asof'].dt.strftime('%Y-%m'); t = pd.DataFrame({m: ql(w['true'], w[m]).groupby(w['month']).mean() for m in ['ewma', 'chronos2_k', 'chronos2+s+n_k']})
print('\nQLIKE per month:'); print(t.round(3).to_string())
