# How much information do S / N carry about volatility, independent of Chronos-2? Run from experiment/.
# Surprise = ln(sigma_d) - ln(EWMA_d), EWMA known at d-1. Features are the last known row (d-1, news up to 09:00 of d). Pooled Spearman correlation.
import numpy as np, pandas as pd
def run(path, start, label):
    ds = pd.read_parquet(path); sig = ds.pivot(index='day', columns='ticker', values='sigma')
    ewma = sig.pow(2).ewm(alpha=0.06, adjust=False).mean().pow(.5).shift(1)
    sur = np.log(sig) - np.log(ewma)
    g = lambda c: ds.pivot(index='day', columns='ticker', values=c).shift(1)
    S, N = g('S'), g('N'); has = (N > 0).astype(float)
    Nab = N / N.rolling(60, min_periods=20).mean().shift(1).replace(0, np.nan)          # news count vs the stock's own usual (known before d-1)
    absS = S.abs()
    feats = {'S (signed)': S, '|S|': absS, 'N': N, 'has news (N>0)': has, 'N vs own 60-day mean': Nab, '|S| x has news': absS * has}
    m = sig.index >= start; out = {}
    for k, f in feats.items():
        d = pd.concat([f[m].stack().rename('x'), sur[m].stack().rename('y')], axis=1).dropna()
        out[k] = d.corr(method='spearman').iloc[0, 1]
    # within-ticker (remove ticker size effect): demean each series per ticker
    for k in ['N', 'N vs own 60-day mean']:
        f = feats[k]; fd = (f - f.mean()); sd = (sur - sur.mean())
        d = pd.concat([fd[m].stack().rename('x'), sd[m].stack().rename('y')], axis=1).dropna(); out[k + ' (ticker-demeaned)'] = d.corr(method='spearman').iloc[0, 1]
    print(f'== {label}: Spearman correlation with next-day volatility surprise (ln sigma - ln EWMA)')
    for k, v in out.items(): print(f'  {k:32s} {v:+.3f}')
run('dataset/chronos/dataset_app.parquet', pd.Timestamp('2026-01-02'), 'Finnhub + Alpaca, 2026')
run('dataset/chronos/dataset_fnspid.parquet', pd.Timestamp('2018-01-02'), 'FNSPID 2018 - Jun 2020')
