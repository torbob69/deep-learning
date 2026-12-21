def equity_curve(initial_cash, days, trades, closes):
    """Cash plus shares at each day's close, rebuilt from the trade ledger.

    trades: (day, ticker, side, qty, price) sorted by day; closes: {ticker: [(day, close)]} sorted by day.
    A share is valued at the last close on or before the day, or at its last trade price until one exists.
    """
    cash = initial_cash
    held = {}
    last_price = {}
    seen = {}
    next_trade = 0
    points = []
    for day in days:
        while next_trade < len(trades) and trades[next_trade][0] <= day:
            _, ticker, side, qty, price = trades[next_trade]
            sign = 1 if side == "buy" else -1
            cash -= sign * qty * price
            held[ticker] = held.get(ticker, 0) + sign * qty
            last_price[ticker] = price
            next_trade += 1
        value = cash
        for ticker, qty in held.items():
            if qty == 0:
                continue
            rows = closes.get(ticker, [])
            i = seen.get(ticker, 0)
            while i < len(rows) and rows[i][0] <= day:
                last_price[ticker] = rows[i][1]
                i += 1
            seen[ticker] = i
            value += qty * last_price[ticker]
        points.append((day, value))
    return points
