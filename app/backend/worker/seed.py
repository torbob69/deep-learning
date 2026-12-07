import csv
from pathlib import Path

from sqlalchemy import text

from db.session import engine

CSV_PATH = Path(__file__).resolve().parent.parent / "data" / "stocks.csv"

UPSERT = text(
    """
    insert into stocks (ticker, name, sector, aliases)
    values (:ticker, :name, :sector, :aliases)
    on conflict (ticker) do update
    set name = excluded.name, sector = excluded.sector, aliases = excluded.aliases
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


if __name__ == "__main__":
    print("stocks seeded:", seed_stocks())
