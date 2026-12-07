import pandas_market_calendars as mcal

_nyse = mcal.get_calendar("NYSE")


def trading_days(start, end):
    return [d.date() for d in _nyse.valid_days(start, end)]
