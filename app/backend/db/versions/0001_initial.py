"""initial schema (ARCHITECTURE 7.2)"""
from alembic import op

revision = "0001"
down_revision = None

TABLES = """
create table stocks (
    ticker text primary key,
    name text not null,
    sector text not null,
    aliases text[] not null default '{}',
    is_active boolean not null default true
);

create table headlines (
    id bigserial primary key,
    provider text not null,
    source_id text not null,
    url text not null unique,
    title text not null,
    title_norm text not null,
    summary text,
    source text,
    published_at timestamptz not null,
    sentiment_day date not null,
    is_duplicate boolean not null default false,
    fetched_at timestamptz not null default now(),
    unique (provider, source_id)
);
create index on headlines (sentiment_day);
create index on headlines (title_norm, published_at);

create table headline_stocks (
    headline_id bigint not null references headlines(id) on delete cascade,
    ticker text not null references stocks(ticker),
    is_relevant boolean not null,
    primary key (headline_id, ticker)
);

create table headline_scores (
    headline_id bigint primary key references headlines(id) on delete cascade,
    p_neg real not null,
    p_neu real not null,
    p_pos real not null,
    score real not null,
    label text not null,
    confidence real not null,
    model_version text not null,
    scored_at timestamptz not null default now()
);

create table sentiment_daily (
    ticker text not null references stocks(ticker),
    day date not null,
    s real not null,
    n int not null,
    primary key (ticker, day)
);

create table prices_daily (
    ticker text not null references stocks(ticker),
    day date not null,
    open numeric(12,4) not null,
    high numeric(12,4) not null,
    low numeric(12,4) not null,
    close numeric(12,4) not null,
    volume bigint not null,
    primary key (ticker, day)
);

create table vol_daily (
    ticker text not null references stocks(ticker),
    day date not null,
    sigma real not null,
    primary key (ticker, day)
);

create table vol_forecasts (
    ticker text not null references stocks(ticker),
    as_of_day date not null,
    h smallint not null,
    q10 real not null,
    q50 real not null,
    q90 real not null,
    config text not null,
    primary key (ticker, as_of_day, h, config)
);

create table kappa_fits (
    valid_from date primary key,
    kappa real not null,
    n_obs int not null,
    window_start date not null,
    window_end date not null,
    created_at timestamptz not null default now()
);

create table sim_jobs (
    id uuid primary key default gen_random_uuid(),
    client_id text not null,
    type text not null,
    params jsonb not null,
    status text not null default 'queued',
    progress smallint not null default 0,
    result jsonb,
    error text,
    created_at timestamptz not null default now(),
    started_at timestamptz,
    finished_at timestamptz
);
create index on sim_jobs (status, created_at);

create table events (
    id bigserial primary key,
    type text not null,
    payload jsonb not null,
    created_at timestamptz not null default now()
);

create table label_feedback (
    id bigserial primary key,
    headline_id bigint not null references headlines(id),
    model_label text not null,
    user_label text not null,
    client_id text not null,
    created_at timestamptz not null default now()
);

create table pipeline_runs (
    id bigserial primary key,
    job text not null,
    target_day date,
    status text not null,
    stats jsonb,
    error text,
    started_at timestamptz not null default now(),
    finished_at timestamptz
);
"""

DROP = """
drop table if exists pipeline_runs, label_feedback, events, sim_jobs, kappa_fits,
    vol_forecasts, vol_daily, prices_daily, sentiment_daily, headline_scores,
    headline_stocks, headlines, stocks cascade;
"""


def upgrade():
    op.execute(TABLES)


def downgrade():
    op.execute(DROP)
