from zoneinfo import ZoneInfo

import pandas_market_calendars as mcal

NEW_YORK = ZoneInfo("America/New_York")

_nyse = mcal.get_calendar("NYSE")


def trading_days(start, end):
    return [d.date() for d in _nyse.valid_days(start, end)]


def closed_trading_days(start, now):
    """Hari bursa yang hari sentimennya sudah ditutup (09:00 New York) pada waktu now."""
    local = now.astimezone(NEW_YORK)
    days = trading_days(start, local.date())
    if days and days[-1] == local.date() and local.hour < 9:
        days = days[:-1]
    return days
