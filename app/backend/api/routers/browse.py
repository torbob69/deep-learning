from typing import Optional

from fastapi import APIRouter, Depends, Query

from api import queries, ratelimit
from api.deps import TICKER_PATTERN, get_conn

router = APIRouter()

QUERY_PATTERN = r"^[A-Za-z0-9 .&'\-]{1,40}$"
TICKERS_PATTERN = rf"^{TICKER_PATTERN[1:-1]}(,{TICKER_PATTERN[1:-1]}){{0,49}}$"


@router.get("/stocks/browse")
def browse(q: Optional[str] = Query(default=None, pattern=QUERY_PATTERN),
           kind: Optional[str] = Query(default=None, pattern="^(stock|etf)$"),
           tickers: Optional[str] = Query(default=None, pattern=TICKERS_PATTERN),
           page: int = Query(default=1, ge=1, le=100),
           page_size: int = Query(default=25, ge=1, le=50),
           conn=Depends(get_conn)):
    ratelimit.browse_global.check("all")
    wanted = None if tickers is None else [t.upper() for t in tickers.split(",")]
    rows = queries.browse_rows(conn, q, kind, wanted, page_size, (page - 1) * page_size)
    items = []
    for ticker, name, sector, row_kind, extended, day, close, prev_close, _ in rows:
        change = None
        if close is not None and prev_close is not None:
            change = float(close) / float(prev_close) - 1
        items.append({"ticker": ticker, "name": name, "sector": sector, "kind": row_kind,
                      "tier": "extended" if extended else "core", "day": day,
                      "close": None if close is None else float(close), "change": change})
    total = rows[0][8] if rows else 0
    return {"total": total, "page": page, "page_size": page_size, "items": items}
