import sys

import yfinance as yf
from sqlalchemy import text

from core.volatility import daily_sigma
from db.session import engine

START = "2018-01-01"

UPSERT_PRICE = text(
    """
    insert into prices_daily (ticker, day, open, high, low, close, volume)
    values (:ticker, :day, :open, :high, :low, :close, :volume)
    on conflict (ticker, day) do update
    set open = excluded.open, high = excluded.high, low = excluded.low,
        close = excluded.close, volume = excluded.volume
    """
)

UPSERT_VOL = text(
    """
    insert into vol_daily (ticker, day, sigma) values (:ticker, :day, :sigma)
    on conflict (ticker, day) do update set sigma = excluded.sigma
    """
)


def fetch_prices(tickers, start=START):
    data = yf.download(tickers, start=start, auto_adjust=True, group_by="ticker",
                       progress=False, threads=True)
    rows = []
    for ticker in tickers:
        frame = data[ticker].dropna()
        for day, price in frame.iterrows():
            rows.append({"ticker": ticker, "day": day.date(), "open": float(price["Open"]),
                         "high": float(price["High"]), "low": float(price["Low"]),
                         "close": float(price["Close"]), "volume": int(price["Volume"])})
    return rows


def compute_vol(price_rows):
    vol_rows = []
    previous = {}
    for row in sorted(price_rows, key=lambda r: (r["ticker"], r["day"])):
        prev_close = previous.get(row["ticker"])
        previous[row["ticker"]] = row["close"]
        if prev_close is None:
            continue
        sigma = daily_sigma(prev_close, row["open"], row["high"], row["low"], row["close"])
        vol_rows.append({"ticker": row["ticker"], "day": row["day"], "sigma": sigma})
    return vol_rows


def load_prices():
    with engine.connect() as conn:
        # volatility is only kept for the core stocks, not the extended universe
        result = conn.execute(text(
            """select p.ticker, p.day, p.open, p.high, p.low, p.close from prices_daily p
               join stocks s on s.ticker = p.ticker and s.is_active"""))
        return [{"ticker": r[0], "day": r[1], "open": float(r[2]), "high": float(r[3]),
                 "low": float(r[4]), "close": float(r[5])} for r in result]


def update_prices(start=START):
    with engine.connect() as conn:
        tickers = [r[0] for r in conn.execute(text("select ticker from stocks where is_active order by 1"))]
    rows = fetch_prices(tickers, start)
    with engine.begin() as conn:
        conn.execute(UPSERT_PRICE, rows)
    vol_rows = compute_vol(load_prices())
    with engine.begin() as conn:
        conn.execute(UPSERT_VOL, vol_rows)
    return len(rows), len(vol_rows)


if __name__ == "__main__":
    start = sys.argv[1] if len(sys.argv) > 1 else START
    print("prices, vol rows:", update_prices(start))
