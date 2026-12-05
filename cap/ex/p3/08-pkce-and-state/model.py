"""A model of the single-use state and the PKCE S256 pair, as chapter 3.08
describes them: a state kept server-side as its SHA-256 and spent by the read
that finds it, and a challenge sent on the authorize request that only the
holder of its verifier can redeem.

Standard library only. No socket, no file, no database: the state table is a
dict, the provider is a function. Every state, nonce, verifier and code is
made at run time from fresh random bytes and thrown away. The table's shape,
the provider names in it and the window are this model's own, not the
crate's; the only fixed values are RFC 7636's own test vector.
"""
import base64
import hashlib
import secrets


def b64u(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def s256(verifier: str) -> str:
    """RFC 7636 section 4.2: BASE64URL(SHA256(ASCII(code_verifier)))."""
    return b64u(hashlib.sha256(verifier.encode("ascii")).digest())


def secret() -> str:
    """32 random bytes, URL-safe, as the chapter's states and nonces are."""
    return b64u(secrets.token_bytes(32))


# --- 1. RFC 7636 Appendix B --------------------------------------------------
print("1. RFC 7636 Appendix B, the S256 test vector")
OCTETS = bytes([116, 24, 223, 180, 151, 153, 224, 37, 79, 250, 96, 125, 216,
                173, 187, 186, 22, 212, 37, 77, 105, 214, 191, 240, 91, 88,
                5, 88, 83, 132, 141, 121])
RFC_VERIFIER = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
RFC_CHALLENGE = "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM"
print("   verifier from the 32 octets equals the RFC's:", b64u(OCTETS) == RFC_VERIFIER)
print("   S256 of it:", s256(RFC_VERIFIER))
print("   equals the RFC's challenge:", s256(RFC_VERIFIER) == RFC_CHALLENGE)

# --- 2. a fresh pair -----------------------------------------------------------
print("2. a fresh pair for one attempt")
v = secret()
c = s256(v)
print(f"   verifier: {len(v)} URL-safe chars from 32 random bytes;"
      f" challenge: {len(c)} chars")
print("   the challenge is not the verifier:", c != v)
print("   a second attempt gets another verifier:", secret() != v)

# --- 3. the provider's side of the code -----------------------------------
print("3. the token request: a code is redeemed only with its verifier")
codes = {}  # code -> challenge, at the provider


def provider_authorize(challenge: str) -> str:
    code = secret()
    codes[code] = challenge
    return code


def provider_token(code: str, verifier):
    challenge = codes.pop(code, None)
    if challenge is None:
        return "400 invalid_grant (no such code)"
    if verifier is None or s256(verifier) != challenge:
        return "400 invalid_grant"
    return "200 tokens"


code = provider_authorize(c)
print("   the code, with no verifier:   ", provider_token(code, None))
code = provider_authorize(c)
print("   the code, another verifier:   ", provider_token(code, secret()))
code = provider_authorize(c)
print("   the code, the right verifier: ", provider_token(code, v))
print("   the same code again:          ", provider_token(code, v))

# --- 4. the state row ------------------------------------------------------------
print("4. the state: kept as its SHA-256, spent by the read that finds it")
WINDOW = 1          # the model's own window, in ticks of its own clock
clock = 0
rows = {}           # sha256(state) -> row


def start(provider: str, return_to: str, signed_in=None) -> str:
    state = secret()
    rows[hashlib.sha256(state.encode()).hexdigest()] = {
        "provider": provider, "return_to": return_to, "nonce": secret(),
        "account": signed_in, "minted": clock}
    return state


def take(state: str):
    """Read and delete in one step, as one DELETE ... RETURNING would."""
    return rows.pop(hashlib.sha256(state.encode()).hexdigest(), None)


def callback(provider: str, state: str) -> str:
    row = take(state)
    if row is None:
        return "refused: no such attempt"
    if clock - row["minted"] > WINDOW:
        return "refused: older than the window"
    if row["provider"] != provider:
        return "refused: minted for another provider"
    return f"accepted ({'connect' if row['account'] else 'sign in or sign up'})"


s = start("provider-a", "/home")
key = next(iter(rows))
print("   the row holds the state itself:", s in rows or s in rows[key].values())
print("   first callback:          ", callback("provider-a", s))
print("   the same callback again: ", callback("provider-a", s))
s = start("provider-a", "/home")
print("   finished at provider-b:  ", callback("provider-b", s))
print("   ...and then at provider-a:", callback("provider-a", s))
s = start("provider-a", "/home", signed_in="account-1")
print("   signed in when started:  ", callback("provider-a", s))
s = start("provider-a", "/home")
clock += WINDOW + 1
print("   past the window:         ", callback("provider-a", s))
print("   a state never minted:    ", callback("provider-a", secret()))
print("   rows left:", len(rows))
