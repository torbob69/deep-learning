import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from sqlalchemy import text

from api import queries
from db.session import engine
from api.routers import forecast, headline, read

logger = logging.getLogger("volty.api")

app = FastAPI(title="volty")
app.include_router(read.router)
app.include_router(forecast.router)
app.include_router(headline.router)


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


@app.exception_handler(Exception)
async def unexpected_error(request: Request, exc: Exception):
    logger.exception("unhandled error")
    return JSONResponse(status_code=500, content={"detail": "terjadi kesalahan pada server"})


@app.get("/health")
def health():
    try:
        with engine.connect() as conn:
            conn.execute(text("select 1"))
            last_update = queries.last_fetch_time(conn)
    except Exception:
        logger.exception("health check failed")
        return JSONResponse(status_code=503,
                            content={"status": "error", "database": "error", "last_update": None})
    return {"status": "ok", "database": "ok", "last_update": last_update}
