import os

os.environ.setdefault("DATABASE_URL", "sqlite://")
os.environ.setdefault("MODEL_DIR", "/models/test-model")
# read once when api.main is imported, so they must be fixed before any test imports it
os.environ["CORS_ORIGINS"] = "http://allowed.test, http://second.test,"
os.environ.pop("PRELOAD_MODEL", None)
