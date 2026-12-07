from fastapi import Path

from db.session import engine

TICKER_PATTERN = r"^[A-Za-z][A-Za-z.\-]{0,9}$"
CLIENT_ID_PATTERN = r"^[A-Za-z0-9_\-]{8,64}$"
HORIZONS = (1, 5, 10, 21, 63)
LEVELS = (0.8, 0.95)


def get_conn():
    with engine.connect() as conn:
        yield conn


def ticker_path(ticker: str = Path(pattern=TICKER_PATTERN)):
    return ticker.upper()

