"""upcoming earnings dates of the featured stocks, for the calendar page"""
from alembic import op

revision = "0009"
down_revision = "0008"


def upgrade():
    op.execute(
        """
        create table earnings_calendar (
            ticker text not null references stocks(ticker),
            day date not null,
            hour text not null default '',
            quarter smallint,
            year smallint,
            eps_estimate numeric(12,4),
            revenue_estimate numeric(20,0),
            primary key (ticker, day)
        );
        create index on earnings_calendar (day);
        """)


def downgrade():
    op.execute("drop table if exists earnings_calendar")
