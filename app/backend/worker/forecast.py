import math
from datetime import timedelta

import pandas as pd
from sqlalchemy import text

from core.forecast import shifted_sentiment
from db.session import engine
from ml.chronos import CONFIG, predict
from worker.calendar import trading_days

CONTEXT_DAYS = 512

UPSERT = text(
    """
    insert into vol_forecasts (ticker, as_of_day, h, q10, q50, q90, config)
    values (:ticker, :as_of_day, :h, :q10, :q50, :q90, :config)
    on conflict (ticker, as_of_day, h, config) do update
    set q10 = excluded.q10, q50 = excluded.q50, q90 = excluded.q90
    """
)


def load_inputs():
    with engine.connect() as conn:
        vol = {}
        for ticker, day, sigma in conn.execute(text("select ticker, day, sigma from vol_daily order by ticker, day")):
            vol.setdefault(ticker, []).append((day, float(sigma)))
        sentiment = {}
        for ticker, day, s in conn.execute(text("select ticker, day, s from sentiment_daily")):
            sentiment.setdefault(ticker, {})[day] = float(s)
    return vol, sentiment


def build_context(as_of_day, previous_day, vol, sentiment):
    frames = []
    for ticker, rows in vol.items():
        history = [row for row in rows if row[0] < as_of_day][-CONTEXT_DAYS:]
        if not history or history[-1][0] != previous_day:
            raise ValueError(f"σ {ticker} belum sampai {previous_day}")
        days = [row[0] for row in history] + [as_of_day]
        frames.append(pd.DataFrame({
            "item_id": ticker,
            "timestamp": pd.Timestamp("2000-01-01") + pd.to_timedelta(range(len(history)), unit="D"),
            "target": [math.log(row[1]) for row in history],
            "S": shifted_sentiment(days, sentiment.get(ticker, {}))}))
    return pd.concat(frames, ignore_index=True)


def forecast_days(days):
    vol, sentiment = load_inputs()
    calendar = trading_days(min(days) - timedelta(days=10), max(days))
    count = 0
    for as_of_day in days:
        previous_day = calendar[calendar.index(as_of_day) - 1]
        result = predict(build_context(as_of_day, previous_day, vol, sentiment))
        params = []
        for row in result.itertuples():
            params.append({"ticker": row.item_id, "as_of_day": as_of_day, "h": int(row.h),
                           "q10": row.q10, "q50": row.q50, "q90": row.q90, "config": CONFIG})
        with engine.begin() as conn:
            conn.execute(UPSERT, params)
        count += 1
    return count


if __name__ == "__main__":
    import sys
    from datetime import date

    print("days forecast:", forecast_days([date.fromisoformat(d) for d in sys.argv[1:]]))
