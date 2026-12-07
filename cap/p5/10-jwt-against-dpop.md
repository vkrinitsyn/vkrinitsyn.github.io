---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "10"
order: 510
title: "JWT against DPoP"
permalink: /cap/5/10-jwt-against-dpop/
---

# 10. JWT against DPoP

> A JSON Web Token is a bearer credential: whoever holds a copy is the user.
> Proof of possession adds a second thing the holder must show - a signature
> made with a key that never leaves the client - so a copy of the token alone
> is not enough. `yui`'s own sessions use both: a signed token inside an
> encrypted cookie, and, per request, a proof signed by a key the page made at
> login. This chapter reads that design against the two standards, field by
> field, says which threat each piece answers, and says where `yui`'s proof is
> shaped like DPoP without being RFC 9449. The reader should finish able to
> say what a stolen cookie, a stolen proof and a replayed request each get an
> attacker, and why the answer changes with `--sso`.

## A bearer token, and its one assumption

RFC 7519 fixes a JWT's shape - a header, a set of claims, a signature over
both - and RFC 6750 fixes how a bearer token is used: possession is the whole
proof. A copy is as good as the original, so every defence after that is
about shortening how long a copy works or narrowing where one can be read.
RFC 8725's best practices add the rules for verifying: the algorithm is the
verifier's choice, never the token's, and the audience and expiry are
checked.

## `yui`'s session: a token inside an encrypted cookie

When a user signs in with `yui`'s own login, `yui` issues a JWT with four
claims:

| claim | value |
|---|---|
| `u` | the login |
| `aud` | `ytui` |
| `sub` | the group, which no check trusts: the guard reads the group from the configuration row on every request |
| `exp` | one hour from issue |

It is signed HS256 with a key derived from `yui`'s key file for this purpose
alone. **Shipped**; `src/ytc/auth.rs`, `src/ytc/config.rs`.

The token is not sent in a header. It is the value of a private cookie named
`Authentication` - encrypted and signed with a second purpose key, so the
browser holds ciphertext - set for the whole site, `HttpOnly`, `Secure`,
`SameSite=Strict`, kept by the browser for a week. The server reads a session
from that cookie and from nowhere else: no route takes an `Authorization`
header. `PATCH /auth` re-issues the token with the group read now.
**Tested**: S2 `a1_the_session_cookie_is_secure_httponly_strict`,
`c1_refresh_needs_the_json_type_and_gives_a_new_cookie`, and
`g2_a_changed_cookie_is_401`.

*Example: `ex/p5/10-the-session-cookie/`.*

The login answer's body carries the token as text too. Since the server
accepts a token only inside the encrypted cookie, that copy opens nothing by
itself. **Derived** from `new_token` and `authenticate`.

Because the issuer and the verifier are the same process, HS256 - where
whoever can verify can also mint - is not a gap here: the key never leaves
`yui`.

## Proof of possession, as RFC 9449 defines it

RFC 9449 binds a token to a key the client holds. Each request carries a
proof: a small JWT with `typ: dpop+jwt` and the client's public key in its
header, and the claims

| claim | answers |
|---|---|
| `htm`, `htu` | the proof is for this method and this URL only |
| `iat` | the proof is fresh |
| `jti` | the proof is used once |
| `ath` | the proof goes with this access token (its hash) |

The access token itself names the key by its thumbprint in `cnf.jkt`, and is
sent with the `DPoP` authorization scheme instead of `Bearer`. A server may
also issue a nonce the next proof must carry, to bound pre-made proofs. RFC
8705's mutual-TLS binding is the other standard way to tie a token to a key.

## What `yui` signs, field by field

At login the page makes a key pair with the browser's Web Crypto: RSA-2048,
RSASSA-PKCS1-v1_5 with SHA-256, the private key not extractable, held only in
the page's memory. The public key goes, as a JWK, once, in the login request's
body; the login and register requests carry no proof. `yui` stores the JWK
against the login. **Shipped**; `web/src/dpop.ts`, `web/src/api.ts`.

Every later request from the page carries a header `DPoP: <proof>`, a JWT
with header `{alg: RS256, typ: dpop+jwt, jwk: <public key>}` and claims
`htm` (the method), `htu` (the page's origin and the path), `iat` and `jti`
(a random UUID). The server checks it:

1. the signature, with the JWK **stored at login** - the key in the proof's
   own header is not used, which is what makes the check mean anything: a
   proof signed by any other key fails;
2. `htm` equals the method;
3. `htu`, with its scheme, host and fragment taken off, equals the request's
   path and query **as the client sent them**;
4. `iat` within 30 seconds of the server's clock, either way;
5. `jti` not empty and not seen before: each is kept with its `iat`, and
   entries older than 60 seconds are dropped.

Any failure is 401, which ends the page's session. **Shipped**; the replay,
another query and an old `iat` are refused in `yui`'s unit test of the check.
**Tested** in effect by S9 and S13: their browser signs in with a key and
every page request after it carries a proof the server accepts.

"As the client sent them" matters because the router reads `/auth/` as
`/auth` and a nested router sees only its own part of the path; `yui` keeps
the target as sent beside the normalised one, and binds the proof to the
former.

*Example: `ex/p5/10-a-proof-and-its-check/`.*

<figure>
<img src="/cap/img/p5-10-session-and-proof.svg" alt="the page and yui as two lifelines: a key pair made at login and its public half sent once, the token returned inside an encrypted cookie, and on every later request a signed proof checked five ways against the stored key">
<figcaption><b>Figure 5.10.1.</b>
`yui`'s own session as a sequence: the key made and registered at login,
the token and the cookie that carries it, the proof each later request
signs and the five checks it meets; a warn note on the query, and where a
key ends.
</figcaption>
</figure>

## Where the two halves disagree

The page signs `htu` with the query string cut off. The server compares it
with the path **and** the query. A request from the page that has a query and
a proof therefore fails. None of the routed pages makes one today - their
requests with proofs have no query - and two routes that take a query exist,
`PUT /auth?login=` and `POST /c/setup/ext?schema=`, with no page calling
them. **Derived** from `dpop.ts` (`url.split('?')[0]`) and `htu_target`; the
first page that adds a query to a guarded request will meet it.

*Example: `ex/p5/10-a-proof-and-its-check/`.*

## The key is per login, in memory

The JWK is kept in a map from login to key, in `yui`'s memory:

- a login that sends a key replaces the one before, so a second browser
  signed in as the same login breaks the first one's session - recorded as
  open in `yui`'s suite notes, with "one login per session" as the
  workaround;
- logout removes the key;
- a restart of `yui` forgets every key;
- a login with no registered key is checked by its cookie alone. Register's
  session, which sends no key, is one of those until the next login.

**Shipped**; `DPOP_KEYS` in `src/ytc/mod.rs`, `login` and `logout` in
`auth.rs`. On the page's side, the private key lives in the page: a reload
loses it, and the page asks for the password again.

Whether the binding should be per session rather than per login, and whether
it should survive a restart, is a design question the repository records as
open.

## Which threat each piece answers

| threat | refused by | not refused by |
|---|---|---|
| token read by a script on the page | `HttpOnly`; the token is ciphertext in the cookie | - |
| token in a log, a URL, a browser history | it is never in a URL or a header | - |
| request forged from another site | `SameSite=Strict`; the proof (another site cannot sign) | - |
| cookie copied off the machine | the proof, for a login with a registered key | - |
| a captured request replayed | `jti` seen within its window; `iat` within 30 s | a second `yui` instance or a restart, which keep their own `jti` sets |
| a proof replayed against another route | `htm`, `htu` with its query | - |
| a long-lived copy | the token's one-hour expiry | the cookie's week, which only keeps a token the server then refuses |

**Derived** from the mechanisms above, read against RFC 9449's and RFC
6750's security considerations.

## A secure context, or no proof

The key pair comes from `crypto.subtle`, which a browser exposes only to a
page served over HTTPS or from `localhost`. Without it, the page's login
fails with a message saying so. `yui` serves HTTPS itself (chapter 03), so
the condition holds unless something in front of it serves the page over
plain HTTP. **Shipped**; `dpop.ts` `generateKeypair`.

## With `--sso`, none of this

Started with `--sso`, `yui` takes the caller from `signon`'s session cookie and
does not reach the proof check at all, and `signon`'s own routes take no proof
(chapter 09). The browser's session is then a `SameSite=Lax` cookie, and the
origin guard refuses a changing request from another origin. That is cookie
plus origin check - the defence against forgery - without the defence
against a copied cookie. **Shipped**.

## What an operator console needs

Read from the table: a browser console needs the cookie, because a token a
script can read is a token an injected script can send; and it needs the
proof, because a cookie alone is a bearer credential with a different
envelope. `yui`'s own login has both. Its `--sso` path has the first and an
origin check, and depends on the provider and `signon`'s session lifetime for
the rest. That verdict is the book's, derived from the code; no project
document states it.

## Where the argument fails

**DPoP-shaped, not RFC 9449.** There is no `cnf.jkt` in the token, no `ath`
in the proof, no server nonce and no `DPoP` authorization scheme. The binding
is "this login registered this key", kept on the server, rather than "this
token names this key", carried in the token.

<figure>
<img src="/cap/img/p5-10-rfc-vs-yui.svg" alt="a table of nine elements of proof of possession, RFC 9449 beside yui's own session, each row marked same, different or absent">
<figcaption><b>Figure 5.10.2.</b>
RFC 9449 and `yui`'s own session element by element, each row marked same,
different or absent.
</figcaption>
</figure>

**RSA with PKCS#1 v1.5.** The proof key is RSA-2048; RFC 9449's examples and
most implementations use an EC key, which is smaller and faster to sign. No
source measures the cost of either.

**Per process, in memory.** The keys and the `jti` set are lost at a restart,
and a second instance would not share them.

**The query mismatch.** Latent, described above.

**Unit-tested, not suite-tested.** The refusals - replay, another query, an
old `iat`, another key - are `yui`'s unit tests, which no recorded run
includes; the suites show only that valid proofs are accepted.

**No proof under `--sso`.**

## What follows

Chapter 11 is approvals, where the plan specifies a queue entry signed like a
proof - signer, groups, step, times, a replay id, a payload hash - and
nothing of it is built. Chapter 12 is what a level would decide in a form.
Chapter 13 is the record of what these sessions did.

## Examples

One is **verified**: suite S2 as the lab run logged it. One is
**illustrative**: the proof as the page builds it and the check as the
server makes it, read from the source with no output, because the
refusals are unit-tested and no run of those tests was read.
`ex/README.md` defines the classes.

- `ex/p5/10-the-session-cookie/` - the login request, the attributes S2
  requires of the cookie it sets, and the refresh, logout, failed-login wait
  and changed-cookie answers the suite asserts. It marks that the suite's
  client registers no key, so no proof is in S2.
- `ex/p5/10-a-proof-and-its-check/` - the key the page makes, the proof's
  header and claims as `dpop.ts` builds them, the five checks of
  `verify_dpop_key`, and the unit test's refusals in its own words. It marks
  the query the page cuts and the server keeps, and that RFC 9449's other
  fields are not there to show.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `src/ytc/auth.rs` - `TOKEN_LIFE_SECS`, `HEADER_AUTHENTICATION`,
  `SESSION_COOKIE`, `SESSION_COOKIE_DAYS`, `cookie_key`, `session_cookie`,
  `new_token_value`, `new_token`, `Claims`, `authenticate`, `DPoPClaims`,
  `htu_target`, `DPOP_SEEN`, `verify_dpop_key`, `login`, `logout`,
  `refresh_token`, and the unit tests `[review L10]` and `[axum]`.
- `src/ytc/config.rs` - `ALGORITHM`, `purpose_key`, `SESSION_JWT`,
  `SESSION_COOKIE`, `new_jwt_key_header`; `src/ytc/mod.rs` - `DPOP_KEYS`.
- `src/http.rs` - `as_sent`, `SentTarget`, `sent_target`.
- `web/src/dpop.ts`, `web/src/api.ts` (`send`, `login`, `register`),
  `web/src/stores/session.ts`.
- `tests/SUITES.md` - S2, S9, S13 and the open finding "one DPoP key per
  login"; `tests/screens_test.rs`, `tests/monitor_test.rs` (the browser's
  key); the lab run.

External: RFC 7519 (JSON Web Token), RFC 6750 (bearer token usage), RFC 8725
(JWT best current practices), RFC 9449 (OAuth 2.0 Demonstrating Proof of
Possession), RFC 8705 (OAuth 2.0 mutual-TLS client authentication and
certificate-bound tokens).

<!-- nav -->
*[&larr; 5.09 Sign-in through `signon`](09-sign-in-through-signon.md) &middot; [up: Part 5](00-part.md) &middot; [5.11 BPMN for approvals and processes &rarr;](11-bpmn-for-approvals-and-processes.md)*
<!-- /nav -->
