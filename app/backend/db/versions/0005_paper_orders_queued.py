"""paper orders placed while the market is closed are flagged as queued"""
from alembic import op

revision = "0005"
down_revision = "0004"


def upgrade():
    op.execute("alter table paper_orders add column queued boolean not null default false")


def downgrade():
    op.execute("alter table paper_orders drop column queued")
