import numpy as np, pandas as pd
OUT='dataset/chronos'; H=21; BIRTH=pd.Timestamp('2026-04-29')
ds=pd.read_parquet(f'{OUT}/dataset.parquet'); fc=pd.concat([pd.read_parquet(f'{OUT}/forecasts_zeroshot.parquet'),pd.read_parquet(f'{OUT}/forecasts_variants.parquet'),pd.read_parquet(f'{OUT}/forecasts_variants2.parquet')])
sig=ds.pivot(index='day',columns='ticker',values='sigma'); lsig=np.log(sig.clip(lower=1e-4))
ql=lambda t,h:(lambda r:r-np.log(r)-1)((t/h)**2)
w=fc.pivot_table(index=['asof','ticker','h'],columns='config',values='q50').pipe(np.exp).reset_index()
pos=sig.index.get_indexer(w['asof'])+w['h'].to_numpy()-1; ok=pos<len(sig); w=w[ok].copy(); pos=pos[ok]
ti=sig.columns.get_indexer(w['ticker']); w['true']=sig.to_numpy()[pos,ti]
idx=pd.MultiIndex.from_arrays([w['asof'],w['ticker']])
w['ewma']=sig.pow(2).ewm(alpha=0.06,adjust=False).mean().pow(.5).shift(1).stack().reindex(idx).to_numpy()
# --- HAR (log, pooled): ln sigma_{d+h-1} ~ ln s_{d-1}, ln mean5, ln mean22 ; fit hanya pada d < BIRTH
x1=lsig.shift(1); x5=np.log(sig.rolling(5).mean().shift(1)); x22=np.log(sig.rolling(22).mean().shift(1))
har=np.full(len(w),np.nan)
for h in range(1,H+1):
    y=lsig.shift(-(h-1))
    X=pd.concat([x1.stack(),x5.stack(),x22.stack(),y.stack()],axis=1,keys=['a','b','c','y']).dropna()
    Xtr=X[X.index.get_level_values(0)<BIRTH]; A=np.c_[np.ones(len(Xtr)),Xtr[['a','b','c']].to_numpy()]
    beta=np.linalg.lstsq(A,Xtr['y'].to_numpy(),rcond=None)[0]
    m=(w['h']==h).to_numpy(); key=pd.MultiIndex.from_arrays([w.loc[m,'asof'],w.loc[m,'ticker']])
    F=pd.concat([x1.stack(),x5.stack(),x22.stack()],axis=1,keys=['a','b','c']).reindex(key)
    har[m]=np.exp(beta[0]+F.to_numpy()@beta[1:])
w['har']=har; w['sp']=np.where(w['asof']<='2026-08-31','tuning','test')
tu=w[w.sp=='tuning']; te=w[w.sp=='test']; ks=np.arange(0.8,2.0,.01)
M=['har','chronos2','ctx256','cross512','mkt512','mkt+s512','mkt256','mkt+cross512','mkt+cross256']
rows=[]
for m in M:
    k=ks[np.argmin([ql(tu['true'],tu[m]*k).mean() for k in ks])]; w[m+'_k']=w[m]*k
    rows.append({'model':m,'k':round(k,2),'tuning':ql(tu['true'],tu[m]*k).mean(),'test':ql(te['true'],te[m]*k).mean()})
rows.insert(0,{'model':'ewma','k':1.0,'tuning':ql(tu['true'],tu['ewma']).mean(),'test':ql(te['true'],te['ewma']).mean()})
print(pd.DataFrame(rows).set_index('model').round(4).sort_values('test').to_string())
rng=np.random.default_rng(0); te=w[w.sp=='test']
def bd(a,b):
    d=(ql(te['true'],te[a])-ql(te['true'],te[b])).groupby(te['asof']).mean().to_numpy(); bs=rng.choice(d,(2000,len(d))).mean(1)
    return f'{d.mean():+.4f} CI [{np.percentile(bs,2.5):+.4f},{np.percentile(bs,97.5):+.4f}]'
print('\nselisih QLIKE test (negatif = A lebih baik):')
for a,b in [('chronos2_k','ewma'),('chronos2_k','har_k'),('har_k','ewma'),('mkt256_k','chronos2_k'),('mkt+cross512_k','chronos2_k'),('mkt+cross256_k','chronos2_k'),('mkt+cross256_k','cross512_k'),('mkt+cross256_k','mkt512_k'),('mkt+cross256_k','ewma')]:
    print(f'  {a} - {b}: {bd(a,b)}')

print('\nQLIKE per bulan (k dari tuning), semua h:')
w['bulan']=w['asof'].dt.strftime('%Y-%m')
cols={'ewma':'ewma','chronos2_k':'chronos2_k','mkt+cross256_k':'mkt+cross256_k'}
t=pd.DataFrame({n:ql(w['true'],w[c]).groupby(w['bulan']).mean() for n,c in cols.items()})
t['mkt+cross256 vs ewma %']=(t['mkt+cross256_k']/t['ewma']-1)*100
t['sigma rata2 %']=(w.groupby('bulan')['true'].mean()*100)
print(t.round(3).to_string())
