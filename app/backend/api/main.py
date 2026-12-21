import logging
import os
import threading
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import text

from api import queries, ws
from api.body_limit import LimitBodySize
from db.session import engine
from api.routers import actions, auth, browse, forecast, headline, live, paper, read, simulations
from ml import sentiment

logger = logging.getLogger("volty.api")


def preload_model():
    try:
        with headline.model_lock:
            sentiment.score_texts(["warm up"])
        logger.info("sentiment model preloaded")
    except Exception:
        logger.exception("sentiment model preload failed")


@asynccontextmanager
async def lifespan(app):
    if os.environ.get("PRELOAD_MODEL") == "1":
        threading.Thread(target=preload_model, name="preload_model", daemon=True).start()
    yield


app = FastAPI(title="volty", lifespan=lifespan)
# live before read: /stocks/live-prices must not be taken by /stocks/{ticker}
app.include_router(live.router)
app.include_router(actions.router)
app.include_router(browse.router)
app.include_router(read.router)
app.include_router(forecast.router)
app.include_router(headline.router)
app.include_router(simulations.router)
app.include_router(paper.router)
app.include_router(auth.router)
app.include_router(ws.router)


MAX_BODY_BYTES = 16 * 1024


@app.middleware("http")
async def limit_body_size(request: Request, call_next):
    length = request.headers.get("content-length")
    if length is not None and (not length.isdigit() or int(length) > MAX_BODY_BYTES):
        return JSONResponse(status_code=413, content={"detail": "body terlalu besar"})
    return await call_next(request)


@app.exception_handler(RequestValidationError)
async def validation_error(request: Request, exc: RequestValidationError):
    messages = []
    for error in exc.errors():
        location = ".".join(str(part) for part in error["loc"] if part != "body")
        messages.append(location + ": " + error["msg"])
    return JSONResponse(status_code=422, content={"detail": "; ".join(messages)})


# not an exception_handler(Exception): that one runs outside CORSMiddleware, so its 500 has no CORS headers
@app.middleware("http")
async def catch_unexpected_error(request: Request, call_next):
    try:
        return await call_next(request)
    except Exception:
        logger.exception("unhandled error")
        return JSONResponse(status_code=500, content={"detail": "terjadi kesalahan pada server"})


cors_origins = []
for origin in os.environ.get("CORS_ORIGINS", "").split(","):
    if origin.strip():
        cors_origins.append(origin.strip())

app.add_middleware(LimitBodySize, max_bytes=MAX_BODY_BYTES)

# must stay the last middleware added, so it is the outermost and covers every response
app.add_middleware(CORSMiddleware, allow_origins=cors_origins, allow_methods=["GET", "POST", "PATCH"],
                   allow_headers=["Content-Type", "X-Client-Id", "Authorization"], allow_credentials=False)


@app.get("/health")
def health():
    try:
        with engine.connect() as conn:
            conn.execute(text("select 1"))
            last_update = queries.last_fetch_time(conn)
            last_price_update = queries.last_price_time(conn)
    except Exception:
        logger.exception("health check failed")
        return JSONResponse(status_code=503,
                            content={"status": "error", "database": "error", "last_update": None,
                                     "last_price_update": None})
    return {"status": "ok", "database": "ok", "last_update": last_update,
            "last_price_update": last_price_update}
