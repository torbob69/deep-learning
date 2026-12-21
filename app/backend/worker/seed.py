import csv
from pathlib import Path

from sqlalchemy import text

from db.session import engine

CSV_PATH = Path(__file__).resolve().parent.parent / "data" / "stocks.csv"
UNIVERSE_PATH = Path(__file__).resolve().parent.parent / "data" / "universe.csv"

UPSERT = text(
    """
    insert into stocks (ticker, name, sector, aliases)
    values (:ticker, :name, :sector, :aliases)
    on conflict (ticker) do update
    set name = excluded.name, sector = excluded.sector, aliases = excluded.aliases
    """
)


# extended rows never overwrite a core stock, and they stay out of the news, sentiment and forecast jobs (is_active false)
UPSERT_EXTENDED = text(
    """
    insert into stocks (ticker, name, sector, kind, is_active, extended)
    values (:ticker, :name, :sector, :kind, false, true)
    on conflict (ticker) do update
    set name = excluded.name, sector = excluded.sector, kind = excluded.kind
    where stocks.extended
    """
)


def load_stocks():
    rows = []
    with open(CSV_PATH, newline="", encoding="utf-8") as file:
        for row in csv.DictReader(file):
            aliases = [a for a in row["aliases"].split("|") if a]
            rows.append({"ticker": row["ticker"], "name": row["name"],
                         "sector": row["sector"], "aliases": aliases})
    return rows


def seed_stocks():
    rows = load_stocks()
    with engine.begin() as conn:
        conn.execute(UPSERT, rows)
    return len(rows)


def seed_universe():
    with open(UNIVERSE_PATH, newline="", encoding="utf-8") as file:
        rows = list(csv.DictReader(file))
    with engine.begin() as conn:
        conn.execute(UPSERT_EXTENDED, rows)
    return len(rows)


if __name__ == "__main__":
    print("stocks seeded:", seed_stocks(), "extended:", seed_universe())
