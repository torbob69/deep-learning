import logging
import os
import re
import secrets
from typing import Any, Literal

from fastapi import APIRouter, Depends, Header, HTTPException, Request, Response
from pydantic import BaseModel, Field
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError

from api import ratelimit
from api.auth import (EmailNotVerified, GoogleTokenError, GoogleUnavailable, build_user, create_session,
                      new_user_client_id, require_user, user_dict, verify_google)
from api.deps import CLIENT_ID_PATTERN, get_conn
from worker.trading import START_CASH, lock_account

router = APIRouter()
logger = logging.getLogger("volty.auth")


class GoogleLoginRequest(BaseModel):
    id_token: str = Field(min_length=1, max_length=4096)
    platform: Literal["web", "android"]


class UsernameRequest(BaseModel):
    username: Any


class DeleteAccountRequest(BaseModel):
    confirm: Literal["DELETE"]


USERNAME_MAX_INPUT = 200


def clean_username(raw):
    if raw is None:
        return None
    if not isinstance(raw, str) or len(raw) > USERNAME_MAX_INPUT:
        raise HTTPException(status_code=422, detail="nama pengguna tidak valid")
    cleaned = re.sub(" +", " ", raw.strip())
    if cleaned == "":
        return None
    for char in cleaned:
        if not (char.isalnum() or char in " ._-"):
            raise HTTPException(status_code=422, detail="nama pengguna tidak valid")
    if not 2 <= len(cleaned) <= 24:
        raise HTTPException(status_code=422, detail="nama pengguna tidak valid")
    return cleaned


def client_ip(request):
    if os.environ.get("TRUST_PROXY_HEADERS") == "1":
        forwarded = request.headers.get("cf-connecting-ip", "").strip()
        if forwarded:
            return forwarded[:64]
    return request.client.host if request.client is not None else "unknown"


def check_limits(request):
    ratelimit.auth_client.check("ip:" + client_ip(request))
    ratelimit.auth_global.check("all")


def check_user_limit(user):
    ratelimit.auth_user.check(str(user["user_id"]))


def upsert_user(conn, claims):
    conn.execute(text("select pg_advisory_xact_lock(hashtext(:s))"), {"s": "google:" + claims["sub"]})
    user_id = conn.execute(text(
        "select user_id from auth_identities where provider = 'google' and subject = :s"),
        {"s": claims["sub"]}).scalar()
    values = {"e": claims["email"], "n": claims["name"], "p": claims["picture"]}
    if user_id is not None:
        conn.execute(text(
            """update users set email = :e, display_name = :n, avatar_url = :p, last_login_at = now()
               where id = :u"""), {**values, "u": user_id})
        conn.execute(text(
            """update auth_identities set last_used_at = now()
               where provider = 'google' and subject = :s"""), {"s": claims["sub"]})
        return user_id
    user_id = conn.execute(text(
        """insert into users (email, display_name, avatar_url, last_login_at) values (:e, :n, :p, now())
           returning id"""), values).scalar()
    conn.execute(text(
        """insert into auth_identities (user_id, provider, subject, last_used_at)
           values (:u, 'google', :s, now())"""), {"u": user_id, "s": claims["sub"]})
    return user_id


def own_account(conn, user_id, lock=False):
    sql = "select client_id from paper_accounts where user_id = :u"
    return conn.execute(text(sql + (" for update" if lock else "")), {"u": user_id}).scalar()


def claim_account(conn, user_id, device_id):
    if own_account(conn, user_id, lock=True) is not None:
        return "kept_existing"
    device_owner = None
    device_exists = False
    if device_id is not None:
        row = conn.execute(text("select user_id from paper_accounts where client_id = :c for update"),
                           {"c": device_id}).first()
        if row is not None:
            device_exists = True
            device_owner = row[0]
        # a concurrent login may have created the account while this one waited for the device lock
        if own_account(conn, user_id) is not None:
            return "kept_existing"
    if device_exists and device_owner is None:
        conn.execute(text("update paper_accounts set user_id = :u, notify_id = :n where client_id = :c"),
                     {"u": user_id, "n": secrets.token_hex(16), "c": device_id})
        return "claimed"
    try:
        with conn.begin_nested():
            conn.execute(text(
                """insert into paper_accounts (client_id, cash, initial_cash, notify_id, user_id)
                   values (:c, :cash, :cash, :n, :u)"""),
                {"c": new_user_client_id(), "cash": START_CASH, "n": secrets.token_hex(16), "u": user_id})
    except IntegrityError:
        if own_account(conn, user_id) is None:
            raise
        return "kept_existing"
    return "created"


@router.post("/auth/google")
def google_login(body: GoogleLoginRequest, request: Request, conn=Depends(get_conn),
                 x_client_id: str | None = Header(default=None, alias="X-Client-Id", pattern=CLIENT_ID_PATTERN)):
    check_limits(request)
    try:
        claims = verify_google(body.id_token)
    except EmailNotVerified:
        raise HTTPException(status_code=403, detail="email belum terverifikasi")
    except GoogleTokenError:
        raise HTTPException(status_code=401, detail="token google tidak valid")
    except GoogleUnavailable:
        logger.exception("google verification unavailable")
        raise HTTPException(status_code=503, detail="login google belum tersedia")
    user_id = upsert_user(conn, claims)
    claim = claim_account(conn, user_id, x_client_id)
    token, expires_at = create_session(conn, user_id, body.platform)
    conn.commit()
    logger.info("login user_id=%s claim=%s", user_id, claim)
    username = conn.execute(text("select username from users where id = :u"), {"u": user_id}).scalar()
    user = build_user(user_id, claims["email"], claims["name"], claims["picture"], username)
    return {"token": token, "expires_at": expires_at, "user": user, "claim": claim}


@router.get("/auth/me")
def me(user=Depends(require_user)):
    check_user_limit(user)
    return {"user": user_dict(user), "expires_at": user["expires_at"]}


@router.patch("/auth/me")
def update_me(body: UsernameRequest, user=Depends(require_user), conn=Depends(get_conn)):
    check_user_limit(user)
    username = clean_username(body.username)
    conn.execute(text("update users set username = :n where id = :u"), {"n": username, "u": user["user_id"]})
    conn.commit()
    user["username"] = username
    return {"user": user_dict(user), "expires_at": user["expires_at"]}


@router.post("/auth/logout", status_code=204)
def logout(user=Depends(require_user), conn=Depends(get_conn)):
    check_user_limit(user)
    conn.execute(text("update sessions set revoked_at = now() where id = :id"), {"id": user["session_id"]})
    conn.commit()
    return Response(status_code=204)


@router.post("/auth/logout-all", status_code=204)
def logout_all(user=Depends(require_user), conn=Depends(get_conn)):
    check_user_limit(user)
    conn.execute(text("update sessions set revoked_at = now() where user_id = :u and revoked_at is null"),
                 {"u": user["user_id"]})
    conn.execute(text("update paper_accounts set notify_id = :n where user_id = :u"),
                 {"n": secrets.token_hex(16), "u": user["user_id"]})
    conn.commit()
    return Response(status_code=204)


@router.post("/auth/account/delete", status_code=204)
def delete_account(body: DeleteAccountRequest, user=Depends(require_user), conn=Depends(get_conn)):
    check_user_limit(user)
    if not user["recent_login"]:
        raise HTTPException(status_code=403, detail="login ulang diperlukan untuk menghapus akun")
    subjects = conn.execute(text("select subject from auth_identities where user_id = :u order by subject"),
                            {"u": user["user_id"]}).scalars().all()
    for subject in subjects:
        conn.execute(text("select pg_advisory_xact_lock(hashtext(:s))"), {"s": "google:" + subject})
    client_id = own_account(conn, user["user_id"])
    if client_id is not None and lock_account(conn, client_id, create=False) is not None:
        for table in ("paper_trades", "paper_positions", "paper_orders", "sim_jobs", "label_feedback"):
            conn.execute(text(f"delete from {table} where client_id = :c"), {"c": client_id})
        conn.execute(text("delete from paper_accounts where client_id = :c"), {"c": client_id})
    conn.execute(text("delete from users where id = :u"), {"u": user["user_id"]})
    conn.commit()
    logger.info("account deleted user_id=%s", user["user_id"])
    return Response(status_code=204)
