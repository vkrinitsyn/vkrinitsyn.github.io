---
published: false
---

# 5.10 JWT against DPoP - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`.

| Claim | Status |
|---|---|
| RFC 7519 shape; RFC 6750 bearer rule; RFC 8725 verifier rules | external - the RFCs |
| Claims `u`, `aud: ytui`, `sub` (not trusted; group read per request), `exp` one hour | **shipped** - `auth.rs` `Claims`, `new_token_value`, `TOKEN_LIFE_SECS`, `authenticate` (`current_group`) |
| HS256 with a purpose key | **shipped** - `config.rs` `ALGORITHM`, `new_jwt_key_header`, `SESSION_JWT` |
| Private cookie `Authentication`, encrypted with a second purpose key, path `/`, HttpOnly, Secure, SameSite=Strict, a week | **shipped** - `auth.rs` `SESSION_COOKIE`, `cookie_key`, `session_cookie`, `SESSION_COOKIE_DAYS` |
| No route takes an `Authorization` header | **derived** - `authenticate` reads the cookie only |
| `PATCH /auth` re-issues with the group read now | **shipped** - `refresh_token` |
| Cookie flags, refresh, changed cookie 401 | **tested** - S2 `a1_the_session_cookie_is_secure_httponly_strict`, `c1_refresh_needs_the_json_type_and_gives_a_new_cookie`, `g2_a_changed_cookie_is_401` |
| The login answer's body carries the token; the copy opens nothing alone | **derived** - `login` returns `new_token`'s `(jar, token)`; `authenticate` reads only the private cookie |
| RFC 9449 elements and RFC 8705 as the other binding | external - the RFCs |
| RSA-2048 RSASSA-PKCS1-v1_5/SHA-256, non-extractable, page memory; JWK once at login; login/register carry no proof | **shipped** - `web/src/dpop.ts` `generateKeypair`; `web/src/api.ts` `login` (`dpop: false`), `register` (no key) |
| Proof header and claims; `htu` = origin + path, query cut | **shipped** - `dpop.ts` `createProof`; `api.ts` `send` |
| Server checks: stored JWK (header key unused), `htm`, `htu` path+query as sent, `iat` +/-30 s, `jti` non-empty and unseen, kept 60 s; failure 401 | **shipped** - `auth.rs` `verify_dpop_key`, `htu_target`, `DPOP_SEEN`, `authenticate` |
| Replay, another query, old `iat` refused | **shipped** - unit test `[review L10]` `a_dpop_proof_is_bound_to_its_query_and_used_once` (not in a read run) |
| Valid proofs accepted from a browser | **tested** - S9 (all five), S13 `c1` (browser signed in with a key; `tests/screens_test.rs` doc) |
| Target as sent kept beside the normalised one | **shipped** - `src/http.rs` `as_sent`, `SentTarget`, `sent_target`; `[axum]` unit test in `auth.rs` |
| The page cuts the query; the server compares path and query; routed pages send no query with a proof; two query routes exist, unused by pages | **derived** - `dpop.ts` (`url.split('?')[0]`), `htu_target`; `web/src/api.ts` paths; `auth.rs` `update_user` (`?login=`), `node_setup_api.rs` `create_extension_route` (`?schema=`) |
| Key map per login in memory; a new login's key replaces; logout removes; restart forgets; no key -> cookie only; Register's session has none | **shipped** - `mod.rs` `DPOP_KEYS`; `auth.rs` `login`, `logout`, `authenticate` (`if let Some(jwk)`); `register_new` (no key) |
| A second sign-in of one login breaks the first session | **shipped** as an open finding - `tests/SUITES.md` Open ("one DPoP key per login") |
| A reload loses the key; the page asks for the password | **shipped** - `dpop.ts` header comment |
| Per-session binding and restart survival are open | **design** - recorded as open in `vue-plan.md` (described, not quoted) |
| The threat table | **derived** - from the rows above |
| `crypto.subtle` needs HTTPS or localhost; the login fails with that message | **shipped** - `dpop.ts` `generateKeypair` |
| With `--sso`: no proof; `SameSite=Lax` cookie and origin guard | **shipped** - `auth.rs` `authenticate`; `sso.rs` `origin_guard`; ch09 rows |
| The console needs cookie and proof | **derived** - the book's verdict |
| Not RFC 9449: no `cnf.jkt`, `ath`, nonce, `DPoP` scheme | **derived** - `DPoPClaims` (`htm`, `htu`, `iat`, `jti` only), `Claims` (no `cnf`), `authenticate` (cookie, no scheme) |
| No measurement of signing or verifying cost | **open** - absence |

## Notes for the editor

- Scope: dropped as `signon`/`ytproxy` internals: outline section 3 (the
  labac token through the proxy) and the `signon` half of section 11 (ES256
  service tokens). The `ytctl` and `psql` columns of section 12's verdict
  dropped with them; the verdict is about `yui`'s two sign-in modes.
- Outline corrections: section 7's replay defect is told as history in the
  outline; the chapter states the current check only. The outline's "no claim
  in this chapter carries a tested tag" is no longer right: the suites now
  exercise valid proofs in a browser (S9, S13); refusals remain unit-tested
  only.
- New from the code: the page's `htu` drops the query while the server binds
  it; the login body also carries the token; Register's session has no key.
- R4 judgement: the chapter states the binding's mechanism (per login, in
  memory, optional when no key is registered) and does not draw out the
  consequence as an attack path; the author may want to decide whether the
  restart-forgets-keys property is a design choice or a defect, and the prose
  then follows.
- Open items: the query mismatch; per-session binding; restart behaviour;
  refusal paths not suite-tested; no cost measurement.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/10-the-session-cookie/` - the cookie, refresh, logout, the wait | **Verified** example; **tested** - lab run, `target/suites/s2.log` (15 passed) |
| `ex/p5/10-a-proof-and-its-check/` - the proof and the five checks | **Illustrative** example; **shipped** - `web/src/dpop.ts`, `src/ytc/auth.rs` `verify_dpop_key` at `f1f521f`; refusals unit-tested only, no run read |
| Figure 5.10.1 `img/p5-10-session-and-proof.svg` | **shipped**; cookie flags **tested** (S2 `a1`); valid proofs accepted **tested** in effect (S9, S13); the query note **derived** |
| Figure 5.10.2 `img/p5-10-rfc-vs-yui.svg` | yui's column **shipped** (`dpop.ts`, `auth.rs`); the RFC column as the chapter states it, the RFC named and not re-read for the figure |

Open (steps 3 and 4):

- The suites' API client (`tests/common`) registers no DPoP key, so S2 to
  S8's requests are checked by cookie alone; only the browser suites carry
  proofs. The chapter's "tested in effect by S9 and S13" stands; no suite
  sends a proof that should fail.
