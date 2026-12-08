"""allow distinct headlines to share a url"""
from alembic import op

revision = "0002"
down_revision = "0001"


def upgrade():
    op.execute("alter table headlines drop constraint headlines_url_key")


def downgrade():
    # gagal kalau sudah ada url kembar; baris berita sengaja tidak dihapus otomatis
    op.execute("alter table headlines add constraint headlines_url_key unique (url)")
