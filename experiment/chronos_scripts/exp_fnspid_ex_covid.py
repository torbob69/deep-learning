# Experiment 1 robustness: same evaluation as exp_fnspid.py, test split with Feb-Mar 2020 (COVID crash) removed. Run from experiment/.
import numpy as np, pandas as pd
OUT = 'dataset/chronos'; H = 21; TUNE_END = pd.Timestamp('2019-06-28')
ds = pd.read_parquet(f'{OUT}/dataset_fnspid.parquet'); fc = pd.read_parquet(f'{OUT}/forecasts_fnspid.parquet')
sig = ds.pivot(index='day', columns='ticker', values='sigma'); ql = lambda t, h: (lambda r: r - np.log(r) - 1)((t / h) ** 2)
w = fc.pivot_table(index=['asof', 'ticker', 'h'], columns='config', values='q50').pipe(np.exp).reset_index()
pos = sig.index.get_indexer(w['asof']) + w['h'].to_numpy() - 1; ok = pos < len(sig); w = w[ok].copy(); pos = pos[ok]
w['true'] = sig.to_numpy()[pos, sig.columns.get_indexer(w['ticker'])]; key = pd.MultiIndex.from_arrays([w['asof'], w['ticker']])
w['ewma'] = sig.pow(2).ewm(alpha=0.06, adjust=False).mean().pow(.5).shift(1).stack().reindex(key).to_numpy()
tu = w[w['asof'] <= TUNE_END]; ks = np.arange(0.8, 2.0, .01)
for m in ['chronos2', 'chronos2+s', 'chronos2+s+n']:
    k = ks[np.argmin([ql(tu['true'], tu[m] * k).mean() for k in ks])]; w[m + '_k'] = w[m] * k
te = w[w['asof'] > TUNE_END]; crash = (te['asof'] >= '2020-02-01') & (te['asof'] <= '2020-03-31')
rng = np.random.default_rng(0)
def boot(g, a, b):
    d = (ql(g['true'], g[a]) - ql(g['true'], g[b])).groupby(g['asof']).mean().to_numpy(); bs = rng.choice(d, (2000, len(d))).mean(1)
    return f'{d.mean():+.4f} CI [{np.percentile(bs, 2.5):+.4f},{np.percentile(bs, 97.5):+.4f}]'
for name, g in [('test without Feb-Mar 2020', te[~crash]), ('test Feb-Mar 2020 only', te[crash])]:
    print(f'== {name}: {g['asof'].nunique()} days')
    print('  mean QLIKE:', {m: round(float(ql(g['true'], g[m]).mean()), 4) for m in ['ewma', 'chronos2_k', 'chronos2+s_k', 'chronos2+s+n_k']})
    for a, b in [('chronos2_k', 'ewma'), ('chronos2+s_k', 'chronos2_k'), ('chronos2+s+n_k', 'chronos2_k')]: print(f'  {a} - {b}: {boot(g, a, b)}')
