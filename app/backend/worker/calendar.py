import re
from datetime import timedelta
from zoneinfo import ZoneInfo

import pandas_market_calendars as mcal

NEW_YORK = ZoneInfo("America/New_York")

_nyse = mcal.get_calendar("NYSE")


def trading_days(start, end):
    return [d.date() for d in _nyse.valid_days(start, end)]


def market_notes(start, end):
    """(day, kind, label): NYSE holidays ('closed') and early closes ('early_close', label = close time) from start to end."""
    schedule = _nyse.schedule(start_date=start, end_date=end)
    open_days = {stamp.date() for stamp in schedule.index}
    names = {stamp.date(): re.sub(r" \d{4}\+?$", "", name)
             for stamp, name in _nyse.regular_holidays.holidays(start, end, return_name=True).items()}
    notes = []
    day = start
    while day <= end:
        if day.weekday() < 5 and day not in open_days:
            notes.append((day, "closed", names.get(day, "Market closed")))
        day += timedelta(days=1)
    for stamp, row in schedule.iterrows():
        close = row["market_close"].tz_convert(NEW_YORK)
        if close.hour < 16:
            notes.append((stamp.date(), "early_close", close.strftime("%H:%M")))
    return sorted(notes)


def closed_trading_days(start, now):
    """Hari bursa yang hari sentimennya sudah ditutup (09:00 New York) pada waktu now."""
    local = now.astimezone(NEW_YORK)
    days = trading_days(start, local.date())
    if days and days[-1] == local.date() and local.hour < 9:
        days = days[:-1]
    return days


POLL_GRACE = timedelta(minutes=6)


def poll_window_open(now):
    """True dari buka sampai 6 menit setelah tutup (satu poll terakhir ~16:05), menurut kalender NYSE."""
    day = now.astimezone(NEW_YORK).date()
    schedule = _nyse.schedule(start_date=day, end_date=day)
    if schedule.empty:
        return False
    return schedule["market_open"].iloc[0] <= now <= schedule["market_close"].iloc[0] + POLL_GRACE


CATCH_UP_TOLERANCE = timedelta(minutes=15)


def prices_behind(now, last_ts):
    """True kalau sesi reguler terakhir sudah tutup dan bar tersimpan berhenti lebih dari 15 menit sebelum tutup,
    misalnya karena worker mati. Di luar jam poll bar itu tetap diambil, supaya harga tidak tertinggal."""
    is_open, _, close = market_state(now)
    if close is None or is_open:
        return False
    return last_ts is None or last_ts < close - CATCH_UP_TOLERANCE


def market_state(now):
    """(is_open, session_day, session_close) untuk sesi reguler terakhir yang sudah dibuka pada now."""
    day = now.astimezone(NEW_YORK).date()
    schedule = _nyse.schedule(start_date=day - timedelta(days=10), end_date=day)
    started = schedule[schedule["market_open"] <= now]
    if started.empty:
        return False, None, None
    row = started.iloc[-1]
    close = row["market_close"].to_pydatetime()
    return now < close, row.name.date(), close


def regular_session_only(rows):
    """Buang bar pre-market dan after-hours: sisakan buka <= ts < tutup menurut kalender NYSE (half-day ikut)."""
    if not rows:
        return []
    first = min(row["ts"] for row in rows).astimezone(NEW_YORK).date()
    last = max(row["ts"] for row in rows).astimezone(NEW_YORK).date()
    schedule = _nyse.schedule(start_date=first, end_date=last)
    sessions = {}
    for day, row in schedule.iterrows():
        sessions[day.date()] = (row["market_open"], row["market_close"])
    kept = []
    for row in rows:
        session = sessions.get(row["ts"].astimezone(NEW_YORK).date())
        if session is not None and session[0] <= row["ts"] < session[1]:
            kept.append(row)
    return kept


def next_session(now):
    """(buka, tutup) sesi reguler berikutnya yang belum dibuka pada now."""
    day = now.astimezone(NEW_YORK).date()
    schedule = _nyse.schedule(start_date=day, end_date=day + timedelta(days=10))
    upcoming = schedule[schedule["market_open"] > now]
    row = upcoming.iloc[0]
    return row["market_open"].to_pydatetime(), row["market_close"].to_pydatetime()
