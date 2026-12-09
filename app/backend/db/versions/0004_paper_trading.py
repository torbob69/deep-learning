"""virtual-money paper trading ledger (own books, not Alpaca paper trading)"""
from alembic import op

revision = "0004"
down_revision = "0003"


def upgrade():
    op.execute(
        """
        create table paper_accounts (
            client_id text primary key,
            cash numeric(16,4) not null check (cash >= 0),
            initial_cash numeric(16,4) not null,
            notify_id text not null unique,
            created_at timestamptz not null default now()
        );

        create table paper_orders (
            id uuid primary key default gen_random_uuid(),
            client_id text not null references paper_accounts(client_id),
            ticker text not null references stocks(ticker),
            side text not null check (side in ('buy', 'sell')),
            type text not null check (type in ('market', 'limit', 'stop')),
            qty integer not null check (qty > 0),
            limit_price numeric(12,4),
            stop_price numeric(12,4),
            status text not null default 'open' check (status in ('open', 'filled', 'cancelled', 'rejected')),
            reason text,
            fill_price numeric(12,4),
            fill_bar_ts timestamptz,
            filled_at timestamptz,
            created_at timestamptz not null default now()
        );
        create index on paper_orders (client_id, created_at desc);
        create index paper_orders_open on paper_orders (created_at) where status = 'open';

        create table paper_positions (
            client_id text not null references paper_accounts(client_id),
            ticker text not null references stocks(ticker),
            qty integer not null check (qty > 0),
            avg_cost numeric(16,6) not null,
            primary key (client_id, ticker)
        );

        create table paper_trades (
            id bigserial primary key,
            client_id text not null references paper_accounts(client_id),
            order_id uuid not null references paper_orders(id),
            ticker text not null references stocks(ticker),
            side text not null,
            qty integer not null,
            price numeric(12,4) not null,
            bar_ts timestamptz not null,
            realized_pnl numeric(16,4),
            executed_at timestamptz not null default now()
        );
        create index on paper_trades (client_id, executed_at desc);
        """)


def downgrade():
    op.execute("drop table if exists paper_trades, paper_positions, paper_orders, paper_accounts")
