import logging
import re
import time
from threading import Lock
from typing import Optional

from fastapi import APIRouter, Depends, Header, HTTPException, Request

from api import queries, ratelimit
from api.deps import CLIENT_ID_PATTERN, get_conn
from api.schemas import FeedbackRequest, HeadlineCheckRequest
from core.aggregation import daily_summary
from ml import sentiment

router = APIRouter()
logger = logging.getLogger("volty.api")

# the model is not thread-safe to load and one request at a time keeps CPU/GPU use bounded
model_lock = Lock()


def resolve_client_id(request, body_client_id, header_client_id):
    client_id = body_client_id or header_client_id
    if client_id:
        return client_id
    if request.client is not None:
        return "ip:" + request.client.host
    return "anonymous"


def header_client(x_client_id: Optional[str] = Header(default=None, max_length=64)):
    if x_client_id is not None:
        if not re.fullmatch(CLIENT_ID_PATTERN, x_client_id):
            raise HTTPException(status_code=422, detail="X-Client-Id tidak valid")
    return x_client_id


@router.post("/headline/check")
def headline_check(body: HeadlineCheckRequest, request: Request,
                   header_client_id=Depends(header_client), conn=Depends(get_conn)):
    client_id = resolve_client_id(request, body.client_id, header_client_id)
    ratelimit.headline_client.check(client_id)
    ratelimit.headline_global.check("all")

    if body.ticker is not None and not queries.stock_exists(conn, body.ticker):
        raise HTTPException(status_code=404, detail="saham tidak ditemukan")

    started = time.perf_counter()
    try:
        with model_lock:
            result = sentiment.score_texts([body.text])[0]
    except Exception:
        logger.exception("headline scoring failed")
        raise HTTPException(status_code=503, detail="model sentimen belum siap")
    inference_ms = round((time.perf_counter() - started) * 1000)

    response = {
        "label": result["label"],
        "probs": {"negative": result["p_neg"], "neutral": result["p_neu"], "positive": result["p_pos"]},
        "score": result["score"],
        "confidence": result["confidence"],
        "inference_ms": inference_ms,
    }
    if body.ticker is not None:
        response["stock"] = stock_effect(conn, body.ticker, result)
    return response


def stock_effect(conn, ticker, result):
    latest = queries.latest_sentiment(conn, ticker)
    pairs = []
    day = None
    if latest is not None:
        day = latest[0]
        pairs = queries.day_scores(conn, ticker, day)
    s_today, n_today = daily_summary(pairs)
    pairs.append((result["score"], result["confidence"]))
    s_with, _ = daily_summary(pairs)
    return {"ticker": ticker, "day": day, "s_today": s_today, "n_today": n_today,
            "s_with_headline": s_with}


@router.post("/feedback/label", status_code=201)
def feedback_label(body: FeedbackRequest, request: Request,
                   header_client_id=Depends(header_client), conn=Depends(get_conn)):
    client_id = resolve_client_id(request, body.client_id, header_client_id)
    ratelimit.feedback_client.check(client_id)
    ratelimit.feedback_global.check("all")

    model_label = queries.headline_score_label(conn, body.headline_id)
    if model_label is None:
        raise HTTPException(status_code=404, detail="headline tidak ditemukan")
    feedback_id = queries.insert_feedback(conn, body.headline_id, model_label, body.user_label, client_id)
    return {"id": feedback_id, "headline_id": body.headline_id, "model_label": model_label,
            "user_label": body.user_label}
