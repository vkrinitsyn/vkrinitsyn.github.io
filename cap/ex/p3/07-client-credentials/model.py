"""A model of a service account's client-credentials way in, as chapter 3.07
describes it: one row, a secret kept as its SHA-256, a signed token, and a
current check that reads the row again.

Standard library only. The database is an in-memory SQLite, gone when the
program ends. Every secret and key is made at run time and thrown away; the
output cuts them. The table, its columns, the API key's prefix, the token's
lifetime and the token's claims are this model's own, not the crate's.
"""
import base64
import hashlib
import hmac
import json
import secrets
import sqlite3
import time
import uuid

TTL_S = 600          # the model's own lifetime; the crate's default is not printed
KEY_PREFIX = "model_"  # the model's own prefix; the crate's is not printed


def b64u(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def b64u_dec(text: str) -> bytes:
    return base64.urlsafe_b64decode(text + "=" * (-len(text) % 4))


def sha256_hex(text: str) -> str:
    return hashlib.sha256(text.encode()).hexdigest()


db = sqlite3.connect(":memory:")
db.execute("""CREATE TABLE machine (
    id TEXT PRIMARY KEY, name TEXT UNIQUE NOT NULL, role TEXT NOT NULL,
    grp TEXT NOT NULL, client_secret_sha256 TEXT, api_key_sha256 TEXT,
    is_on INTEGER NOT NULL DEFAULT 1, stamp REAL NOT NULL)""")
queries = 0


def q(sql, *args):
    global queries
    queries += 1
    return db.execute(sql, args).fetchone()


# ---- the row -----------------------------------------------------------------

def create(name, role, groups):
    if ":" in name:
        raise ValueError("a name may not contain ':'")
    i = str(uuid.uuid4())
    db.execute("INSERT INTO machine (id, name, role, grp, stamp) VALUES (?,?,?,?,?)",
               (i, name, role, json.dumps(groups), time.time()))
    return i


def rotate_client_secret(i):
    s = b64u(secrets.token_bytes(32))          # 32 random bytes, shown once
    db.execute("UPDATE machine SET client_secret_sha256 = ?, stamp = ? WHERE id = ?",
               (sha256_hex(s), time.time(), i))
    return s


def rotate_api_key(i):
    k = KEY_PREFIX + b64u(secrets.token_bytes(32))
    db.execute("UPDATE machine SET api_key_sha256 = ?, stamp = ? WHERE id = ?",
               (sha256_hex(k), time.time(), i))
    return k


def set_on(i, on):
    db.execute("UPDATE machine SET is_on = ?, stamp = ? WHERE id = ?", (int(on), time.time(), i))


# ---- the lookups: the database finds the row or it does not ------------------

def by_client_credentials(name, secret):
    return q("SELECT id, name, role, grp FROM machine WHERE name = ? AND "
             "client_secret_sha256 = ? AND is_on = 1", name, sha256_hex(secret))


def by_api_key(key):
    if not key.startswith(KEY_PREFIX):
        return None                               # turned away before any query
    return q("SELECT id, name, role, grp FROM machine WHERE api_key_sha256 = ? AND is_on = 1",
             sha256_hex(key))


# ---- the token ---------------------------------------------------------------

def sign(key, claims, alg="HS256"):
    head = b64u(json.dumps({"alg": alg, "typ": "JWT"}).encode())
    body = b64u(json.dumps(claims).encode())
    mac = hmac.new(key, f"{head}.{body}".encode(), hashlib.sha256).digest()
    return f"{head}.{body}.{b64u(mac)}"


def signature_check(key, token):
    """The key decides the algorithm; the token's header is not asked."""
    try:
        head, body, mac = token.split(".")
    except ValueError:
        return None
    if json.loads(b64u_dec(head)).get("alg") != "HS256":
        return None
    want = hmac.new(key, f"{head}.{body}".encode(), hashlib.sha256).digest()
    if not hmac.compare_digest(want, b64u_dec(mac)):
        return None
    claims = json.loads(b64u_dec(body))
    if "exp" not in claims or "sub" not in claims or claims["exp"] < int(time.time()):
        return None
    return claims


def current_check(key, token):
    """The signature check, then the row: on, and not rotated or switched since
    the token's second. The role comes from the row."""
    c = signature_check(key, token)
    if c is None:
        return None
    return q("SELECT name, role FROM machine WHERE id = ? AND is_on = 1 AND "
             "CAST(stamp AS INTEGER) <= ?", c["sub"], c["iat"])


def token_endpoint(key, form, basic=None):
    """RFC 6749 section 4.4. Returns (status, headers, body)."""
    if form.get("grant_type") != "client_credentials":
        return 400, {}, {"error": "unsupported_grant_type"}
    if basic:
        cid, _, csec = base64.b64decode(basic).decode().partition(":")
    else:
        cid, csec = form.get("client_id"), form.get("client_secret")
    row = by_client_credentials(cid, csec) if cid and csec else None
    if row is None:
        return 401, {}, {"error": "invalid_client"}
    now = int(time.time())
    tok = sign(key, {"sub": row[0], "iat": now, "exp": now + TTL_S})
    return 200, {"Cache-Control": "no-store"}, {
        "access_token": tok, "token_type": "Bearer", "expires_in": TTL_S}


def shown(status, headers, body):
    if "access_token" not in body:
        return f"{status} {body['error']}"
    return (f"{status} token_type={body['token_type']} access_token=[JWT, cut] "
            f"expires_in=[cut] Cache-Control: {headers['Cache-Control']}")


# ---- the run -----------------------------------------------------------------

key = secrets.token_bytes(32)                     # the model's signing key, thrown away

print("1. one row, no way in until one is set")
try:
    create("etl:x", "app_ro", [])
except ValueError as e:
    print("   name 'etl:x':", e)
a = create("etl", "app_ro", ["loaders"])
print("   made 'etl'; a token asked for before a secret is set:",
      shown(*token_endpoint(key, {"grant_type": "client_credentials",
                                  "client_id": "etl", "client_secret": "anything"})))

s1 = rotate_client_secret(a)
print(f"   secret made: {len(s1)} URL-safe chars from 32 random bytes; the row keeps "
      f"{len(sha256_hex(s1))} hex chars of SHA-256")
print("   the secret is in the row:", s1 in str(db.execute("SELECT * FROM machine").fetchall()))

print("2. the token endpoint")
basic = base64.b64encode(f"etl:{s1}".encode()).decode()
print("   form fields:", shown(*token_endpoint(key, {"grant_type": "client_credentials",
                                                    "client_id": "etl", "client_secret": s1})))
print("   HTTP Basic: ", shown(*token_endpoint(key, {"grant_type": "client_credentials"}, basic)))
cid, _, csec = base64.b64decode(base64.b64encode(b"etl:s3cr:et")).decode().partition(":")
print(f"   Basic 'etl:s3cr:et' splits at the first colon: id {cid!r}, secret {csec!r}")
for label, form in [
        ("another grant", {"grant_type": "password", "client_id": "etl", "client_secret": s1}),
        ("no credentials", {"grant_type": "client_credentials"}),
        ("unknown name", {"grant_type": "client_credentials", "client_id": "nobody", "client_secret": s1}),
        ("wrong secret", {"grant_type": "client_credentials", "client_id": "etl", "client_secret": s1[:-1] + "A"}),
]:
    print(f"   {label + ':':16}", shown(*token_endpoint(key, form)))
set_on(a, False)
print(f"   {'switched off:':16}", shown(*token_endpoint(key, {"grant_type": "client_credentials",
                                                              "client_id": "etl", "client_secret": s1})))
set_on(a, True)
time.sleep(1.1)

print("3. the token is a claim; the row is the authority")
_, _, body = token_endpoint(key, {"grant_type": "client_credentials",
                                  "client_id": "etl", "client_secret": s1})
t = body["access_token"]
print("   claims in the model's token:", sorted(json.loads(b64u_dec(t.split(".")[1]))))
print("   signature check, the right key:", signature_check(key, t) is not None,
      "| another key:", signature_check(secrets.token_bytes(32), t) is not None)
h, b, m = t.split(".")
other = b64u(json.dumps({"alg": "none", "typ": "JWT"}).encode())
print("   a header that names another algorithm:", signature_check(key, f"{other}.{b}.{m}") is not None)
print("   current check:", current_check(key, t))
db.execute("UPDATE machine SET role = 'app_rw' WHERE id = ?", (a,))
print("   role changed in the row; current check:", current_check(key, t))
time.sleep(1.1)
set_on(a, False)
print("   switched off:", current_check(key, t))
set_on(a, True)
print("   switched on again, the old token:", current_check(key, t))
time.sleep(1.1)
_, _, body = token_endpoint(key, {"grant_type": "client_credentials",
                                  "client_id": "etl", "client_secret": s1})
t2 = body["access_token"]
print("   a token issued after the switch:", current_check(key, t2))

print("4. an API key is looked up by its hash")
time.sleep(1.1)
k = rotate_api_key(a)
print("   the API key rotated a second later; that token:", current_check(key, t2))
n = queries
print("   a string without the prefix:", by_api_key("nope"), f"| queries run: {queries - n}")
n = queries
print("   the key:", by_api_key(k), f"| queries run: {queries - n}")

print("5. rotation and the switch are the whole of revocation")
s2 = rotate_client_secret(a)
print("   old secret:", by_client_credentials("etl", s1) is not None,
      "| new secret:", by_client_credentials("etl", s2) is not None)
set_on(a, False)
print("   switched off - secret:", by_client_credentials("etl", s2) is not None,
      "| API key:", by_api_key(k) is not None)
