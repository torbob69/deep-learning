import hashlib
import logging
import os
import secrets
import time
from uuid import uuid4

import jwt
from fastapi import Depends, Header, HTTPException, Request
from jwt import PyJWKClient
from jwt.exceptions import PyJWKClientError, PyJWKSetError
from sqlalchemy import text

from api.deps import CLIENT_ID_PATTERN, get_conn

logger = logging.getLogger("volty.auth")

GOOGLE_CERTS_URL = "https://www.googleapis.com/oauth2/v3/certs"
GOOGLE_ISSUERS = {"accounts.google.com", "https://accounts.google.com"}
LEEWAY_SECONDS = 60
MAX_TOKEN_AGE_SECONDS = 3600
MAX_BEARER_LENGTH = 200

jwks_client = PyJWKClient(GOOGLE_CERTS_URL, cache_jwk_set=True, lifespan=3600, timeout=5, cooldown_duration=60)


class GoogleTokenError(Exception):
    pass


class EmailNotVerified(GoogleTokenError):
    pass


class GoogleUnavailable(Exception):
    pass


def verify_google(id_token):
    audience = os.environ.get("GOOGLE_WEB_CLIENT_ID", "")
    if not audience:
        raise GoogleUnavailable("GOOGLE_WEB_CLIENT_ID kosong")
    try:
        signing_key = jwks_client.get_signing_key_from_jwt(id_token)
        claims = jwt.decode(id_token, signing_key.key, algorithms=["RS256"], audience=audience,
                            leeway=LEEWAY_SECONDS,
                            options={"require": ["exp", "iat", "iss", "aud", "sub"]})
    except (PyJWKClientError, PyJWKSetError) as exc:
        if str(exc).startswith("Unable to find a signing key"):
            logger.warning("google token rejected: unknown kid")
            raise GoogleTokenError("kid tidak dikenal") from exc
        raise GoogleUnavailable("jwks tidak terjangkau") from exc
    except jwt.PyJWTError as exc:
        logger.warning("google token rejected: %s", type(exc).__name__)
        raise GoogleTokenError("token tidak valid") from exc
    except (OSError, ValueError) as exc:
        raise GoogleUnavailable("jwks tidak terjangkau") from exc
    if claims["iss"] not in GOOGLE_ISSUERS:
        logger.warning("google token rejected: issuer")
        raise GoogleTokenError("issuer salah")
    if time.time() - claims["iat"] > MAX_TOKEN_AGE_SECONDS:
        logger.warning("google token rejected: age %ds", int(time.time() - claims["iat"]))
        raise GoogleTokenError("token terlalu lama")
    verified = claims.get("email_verified")
    if verified is not True and verified != "true":
        raise EmailNotVerified("email belum terverifikasi")
    if not isinstance(claims["sub"], str) or not claims["sub"] or not claims.get("email"):
        raise GoogleTokenError("klaim tidak lengkap")
    return {"sub": claims["sub"], "email": claims["email"], "name": claims.get("name"),
            "picture": claims.get("picture")}


def hash_token(token):
    return hashlib.sha256(token.encode()).digest()


def create_session(conn, user_id, platform):
    token = secrets.token_urlsafe(32)
    expires_at = conn.execute(text(
        """insert into sessions (id, user_id, token_hash, platform, expires_at)
           values (:id, :u, :h, :p, now() + interval '30 days') returning expires_at"""),
        {"id": uuid4(), "u": user_id, "h": hash_token(token), "p": platform}).scalar()
    return token, expires_at


def find_session(conn, token):
    row = conn.execute(text(
        """select s.id as session_id, s.user_id, s.expires_at, s.last_seen_at, u.email, u.display_name,
                  u.avatar_url, u.username, s.created_at > now() - interval '10 minutes' as recent_login
           from sessions s join users u on u.id = s.user_id
           where s.token_hash = :h and s.revoked_at is null and s.expires_at > now()
             and s.created_at + interval '90 days' > now()"""), {"h": hash_token(token)}).mappings().first()
    if row is None:
        return None
    session = dict(row)
    touched = conn.execute(text(
        """update sessions set last_seen_at = now(),
               expires_at = least(now() + interval '30 days', created_at + interval '90 days')
           where id = :id and last_seen_at < now() - interval '1 hour' returning expires_at"""),
        {"id": session["session_id"]}).scalar()
    if touched is not None:
        session["expires_at"] = touched
    conn.commit()
    return session


def build_user(user_id, email, display_name, picture, username):
    return {"id": str(user_id), "email": email, "name": username or display_name, "picture": picture,
            "username": username}


def user_dict(session):
    return build_user(session["user_id"], session["email"], session["display_name"], session["avatar_url"],
                      session["username"])


def bearer_token(authorization):
    if authorization is None:
        return None
    scheme, _, token = authorization.partition(" ")
    token = token.strip()
    if scheme.lower() != "bearer" or not token or len(token) > MAX_BEARER_LENGTH:
        return None
    return token


def current_user(authorization: str | None = Header(default=None), conn=Depends(get_conn)):
    if authorization is None:
        return None
    token = bearer_token(authorization)
    session = None if token is None else find_session(conn, token)
    if session is None:
        raise HTTPException(status_code=401, detail="login diperlukan")
    return session


def require_user(user=Depends(current_user)):
    if user is None:
        raise HTTPException(status_code=401, detail="login diperlukan")
    return user


def new_user_client_id():
    return "u_" + secrets.token_hex(16)


def paper_account_id(request: Request,
                     x_client_id: str | None = Header(default=None, alias="X-Client-Id", pattern=CLIENT_ID_PATTERN),
                     user=Depends(current_user), conn=Depends(get_conn)):
    if user is not None:
        client_id = conn.execute(text("select client_id from paper_accounts where user_id = :u"),
                                 {"u": user["user_id"]}).scalar()
        conn.commit()
        if client_id is None:
            raise HTTPException(status_code=404, detail="akun latihan tidak ditemukan")
        return client_id
    if request.method != "GET":
        raise HTTPException(status_code=401, detail="login diperlukan")
    if x_client_id is None:
        raise HTTPException(status_code=422, detail="x-client-id: header wajib diisi")
    claimed = conn.execute(text("select user_id is not null from paper_accounts where client_id = :c"),
                           {"c": x_client_id}).scalar()
    conn.commit()
    if claimed:
        raise HTTPException(status_code=401, detail="login diperlukan")
    return x_client_id
