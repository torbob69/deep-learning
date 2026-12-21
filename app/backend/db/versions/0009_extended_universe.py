"""extended universe: US stocks and ETFs with prices, quotes and trading but no news, sentiment or forecast"""
from alembic import op

revision = "0009"
down_revision = "0008"


def upgrade():
    op.execute(
        """
        alter table stocks add column kind text not null default 'stock' check (kind in ('stock', 'etf'));
        alter table stocks add column extended boolean not null default false;
        create index on stocks (extended) where extended;
        """)


def downgrade():
    op.execute(
        """
        drop index if exists stocks_extended_idx;
        alter table stocks drop column extended;
        alter table stocks drop column kind;
        """)
