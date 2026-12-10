"""custom display username on users"""
from alembic import op

revision = "0007"
down_revision = "0006"


def upgrade():
    op.execute(
        """
        alter table users add column username text;
        alter table users add constraint users_username_length
            check (username is null or char_length(username) between 2 and 24);
        """)


def downgrade():
    op.execute(
        """
        alter table users drop constraint if exists users_username_length;
        alter table users drop column if exists username;
        """)
