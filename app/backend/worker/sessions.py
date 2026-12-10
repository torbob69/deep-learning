from sqlalchemy import text

from db.session import engine


def delete_stale_sessions():
    with engine.begin() as conn:
        return conn.execute(text(
            """delete from sessions
               where expires_at < now() or created_at + interval '90 days' < now()
                  or revoked_at < now() - interval '30 days'""")).rowcount
