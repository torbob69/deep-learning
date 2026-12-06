import numpy as np, pandas as pd
ds=pd.read_parquet('dataset/chronos/dataset.parquet')
sig=ds.pivot(index='day',columns='ticker',values='sigma'); lsig=np.log(sig.clip(lower=1e-4))
S=ds.pivot(index='day',columns='ticker',values='S').shift(1); N=ds.pivot(index='day',columns='ticker',values='ln1pN').shift(1)  # baris d-1 (sudah memuat berita sampai 09:00 hari d)
F=pd.concat([lsig.shift(1).stack(),np.log(sig.rolling(5).mean().shift(1)).stack(),np.log(sig.rolling(22).mean().shift(1)).stack(),S.stack(),N.stack()],axis=1,keys=['a','b','c','S','N'])
days=sig.index; BIRTH=pd.Timestamp('2026-04-29'); TUNE_END=pd.Timestamp('2026-08-31')
ql=lambda t,h:(lambda r:r-np.log(r)-1)((t/h)**2)
rows=[]
for h in range(1,22):
    y=lsig.shift(-(h-1))
    X=F.join(y.stack().rename('y')).dropna(); d=X.index.get_level_values(0)
    pos=days.get_indexer(d)+h-1; X['tday']=days[np.minimum(pos,len(days)-1)]
    tr=X[(d>=BIRTH)&(d<=TUNE_END)&(X['tday']<=TUNE_END)]      # tidak ada target di periode test
    te=X[d>TUNE_END]
    out={}
    for name,cols in [('har',['a','b','c']),('har+S',['a','b','c','S']),('har+S+N',['a','b','c','S','N'])]:
        A=np.c_[np.ones(len(tr)),tr[cols].to_numpy()]; beta=np.linalg.lstsq(A,tr['y'].to_numpy(),rcond=None)[0]
        hat_tr=np.exp(A@beta); k=np.arange(0.8,2,.01)[np.argmin([ql(np.exp(tr['y']),hat_tr*k).mean() for k in np.arange(0.8,2,.01)])]
        hat=np.exp(np.c_[np.ones(len(te)),te[cols].to_numpy()]@beta)
        out[name]=(hat*k,hat,beta[-1] if 'S' in cols else np.nan)
    true=np.exp(te['y'].to_numpy())
    for name,(hk,hraw,b) in out.items():
        rows.append({'h':h,'model':name,'asof':te.index.get_level_values(0),'ql':ql(true,hk),'se':(te['y'].to_numpy()-np.log(hraw))**2,'n':len(te)})
r=pd.concat([pd.DataFrame({'h':x['h'],'model':x['model'],'asof':x['asof'],'ql':x['ql'],'se':x['se']}) for x in rows])
print('HAR dilatih pada tuning saja (29 Apr - 31 Agu), dites 1 Sep - 4 Des. Semua h=1..21')
print(r.groupby('model')[['ql','se']].mean().round(4).rename(columns={'ql':'QLIKE (dgn k dari tuning)','se':'MSE ln sigma'}).to_string())
rng=np.random.default_rng(0)
def boot(a,b,col):
    d=(r[r.model==a].set_index(['h','asof'])[col]-r[r.model==b].set_index(['h','asof'])[col]).groupby(level='asof').mean().to_numpy()
    bs=rng.choice(d,(2000,len(d))).mean(1); return f'{d.mean():+.4f} CI [{np.percentile(bs,2.5):+.4f},{np.percentile(bs,97.5):+.4f}]'
print('\nselisih (negatif = sentimen membantu):')
for a in ['har+S','har+S+N']:
    for col in ['ql','se']: print(f'  {a} - har  {col}: {boot(a,"har",col)}')
# koefisien S rata-rata lintas h
