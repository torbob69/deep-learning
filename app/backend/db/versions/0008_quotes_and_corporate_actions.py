"""latest bid/ask per stock (display only) and the dividend/split calendar"""
from alembic import op

revision = "0008"
down_revision = "0007"


def upgrade():
    op.execute(
        """
        create table quotes_latest (
            ticker text primary key references stocks(ticker),
            bid numeric(12,4),
            bid_size integer,
            ask numeric(12,4),
            ask_size integer,
            ts timestamptz not null
        );
        create table corporate_actions (
            ticker text not null references stocks(ticker),
            kind text not null check (kind in ('dividend', 'split')),
            ex_date date not null,
            special boolean not null default false,
            pay_date date,
            amount numeric(14,6),
            new_rate numeric(12,4),
            old_rate numeric(12,4),
            primary key (ticker, kind, ex_date, special)
        );
        create index on corporate_actions (ex_date);
        """)


def downgrade():
    op.execute("drop table if exists corporate_actions, quotes_latest")
