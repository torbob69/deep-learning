"""live 5-minute bars, display only (never feeds prices_daily, vol_daily or sigma)"""
from alembic import op

revision = "0003"
down_revision = "0002"


def upgrade():
    op.execute(
        """
        create table prices_intraday (
            ticker text not null references stocks(ticker),
            ts timestamptz not null,
            open numeric(12,4) not null,
            high numeric(12,4) not null,
            low numeric(12,4) not null,
            close numeric(12,4) not null,
            volume bigint not null,
            primary key (ticker, ts)
        )
        """)


def downgrade():
    op.execute("drop table if exists prices_intraday")
