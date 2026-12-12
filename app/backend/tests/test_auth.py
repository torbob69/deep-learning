import base64
import hashlib
import hmac
import json
import os
import re
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from datetime import datetime, timedelta, timezone
from pathlib import Path
from types import SimpleNamespace

import jwt
import pytest
from alembic import command
from alembic.config import Config
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from fastapi.testclient import TestClient
from jwt import PyJWKClient
from jwt.algorithms import RSAAlgorithm
from sqlalchemy import create_engine, text

from api import auth, ratelimit
from api.auth import paper_account_id
from api.deps import CLIENT_ID_PATTERN, get_conn
from api.main import app
from api.routers import auth as auth_router
from api.routers import paper

TEST_DATABASE_URL = os.environ.get("TEST_DATABASE_URL")
needs_db = pytest.mark.skipif(not TEST_DATABASE_URL, reason="TEST_DATABASE_URL tidak diisi")

AUDIENCE = "web-client-id.apps.googleusercontent.com"
ALICE_DEVICE = "alice-client-0001"
BOB_DEVICE = "bob-client-000002"

BACKEND_DIR = Path(__file__).resolve().parent.parent


def migrate_to_auth(url):
    config = Config(str(BACKEND_DIR / "alembic.ini"))
    config.set_main_option("script_location", str(BACKEND_DIR / "db"))
    previous = os.environ["DATABASE_URL"]
    os.environ["DATABASE_URL"] = url
    try:
        command.upgrade(config, "0007")
    finally:
        os.environ["DATABASE_URL"] = previous


@pytest.fixture(scope="module")
def rsa_key():
    return rsa.generate_private_key(public_exponent=65537, key_size=2048)


@pytest.fixture
def fake_jwks(monkeypatch, rsa_key):
    monkeypatch.setenv("GOOGLE_WEB_CLIENT_ID", AUDIENCE)
    fake = SimpleNamespace(get_signing_key_from_jwt=lambda token: SimpleNamespace(key=rsa_key.public_key()))
    monkeypatch.setattr(auth, "jwks_client", fake)


def google_token(rsa_key, headers=None, **overrides):
    now = int(time.time())
    claims = {"iss": "https://accounts.google.com", "aud": AUDIENCE, "sub": "1234", "email": "a@example.test",
              "email_verified": True, "name": "Alice", "picture": "https://img.test/a.png",
              "iat": now, "exp": now + 3600}
    claims.update(overrides)
    for key in [key for key, value in claims.items() if value is None]:
        del claims[key]
    return jwt.encode(claims, rsa_key, algorithm="RS256", headers=headers)


def test_verify_google_accepts_valid_token(fake_jwks, rsa_key):
    result = auth.verify_google(google_token(rsa_key))
    assert result == {"sub": "1234", "email": "a@example.test", "name": "Alice", "picture": "https://img.test/a.png"}
    assert auth.verify_google(google_token(rsa_key, iss="accounts.google.com"))["sub"] == "1234"


def test_verify_google_accepts_cached_android_token_within_its_hour(fake_jwks, rsa_key):
    now = int(time.time())
    token = google_token(rsa_key, iat=now - 2307, exp=now + 1293)
    assert auth.verify_google(token)["sub"] == "1234"


@pytest.mark.parametrize("overrides", [
    {"iss": "https://evil.test"},
    {"aud": "other-client"},
    {"exp": int(time.time()) - 600},
    {"iat": int(time.time()) - 3700, "exp": int(time.time()) + 3600},
    {"sub": None},
    {"iat": None},
    {"iat": int(time.time()) + 3600, "exp": int(time.time()) + 7200},
])
def test_verify_google_rejects_bad_token(fake_jwks, rsa_key, overrides):
    with pytest.raises(auth.GoogleTokenError):
        auth.verify_google(google_token(rsa_key, **overrides))


def test_verify_google_rejects_unverified_email(fake_jwks, rsa_key):
    for value in (False, None, "false", "", 1):
        with pytest.raises(auth.EmailNotVerified):
            auth.verify_google(google_token(rsa_key, email_verified=value))


def test_verify_google_rejects_wrong_signature_and_algorithm(fake_jwks):
    other_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    with pytest.raises(auth.GoogleTokenError):
        auth.verify_google(google_token(other_key))
    with pytest.raises(auth.GoogleTokenError):
        auth.verify_google(jwt.encode({"sub": "1"}, "secret" * 8, algorithm="HS256"))
    with pytest.raises(auth.GoogleTokenError):
        auth.verify_google("not-a-jwt")


def test_verify_google_rejects_alg_none_and_key_confusion(fake_jwks, rsa_key):
    claims = {"iss": "https://accounts.google.com", "aud": AUDIENCE, "sub": "1", "email": "a@example.test",
              "email_verified": True, "iat": int(time.time()), "exp": int(time.time()) + 3600}
    with pytest.raises(auth.GoogleTokenError):
        auth.verify_google(jwt.encode(claims, None, algorithm="none"))
    public_pem = rsa_key.public_key().public_bytes(
        serialization.Encoding.PEM, serialization.PublicFormat.SubjectPublicKeyInfo)
    segments = []
    for part in ({"alg": "HS256", "typ": "JWT"}, claims):
        segments.append(base64.urlsafe_b64encode(json.dumps(part).encode()).rstrip(b"="))
    signing_input = b".".join(segments)
    signature = hmac.new(public_pem, signing_input, hashlib.sha256).digest()
    forged = (signing_input + b"." + base64.urlsafe_b64encode(signature).rstrip(b"=")).decode()
    with pytest.raises(auth.GoogleTokenError):
        auth.verify_google(forged)


def test_verify_google_without_configured_audience(monkeypatch, rsa_key):
    monkeypatch.delenv("GOOGLE_WEB_CLIENT_ID", raising=False)
    with pytest.raises(auth.GoogleUnavailable):
        auth.verify_google(google_token(rsa_key))


class JwksServer:
    def __init__(self, keys, delay=0):
        self.requests = 0
        outer = self
        body = json.dumps({"keys": keys}).encode()

        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):
                outer.requests += 1
                time.sleep(delay)
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.end_headers()
                try:
                    self.wfile.write(body)
                except OSError:
                    pass

            def log_message(self, *args):
                pass

        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.url = "http://127.0.0.1:%d/certs" % self.server.server_port
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()

    def stop(self):
        self.server.shutdown()
        self.server.server_close()


def public_jwk(rsa_key, kid):
    jwk = json.loads(RSAAlgorithm.to_jwk(rsa_key.public_key()))
    jwk.update({"kid": kid, "use": "sig", "alg": "RS256"})
    return jwk


@pytest.fixture
def jwks_server(monkeypatch, rsa_key):
    monkeypatch.setenv("GOOGLE_WEB_CLIENT_ID", AUDIENCE)
    servers = []

    def start(keys=None, delay=0, timeout=5):
        server = JwksServer(keys if keys is not None else [public_jwk(rsa_key, "kid-1")], delay)
        servers.append(server)
        monkeypatch.setattr(auth, "jwks_client", PyJWKClient(server.url, timeout=timeout, cooldown_duration=60))
        return server

    yield start
    for server in servers:
        server.stop()


def test_real_jwks_client_kid_lookup_and_unknown_kid(jwks_server, rsa_key):
    server = jwks_server()
    good = google_token(rsa_key, headers={"kid": "kid-1"})
    assert auth.verify_google(good)["sub"] == "1234"
    for kid in ("other-kid", "another-kid", None):
        headers = {"kid": kid} if kid else None
        with pytest.raises(auth.GoogleTokenError):
            auth.verify_google(google_token(rsa_key, headers=headers))
    assert auth.verify_google(good)["sub"] == "1234"
    assert server.requests == 1


def test_real_jwks_client_wrong_key_for_known_kid(jwks_server, rsa_key):
    other_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    jwks_server()
    with pytest.raises(auth.GoogleTokenError):
        auth.verify_google(google_token(other_key, headers={"kid": "kid-1"}))


def test_real_jwks_client_unreachable_and_slow_server_are_503(jwks_server, rsa_key, monkeypatch, limiters):
    monkeypatch.setattr(ratelimit.auth_client, "max_calls", 100)
    app.dependency_overrides[get_conn] = lambda: None
    web = TestClient(app)
    token = google_token(rsa_key, headers={"kid": "kid-1"})
    try:
        server = jwks_server()
        server.stop()
        with pytest.raises(auth.GoogleUnavailable):
            auth.verify_google(token)
        assert web.post("/auth/google", json={"id_token": token, "platform": "web"}).status_code == 503

        jwks_server(delay=2, timeout=0.3)
        started = time.monotonic()
        with pytest.raises(auth.GoogleUnavailable):
            auth.verify_google(token)
        assert time.monotonic() - started < 1.5
        assert web.post("/auth/google", json={"id_token": token, "platform": "web"}).status_code == 503

        jwks_server(keys=[])
        with pytest.raises(auth.GoogleUnavailable):
            auth.verify_google(token)
    finally:
        app.dependency_overrides.clear()


def fake_verify(id_token):
    if id_token == "bad":
        raise auth.GoogleTokenError("x")
    if id_token == "unverified":
        raise auth.EmailNotVerified("x")
    return {"sub": id_token, "email": id_token + "@example.test", "name": "Name " + id_token,
            "picture": "https://img.test/" + id_token}


@pytest.fixture
def limiters():
    for limiter in (ratelimit.auth_client, ratelimit.auth_global, ratelimit.paper_read_client,
                    ratelimit.paper_write_client, ratelimit.paper_global):
        limiter.reset()


@pytest.fixture
def client(monkeypatch, limiters):
    monkeypatch.setattr(auth_router, "verify_google", fake_verify)
    app.dependency_overrides[get_conn] = lambda: None
    yield TestClient(app)
    app.dependency_overrides.clear()


def login_request(client, id_token="alice", platform="web", device=None):
    headers = {"X-Client-Id": device} if device else {}
    return client.post("/auth/google", json={"id_token": id_token, "platform": platform}, headers=headers)


def test_login_errors(client):
    assert login_request(client, "bad").status_code == 401
    assert login_request(client, "bad").json() == {"detail": "token google tidak valid"}
    assert login_request(client, "unverified").status_code == 403
    assert login_request(client, "unverified").json() == {"detail": "email belum terverifikasi"}
    assert login_request(client, platform="ios").status_code == 422
    assert client.post("/auth/google", json={"platform": "web"}).status_code == 422


def test_login_rate_limit_is_per_ip_and_rotating_client_id_does_not_bypass(client, monkeypatch):
    monkeypatch.delenv("TRUST_PROXY_HEADERS", raising=False)
    for index in range(10):
        assert login_request(client, "bad", device="rotating-id-%04d" % index).status_code == 401
    assert login_request(client, "bad", device="rotating-id-9999").status_code == 429
    assert login_request(client, "bad").status_code == 429
    spoofed = client.post("/auth/google", json={"id_token": "bad", "platform": "web"},
                          headers={"CF-Connecting-IP": "203.0.113.9"})
    assert spoofed.status_code == 429


def test_login_rate_limit_uses_cloudflare_ip_only_when_trusted(client, monkeypatch):
    monkeypatch.setenv("TRUST_PROXY_HEADERS", "1")

    def attempt(ip):
        return client.post("/auth/google", json={"id_token": "bad", "platform": "web"},
                           headers={"CF-Connecting-IP": ip})

    for _ in range(10):
        assert attempt("203.0.113.1").status_code == 401
    assert attempt("203.0.113.1").status_code == 429
    assert attempt("203.0.113.2").status_code == 401


def test_login_global_cap_is_high_and_still_enforced(client, monkeypatch):
    assert ratelimit.auth_global.max_calls >= 600
    monkeypatch.setenv("TRUST_PROXY_HEADERS", "1")
    monkeypatch.setattr(ratelimit.auth_global, "max_calls", 1)
    first = client.post("/auth/google", json={"id_token": "bad", "platform": "web"},
                        headers={"CF-Connecting-IP": "203.0.113.1"})
    second = client.post("/auth/google", json={"id_token": "bad", "platform": "web"},
                         headers={"CF-Connecting-IP": "203.0.113.2"})
    assert (first.status_code, second.status_code) == (401, 429)


def test_anonymous_writes_and_missing_bearer_are_401(client):
    order = {"ticker": "NVDA", "side": "buy", "type": "market", "qty": 1}
    assert client.post("/paper/orders", json=order, headers={"X-Client-Id": ALICE_DEVICE}).status_code == 401
    cancel = "/paper/orders/6f1c0000-0000-0000-0000-000000000000/cancel"
    assert client.post(cancel, headers={"X-Client-Id": ALICE_DEVICE}).status_code == 401
    for method, path in (("get", "/auth/me"), ("post", "/auth/logout"), ("post", "/auth/logout-all")):
        response = getattr(client, method)(path)
        assert response.status_code == 401
        assert response.json() == {"detail": "login diperlukan"}
    assert client.post("/auth/account/delete", json={"confirm": "DELETE"}).status_code == 401
    assert client.get("/auth/me", headers={"Authorization": "Basic abc"}).status_code == 401


def test_invalid_bearer_on_paper_get_is_401_not_anonymous(client):
    for header in ("Bearer " + "x" * 500, "Basic abc", "Bearer"):
        response = client.get("/paper/account", headers={"X-Client-Id": ALICE_DEVICE, "Authorization": header})
        assert response.status_code == 401


def test_cors_allows_authorization_header(client):
    response = client.options("/auth/me", headers={
        "Origin": "http://allowed.test", "Access-Control-Request-Method": "GET",
        "Access-Control-Request-Headers": "authorization,content-type"})
    assert response.status_code == 200
    assert "authorization" in response.headers["access-control-allow-headers"].lower()
    assert "access-control-allow-credentials" not in response.headers


def test_cors_allows_patch_for_username_change(client):
    response = client.options("/auth/me", headers={
        "Origin": "http://allowed.test", "Access-Control-Request-Method": "PATCH",
        "Access-Control-Request-Headers": "authorization,content-type"})
    assert response.status_code == 200
    assert "PATCH" in response.headers["access-control-allow-methods"]


def test_bearer_token_parsing():
    assert auth.bearer_token("Bearer abc") == "abc"
    assert auth.bearer_token("bearer abc") == "abc"
    assert auth.bearer_token("Bearer") is None
    assert auth.bearer_token("Token abc") is None
    assert auth.bearer_token("Bearer " + "x" * 500) is None
    assert auth.bearer_token(None) is None


@pytest.fixture
def db(monkeypatch, limiters):
    engine = create_engine(TEST_DATABASE_URL)
    tables = ("users, paper_trades, paper_orders, paper_positions, paper_accounts, events, stocks, "
              "prices_intraday, pipeline_runs, sim_jobs, label_feedback, headlines")
    migrate_to_auth(TEST_DATABASE_URL)
    with engine.begin() as conn:
        conn.execute(text(f"truncate {tables} cascade"))
    monkeypatch.setattr(auth_router, "verify_google", fake_verify)

    def connection():
        with engine.connect() as conn:
            yield conn

    app.dependency_overrides[get_conn] = connection
    yield engine
    app.dependency_overrides.clear()
    with engine.begin() as conn:
        conn.execute(text(f"truncate {tables} cascade"))
    engine.dispose()


def bearer(token):
    return {"Authorization": "Bearer " + token}


def add_device_account(engine, client_id):
    with engine.begin() as conn:
        conn.execute(text("insert into paper_accounts (client_id, cash, initial_cash, notify_id) "
                          "values (:c, 100000, 100000, :n)"), {"c": client_id, "n": "n" + client_id})


def account_row(engine, client_id):
    with engine.connect() as conn:
        return conn.execute(text("select * from paper_accounts where client_id = :c"),
                            {"c": client_id}).mappings().first()


def user_accounts(engine, user_id):
    with engine.connect() as conn:
        return conn.execute(text("select client_id from paper_accounts where user_id = :u"),
                            {"u": user_id}).scalars().all()


@needs_db
def test_login_claims_device_account(db):
    client = TestClient(app)
    add_device_account(db, ALICE_DEVICE)
    assert client.get("/paper/account", headers={"X-Client-Id": ALICE_DEVICE}).status_code == 200
    before = account_row(db, ALICE_DEVICE)
    body = login_request(client, "alice", device=ALICE_DEVICE).json()
    assert body["claim"] == "claimed"
    assert body["user"]["email"] == "alice@example.test"
    assert body["user"]["name"] == "Name alice"
    assert body["user"]["picture"] == "https://img.test/alice"
    after = account_row(db, ALICE_DEVICE)
    assert str(after["user_id"]) == body["user"]["id"]
    assert after["notify_id"] != before["notify_id"]
    assert after["cash"] == before["cash"]

    account = client.get("/paper/account", headers=bearer(body["token"]))
    assert account.status_code == 200
    assert account.json()["notify"] == after["notify_id"]
    assert client.get("/paper/account", headers={"X-Client-Id": ALICE_DEVICE}).status_code == 401
    assert client.get("/paper/orders", headers={"X-Client-Id": ALICE_DEVICE}).status_code == 401
    assert client.get("/paper/account", headers={"X-Client-Id": BOB_DEVICE}).status_code == 200


@needs_db
def test_login_creates_account_without_device_or_with_foreign_device(db):
    client = TestClient(app)
    created = login_request(client, "alice").json()
    assert created["claim"] == "created"
    (client_id,) = user_accounts(db, created["user"]["id"])
    assert client_id.startswith("u_") and len(client_id) == 34
    assert re.match(CLIENT_ID_PATTERN, client_id)
    assert account_row(db, client_id)["cash"] == 100000

    no_account = login_request(client, "dave", device=BOB_DEVICE).json()
    assert no_account["claim"] == "created"
    assert account_row(db, BOB_DEVICE) is None

    add_device_account(db, ALICE_DEVICE)
    other = login_request(client, "bob", device=ALICE_DEVICE).json()
    assert other["claim"] == "claimed"
    third = login_request(client, "carol", device=ALICE_DEVICE).json()
    assert third["claim"] == "created"
    assert str(account_row(db, ALICE_DEVICE)["user_id"]) == other["user"]["id"]
    assert len(user_accounts(db, third["user"]["id"])) == 1


@needs_db
def test_login_keeps_existing_account_and_never_merges(db):
    client = TestClient(app)
    first = login_request(client, "alice").json()
    (own,) = user_accounts(db, first["user"]["id"])
    add_device_account(db, BOB_DEVICE)
    with db.begin() as conn:
        conn.execute(text("update paper_accounts set cash = 5 where client_id = :c"), {"c": BOB_DEVICE})
    before = account_row(db, BOB_DEVICE)

    again = login_request(client, "alice", device=BOB_DEVICE).json()
    assert again["claim"] == "kept_existing"
    assert again["user"]["id"] == first["user"]["id"]
    assert user_accounts(db, first["user"]["id"]) == [own]
    assert account_row(db, BOB_DEVICE) == before
    assert before["user_id"] is None


@needs_db
def test_repeat_login_is_idempotent(db):
    client = TestClient(app)
    add_device_account(db, ALICE_DEVICE)
    first = login_request(client, "alice", device=ALICE_DEVICE).json()
    notify = account_row(db, ALICE_DEVICE)["notify_id"]
    second = login_request(client, "alice", device=ALICE_DEVICE).json()
    assert second["claim"] == "kept_existing"
    assert second["user"]["id"] == first["user"]["id"]
    assert second["token"] != first["token"]
    assert user_accounts(db, first["user"]["id"]) == [ALICE_DEVICE]
    assert account_row(db, ALICE_DEVICE)["notify_id"] == notify
    with db.connect() as conn:
        assert conn.execute(text("select count(*) from users")).scalar() == 1
        assert conn.execute(text("select count(*) from auth_identities")).scalar() == 1


@needs_db
def test_login_refreshes_profile(db):
    client = TestClient(app)
    login_request(client, "alice")
    with db.begin() as conn:
        conn.execute(text("update users set display_name = 'Old', avatar_url = null, email = 'old@example.test'"))
    login_request(client, "alice")
    with db.connect() as conn:
        row = conn.execute(text("select email, display_name, avatar_url from users")).one()
    assert row == ("alice@example.test", "Name alice", "https://img.test/alice")


def run_in_threads(jobs):
    barrier = threading.Barrier(len(jobs))
    results = [None] * len(jobs)

    def run(index):
        barrier.wait()
        results[index] = jobs[index]()

    threads = [threading.Thread(target=run, args=(index,)) for index in range(len(jobs))]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(timeout=30)
    return results


def direct_login(engine, sub, device):
    with engine.connect() as conn:
        user_id = auth_router.upsert_user(conn, fake_verify(sub))
        claim = auth_router.claim_account(conn, user_id, device)
        conn.commit()
    return user_id, claim


@needs_db
def test_concurrent_logins_same_user_make_one_account(db):
    with db.begin() as conn:
        conn.execute(text("insert into paper_accounts (client_id, cash, initial_cash, notify_id) "
                          "values (:c, 100000, 100000, 'n')"), {"c": ALICE_DEVICE})
    results = run_in_threads([lambda: direct_login(db, "alice", ALICE_DEVICE) for _ in range(4)])
    assert sorted(claim for _, claim in results) == ["claimed", "kept_existing", "kept_existing", "kept_existing"]
    assert len({user_id for user_id, _ in results}) == 1
    assert user_accounts(db, results[0][0]) == [ALICE_DEVICE]

    with db.begin() as conn:
        conn.execute(text("truncate users, paper_accounts cascade"))
    results = run_in_threads([lambda: direct_login(db, "alice", None) for _ in range(4)])
    assert sorted(claim for _, claim in results) == ["created", "kept_existing", "kept_existing", "kept_existing"]
    assert len(user_accounts(db, results[0][0])) == 1


@needs_db
def test_concurrent_logins_of_two_users_claim_device_once(db):
    with db.begin() as conn:
        conn.execute(text("insert into paper_accounts (client_id, cash, initial_cash, notify_id) "
                          "values (:c, 100000, 100000, 'n')"), {"c": ALICE_DEVICE})
    results = run_in_threads([lambda: direct_login(db, "alice", ALICE_DEVICE),
                              lambda: direct_login(db, "bob", ALICE_DEVICE)])
    assert sorted(claim for _, claim in results) == ["claimed", "created"]
    for user_id, _ in results:
        assert len(user_accounts(db, user_id)) == 1


@needs_db
def test_session_lookup_stores_only_hash(db):
    client = TestClient(app)
    body = login_request(client, "alice", platform="android").json()
    with db.connect() as conn:
        row = conn.execute(text("select token_hash, platform, expires_at, created_at from sessions")).one()
    assert bytes(row[0]) == hashlib.sha256(body["token"].encode()).digest()
    assert row[1] == "android"
    assert 29 <= (row[2] - row[3]).days <= 30
    me = client.get("/auth/me", headers=bearer(body["token"]))
    assert me.status_code == 200
    assert me.json()["user"] == body["user"]
    assert datetime.fromisoformat(me.json()["expires_at"]) == row[2]
    assert client.get("/auth/me", headers=bearer(body["token"] + "x")).status_code == 401


@needs_db
def test_session_expiry_and_absolute_cap(db):
    client = TestClient(app)
    token = login_request(client, "alice").json()["token"]
    with db.begin() as conn:
        conn.execute(text("update sessions set expires_at = now() - interval '1 second'"))
    assert client.get("/auth/me", headers=bearer(token)).status_code == 401

    token = login_request(client, "alice").json()["token"]
    with db.begin() as conn:
        conn.execute(text("update sessions set created_at = now() - interval '91 days', "
                          "expires_at = now() + interval '5 days' where token_hash = :h"),
                     {"h": hashlib.sha256(token.encode()).digest()})
    assert client.get("/auth/me", headers=bearer(token)).status_code == 401


@needs_db
def test_session_slides_at_most_once_an_hour_and_respects_cap(db):
    client = TestClient(app)
    token = login_request(client, "alice").json()["token"]
    with db.begin() as conn:
        conn.execute(text("update sessions set last_seen_at = now() - interval '2 hours', "
                          "expires_at = now() + interval '10 days'"))
    client.get("/auth/me", headers=bearer(token))
    with db.connect() as conn:
        seen, expires, created = conn.execute(text("select last_seen_at, expires_at, created_at from sessions")).one()
    assert (datetime.now(timezone.utc) - seen).total_seconds() < 60
    assert 29 <= (expires - seen).days <= 30

    client.get("/auth/me", headers=bearer(token))
    with db.connect() as conn:
        assert conn.execute(text("select last_seen_at from sessions")).scalar() == seen

    with db.begin() as conn:
        conn.execute(text("update sessions set created_at = now() - interval '80 days', "
                          "last_seen_at = now() - interval '2 hours'"))
    client.get("/auth/me", headers=bearer(token))
    with db.connect() as conn:
        expires, created = conn.execute(text("select expires_at, created_at from sessions")).one()
    assert expires == created + timedelta(days=90)


@needs_db
def test_logout_revokes_only_this_session_and_logout_all_revokes_all(db):
    client = TestClient(app)
    first = login_request(client, "alice").json()["token"]
    second = login_request(client, "alice").json()["token"]
    other = login_request(client, "bob").json()["token"]
    assert client.post("/auth/logout", headers=bearer(first)).status_code == 204
    assert client.get("/auth/me", headers=bearer(first)).status_code == 401
    assert client.get("/auth/me", headers=bearer(second)).status_code == 200
    assert client.post("/auth/logout-all", headers=bearer(second)).status_code == 204
    assert client.get("/auth/me", headers=bearer(second)).status_code == 401
    assert client.get("/auth/me", headers=bearer(other)).status_code == 200


@needs_db
def test_paper_writes_with_session(db, monkeypatch):
    monkeypatch.setattr(paper, "utc_now", lambda: datetime(2026, 12, 12, 15, 0, tzinfo=timezone.utc))
    with db.begin() as conn:
        conn.execute(text("insert into stocks (ticker, name, sector, aliases) values ('NVDA', 'NVDA', 'Tech', '{}')"))
    client = TestClient(app)
    token = login_request(client, "alice").json()["token"]
    order = {"ticker": "NVDA", "side": "buy", "type": "limit", "qty": 1, "limit_price": 10}
    placed = client.post("/paper/orders", json=order, headers=bearer(token))
    assert placed.status_code == 201
    listed = client.get("/paper/orders", headers=bearer(token)).json()["orders"]
    assert [item["id"] for item in listed] == [placed.json()["id"]]
    assert client.post("/paper/orders", json=order).status_code == 401
    cancel = client.post("/paper/orders/" + placed.json()["id"] + "/cancel", headers=bearer(token))
    assert cancel.status_code == 200


@needs_db
def test_delete_account_removes_everything(db):
    client = TestClient(app)
    add_device_account(db, ALICE_DEVICE)
    alice = login_request(client, "alice", device=ALICE_DEVICE).json()
    bob = login_request(client, "bob", device=BOB_DEVICE).json()
    with db.begin() as conn:
        conn.execute(text("insert into stocks (ticker, name, sector, aliases) values ('NVDA', 'NVDA', 'Tech', '{}')"))
        for device in (ALICE_DEVICE, bob_account(conn)):
            order_id = conn.execute(text(
                """insert into paper_orders (client_id, ticker, side, type, qty, status)
                   values (:c, 'NVDA', 'buy', 'market', 1, 'filled') returning id"""), {"c": device}).scalar()
            conn.execute(text("insert into paper_positions (client_id, ticker, qty, avg_cost) "
                              "values (:c, 'NVDA', 1, 10)"), {"c": device})
            conn.execute(text("insert into paper_trades (client_id, order_id, ticker, side, qty, price, bar_ts) "
                              "values (:c, :o, 'NVDA', 'buy', 1, 10, now())"), {"c": device, "o": order_id})

    wrong = client.post("/auth/account/delete", json={"confirm": "delete"}, headers=bearer(alice["token"]))
    assert wrong.status_code == 422
    assert client.post("/auth/account/delete", json={}, headers=bearer(alice["token"])).status_code == 422
    done = client.post("/auth/account/delete", json={"confirm": "DELETE"}, headers=bearer(alice["token"]))
    assert done.status_code == 204
    assert client.get("/auth/me", headers=bearer(alice["token"])).status_code == 401
    with db.connect() as conn:
        assert conn.execute(text("select count(*) from users")).scalar() == 1
        assert conn.execute(text("select count(*) from sessions")).scalar() == 1
        assert conn.execute(text("select count(*) from auth_identities")).scalar() == 1
        for table in ("paper_accounts", "paper_orders", "paper_positions", "paper_trades"):
            assert conn.execute(text(f"select count(*) from {table}")).scalar() == 1
        assert conn.execute(text("select count(*) from paper_accounts where client_id = :c"),
                            {"c": ALICE_DEVICE}).scalar() == 0
    assert client.get("/auth/me", headers=bearer(bob["token"])).status_code == 200


def bob_account(conn):
    return conn.execute(text("select client_id from paper_accounts where user_id is not null "
                             "and client_id <> :c"), {"c": ALICE_DEVICE}).scalar()


@needs_db
def test_delete_account_without_paper_account(db):
    client = TestClient(app)
    token = login_request(client, "alice").json()["token"]
    with db.begin() as conn:
        conn.execute(text("delete from paper_accounts"))
    assert client.post("/auth/account/delete", json={"confirm": "DELETE"}, headers=bearer(token)).status_code == 204
    with db.connect() as conn:
        assert conn.execute(text("select count(*) from users")).scalar() == 0


@needs_db
def test_delete_account_also_removes_jobs_and_feedback(db):
    client = TestClient(app)
    add_device_account(db, ALICE_DEVICE)
    alice = login_request(client, "alice", device=ALICE_DEVICE).json()
    with db.begin() as conn:
        headline_id = conn.execute(text(
            """insert into headlines (provider, source_id, url, title, title_norm, published_at, sentiment_day)
               values ('p', 's', 'http://x.test/1', 't', 't', now(), current_date) returning id""")).scalar()
        for owner in (ALICE_DEVICE, BOB_DEVICE):
            conn.execute(text("insert into sim_jobs (client_id, type, params) values (:c, 'x', '{}')"), {"c": owner})
            conn.execute(text("insert into label_feedback (headline_id, model_label, user_label, client_id) "
                              "values (:h, 'a', 'b', :c)"), {"h": headline_id, "c": owner})
    done = client.post("/auth/account/delete", json={"confirm": "DELETE"}, headers=bearer(alice["token"]))
    assert done.status_code == 204
    with db.connect() as conn:
        for table in ("sim_jobs", "label_feedback"):
            owners = conn.execute(text(f"select client_id from {table}")).scalars().all()
            assert owners == [BOB_DEVICE]


@needs_db
def test_delete_account_needs_a_recent_login(db):
    client = TestClient(app)
    token = login_request(client, "alice").json()["token"]
    with db.begin() as conn:
        conn.execute(text("update sessions set created_at = now() - interval '11 minutes'"))
    stale = client.post("/auth/account/delete", json={"confirm": "DELETE"}, headers=bearer(token))
    assert stale.status_code == 403
    assert stale.json() == {"detail": "login ulang diperlukan untuk menghapus akun"}
    assert client.get("/auth/me", headers=bearer(token)).status_code == 200
    with db.connect() as conn:
        assert conn.execute(text("select count(*) from users")).scalar() == 1
        assert conn.execute(text("select count(*) from paper_accounts")).scalar() == 1

    fresh = login_request(client, "alice").json()["token"]
    assert client.post("/auth/account/delete", json={"confirm": "DELETE"}, headers=bearer(fresh)).status_code == 204
    with db.connect() as conn:
        assert conn.execute(text("select count(*) from users")).scalar() == 0


@needs_db
def test_invalid_bearer_on_paper_get_is_401(db):
    client = TestClient(app)
    token = login_request(client, "alice").json()["token"]
    for bad in (token + "x", "unknown-token"):
        response = client.get("/paper/account", headers={**bearer(bad), "X-Client-Id": BOB_DEVICE})
        assert response.status_code == 401
    assert client.get("/paper/account", headers=bearer(token)).status_code == 200


@needs_db
def test_anonymous_get_does_not_create_accounts(db):
    client = TestClient(app)
    view = client.get("/paper/account", headers={"X-Client-Id": ALICE_DEVICE}).json()
    assert view["cash"] == 100000 and view["equity"] == 100000 and view["positions"] == []
    assert view["notify"] is None
    assert client.get("/paper/orders", headers={"X-Client-Id": ALICE_DEVICE}).json() == {"orders": []}
    assert client.get("/paper/trades", headers={"X-Client-Id": ALICE_DEVICE}).json() == {"trades": []}
    with db.connect() as conn:
        assert conn.execute(text("select count(*) from paper_accounts")).scalar() == 0


@needs_db
def test_logout_all_rotates_notify_id_and_user_limit_applies(db, monkeypatch):
    client = TestClient(app)
    first = login_request(client, "alice").json()
    second = login_request(client, "alice").json()["token"]
    (client_id,) = user_accounts(db, first["user"]["id"])
    before = account_row(db, client_id)["notify_id"]
    assert client.post("/auth/logout-all", headers=bearer(second)).status_code == 204
    assert account_row(db, client_id)["notify_id"] != before

    token = login_request(client, "alice").json()["token"]
    ratelimit.auth_user.reset()
    monkeypatch.setattr(ratelimit.auth_user, "max_calls", 2)
    codes = [client.get("/auth/me", headers=bearer(token)).status_code for _ in range(3)]
    assert codes == [200, 200, 429]


@needs_db
def test_apply_fill_does_not_recreate_a_deleted_account(db):
    from worker.trading import apply_fill
    order = {"id": "6f1c0000-0000-0000-0000-000000000000", "client_id": ALICE_DEVICE, "ticker": "NVDA",
             "side": "buy", "qty": 1}
    with db.begin() as conn:
        assert apply_fill(conn, order, 10, datetime.now(timezone.utc)) is None
    assert account_row(db, ALICE_DEVICE) is None


def set_username(client, token, value):
    return client.patch("/auth/me", json={"username": value}, headers=bearer(token))


def test_patch_me_requires_bearer(client):
    response = client.patch("/auth/me", json={"username": "Budi"})
    assert response.status_code == 401
    assert response.json() == {"detail": "login diperlukan"}


def test_clean_username_rules():
    clean = auth_router.clean_username
    assert clean("  Budi   Santoso  ") == "Budi Santoso"
    assert clean("a.b_c-d 9") == "a.b_c-d 9"
    assert clean("Zoë Çelik") == "Zoë Çelik"
    assert clean("   ") is None and clean("") is None and clean(None) is None
    assert clean("x" * 24) == "x" * 24
    for bad in ("a", " a ", "x" * 25, "<b>hi</b>", "a&b", "bob\tx", "bob\r\nx", "bo\x00b", "a'b", 'a"b', "a;b", 5, ["ab"]):
        with pytest.raises(auth_router.HTTPException) as caught:
            clean(bad)
        assert caught.value.status_code == 422
        assert caught.value.detail == "nama pengguna tidak valid"


@needs_db
def test_username_set_trim_collapse_and_payload_shape(db):
    client = TestClient(app)
    login = login_request(client, "alice").json()
    assert login["user"]["name"] == "Name alice"
    assert login["user"]["username"] is None
    assert set(login["user"]) == {"id", "email", "name", "picture", "username"}

    response = set_username(client, login["token"], "  Budi    Santoso ")
    assert response.status_code == 200
    user = response.json()["user"]
    assert user["username"] == "Budi Santoso"
    assert user["name"] == "Budi Santoso"
    assert user["id"] == login["user"]["id"] and user["email"] == "alice@example.test"
    assert user["picture"] == "https://img.test/alice"
    assert "expires_at" in response.json()

    me = client.get("/auth/me", headers=bearer(login["token"])).json()
    assert me["user"] == user
    with db.connect() as conn:
        row = conn.execute(text("select display_name, username from users")).one()
    assert row == ("Name alice", "Budi Santoso")


@needs_db
def test_username_invalid_values_are_rejected_and_keep_old_value(db):
    client = TestClient(app)
    token = login_request(client, "alice").json()["token"]
    assert set_username(client, token, "Budi").status_code == 200
    for bad in ("a", " a ", "x" * 25, "<script>", "a<b", "bob\tx", "a/b", 7, ["ab"]):
        response = set_username(client, token, bad)
        assert response.status_code == 422
        assert response.json() == {"detail": "nama pengguna tidak valid"}
    assert client.patch("/auth/me", json={}, headers=bearer(token)).status_code == 422
    assert client.get("/auth/me", headers=bearer(token)).json()["user"]["username"] == "Budi"
    assert set_username(client, token, "xy").status_code == 200
    assert set_username(client, token, "x" * 24).status_code == 200


@needs_db
def test_username_cleared_by_empty_or_null_falls_back_to_google_name(db):
    client = TestClient(app)
    token = login_request(client, "alice").json()["token"]
    for empty in ("", "   ", None):
        assert set_username(client, token, "Budi").json()["user"]["name"] == "Budi"
        user = set_username(client, token, empty).json()["user"]
        assert user["username"] is None
        assert user["name"] == "Name alice"
    with db.connect() as conn:
        assert conn.execute(text("select username from users")).scalar() is None


@needs_db
def test_username_not_overwritten_by_later_login(db):
    client = TestClient(app)
    first = login_request(client, "alice").json()
    set_username(client, first["token"], "Budi")
    with db.begin() as conn:
        conn.execute(text("update users set display_name = 'Old'"))
    again = login_request(client, "alice").json()
    assert again["user"]["username"] == "Budi"
    assert again["user"]["name"] == "Budi"
    with db.connect() as conn:
        assert conn.execute(text("select display_name, username from users")).one() == ("Name alice", "Budi")


@needs_db
def test_username_is_not_unique_and_user_limit_applies(db, monkeypatch):
    client = TestClient(app)
    alice = login_request(client, "alice").json()["token"]
    bob = login_request(client, "bob").json()["token"]
    assert set_username(client, alice, "Same").status_code == 200
    assert set_username(client, bob, "Same").status_code == 200
    ratelimit.auth_user.reset()
    monkeypatch.setattr(ratelimit.auth_user, "max_calls", 2)
    codes = [set_username(client, alice, "Same").status_code for _ in range(3)]
    assert codes == [200, 200, 429]


@needs_db
def test_username_check_constraint_and_migration_roundtrip(db):
    client = TestClient(app)
    login_request(client, "alice")
    from sqlalchemy.exc import IntegrityError
    for bad in ("a", "x" * 25):
        with pytest.raises(IntegrityError):
            with db.begin() as conn:
                conn.execute(text("update users set username = :n"), {"n": bad})
    config = Config(str(BACKEND_DIR / "alembic.ini"))
    config.set_main_option("script_location", str(BACKEND_DIR / "db"))
    previous = os.environ["DATABASE_URL"]
    os.environ["DATABASE_URL"] = TEST_DATABASE_URL
    try:
        command.downgrade(config, "0006")
        with db.connect() as conn:
            columns = conn.execute(text("select column_name from information_schema.columns "
                                        "where table_name = 'users'")).scalars().all()
        assert "username" not in columns
        command.upgrade(config, "0007")
    finally:
        os.environ["DATABASE_URL"] = previous
    with db.connect() as conn:
        assert conn.execute(text("select username from users")).scalar() is None
