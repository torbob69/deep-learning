"""sign in with google: users, auth identities, sessions, paper account owner"""
from alembic import op

revision = "0006"
down_revision = "0005"


def upgrade():
    op.execute(
        """
        create table users (
            id uuid primary key default gen_random_uuid(),
            email text not null,
            display_name text,
            avatar_url text,
            created_at timestamptz not null default now(),
            last_login_at timestamptz
        );

        create table auth_identities (
            id bigserial primary key,
            user_id uuid not null references users(id) on delete cascade,
            provider text not null check (provider in ('google')),
            subject text not null,
            created_at timestamptz not null default now(),
            last_used_at timestamptz,
            unique (provider, subject)
        );
        create index auth_identities_user on auth_identities (user_id);

        create table sessions (
            id uuid primary key default gen_random_uuid(),
            user_id uuid not null references users(id) on delete cascade,
            token_hash bytea not null unique,
            platform text not null check (platform in ('web', 'android')),
            created_at timestamptz not null default now(),
            last_seen_at timestamptz not null default now(),
            expires_at timestamptz not null,
            revoked_at timestamptz
        );
        create index sessions_active_user on sessions (user_id) where revoked_at is null;
        create index sessions_expires_at on sessions (expires_at);

        alter table paper_accounts add column user_id uuid references users(id) on delete set null;
        create unique index paper_accounts_user on paper_accounts (user_id) where user_id is not null;
        """)


def downgrade():
    op.execute(
        """
        drop index if exists paper_accounts_user;
        alter table paper_accounts drop column if exists user_id;
        drop table if exists sessions;
        drop table if exists auth_identities;
        drop table if exists users;
        """)
