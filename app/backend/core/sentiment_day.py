from datetime import date, datetime, time
from zoneinfo import ZoneInfo

NEW_YORK = ZoneInfo("America/New_York")
CUTOFF = time(9, 0)


def sentiment_day(published_at, trading_days):
    local = published_at.astimezone(NEW_YORK)
    for day in trading_days:
        cutoff = datetime.combine(day, CUTOFF, tzinfo=NEW_YORK)
        if local < cutoff:
            return day
    return None
