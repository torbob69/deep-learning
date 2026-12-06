import time, numpy as np, pandas as pd, torch, yfinance as yf
from chronos import Chronos2Pipeline
OUT='dataset/chronos'; H=21; BIRTH=pd.Timestamp('2026-04-29')
ds=pd.read_parquet(f'{OUT}/dataset.parquet')
# --- SPY sigma (rumus yang sama) sebagai kovariat pasar
spy=yf.download('SPY',start='2015-01-01',auto_adjust=True,progress=False); spy.columns=spy.columns.get_level_values(0)
pc=spy['Close'].shift(1)
s2=np.log(spy['Open']/pc)**2+0.5*np.log(spy['High']/spy['Low'])**2-(2*np.log(2)-1)*np.log(spy['Close']/spy['Open'])**2
mkt=np.log(np.sqrt(s2.clip(lower=0)).clip(lower=1e-4)).rename('mkt').rename_axis('day').reset_index()
ds=ds.merge(mkt,on='day',how='left'); assert ds['mkt'].notna().mean()>0.99; ds['mkt']=ds['mkt'].ffill()
pipe=Chronos2Pipeline.from_pretrained('amazon/chronos-2',device_map='cuda')
VAR={'ctx256':([],256,False),'ctx128':([],128,False),'cross512':([],512,True),'mkt512':(['mkt'],512,False),'mkt+s512':(['mkt','S'],512,False)}
days=sorted(ds.loc[ds.day>=BIRTH,'day'].unique()); res=[]
for name,(cov,ctxn,cross) in VAR.items():
    t0=time.time()
    for d in days:
        c=ds[ds.day<d].groupby('ticker').tail(ctxn).copy()
        c['timestamp']=pd.Timestamp('2000-01-01')+pd.to_timedelta(c.groupby('ticker').cumcount(),unit='D')
        c=c.rename(columns={'ticker':'item_id','ln_sigma':'target'})
        f=pipe.predict_df(c[['item_id','timestamp','target']+cov],prediction_length=H,quantile_levels=[0.1,0.5,0.9],target='target',cross_learning=cross)
        f['h']=f.groupby('item_id').cumcount()+1
        res.append(f.assign(asof=d,config=name)[['asof','item_id','h','config','0.1','0.5','0.9']])
    print(name,round(time.time()-t0),'s',flush=True)
pd.concat(res).rename(columns={'item_id':'ticker','0.1':'q10','0.5':'q50','0.9':'q90'}).to_parquet(f'{OUT}/forecasts_variants.parquet')
print('done',flush=True)
