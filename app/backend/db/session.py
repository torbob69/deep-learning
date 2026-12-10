import os

from sqlalchemy import create_engine

engine = create_engine(os.environ["DATABASE_URL"], pool_pre_ping=True, hide_parameters=True)


def listen_dsn():
    return engine.url.set(drivername="postgresql").render_as_string(hide_password=False)
