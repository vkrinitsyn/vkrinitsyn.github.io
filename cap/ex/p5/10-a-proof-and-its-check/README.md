# 10-a-proof-and-its-check - what the page signs for each request, and the five things the server checks

**Class: Illustrative** - read from `web/src/dpop.ts` and `src/ytc/auth.rs`
at `f1f521f` (`yui` 0.4.1, MIT). The refusals are asserted by the unit test
`a_dpop_proof_is_bound_to_its_query_and_used_once`, of which no run was
read, so no output is shown. That valid proofs are accepted is shown by the
browser suites S9 and S13, which passed in the lab run; neither prints a
proof.
**Requires:** to see a proof: a browser signed in to a `yui` with its own
login, and the browser's developer tools on any request after the sign-in.

**Chapter:** 5.10, *JWT against DPoP*
**Supports:** the sections *What `yui` signs, field by field*, *Where the
two halves disagree* and *The key is per login, in memory*.

## What it shows

The key, made once per login by the page, in Web Crypto:

```ts
crypto.subtle.generateKey(
  { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048,
    publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
  false, ['sign'])
```

The public half goes once, as a JWK in the login's body
(`{"login": ..., "new_pwd": ..., "dpop_key": "<JWK>"}`); the server keeps
it against the login. Every later request carries `DPoP: <proof>`, which the
page builds as

```ts
header  = { alg: 'RS256', typ: 'dpop+jwt', jwk: publicJwk }
payload = { htm: method.toUpperCase(),
            htu: url.split('?')[0],
            iat: Math.floor(Date.now() / 1000),
            jti: crypto.randomUUID() }
proof   = b64url(header) + '.' + b64url(payload) + '.' + b64url(RS256 signature)
```

The server's check, `verify_dpop_key`, against the JWK stored at login and
not the one in the proof's header:

| # | check | refused when |
|---|---|---|
| 1 | the signature | made with any key but the stored one |
| 2 | `htm` | not the request's method |
| 3 | `htu`, scheme, host and fragment removed | not the request's path and query as the client sent them |
| 4 | `iat` | more than 30 s from the server's clock, either way |
| 5 | `jti` | empty, or seen within the last 60 s |

The unit test's assertions, in its words: a proof for `GET /c/cfg?x=1`
passes for its own target; the same proof again is "a replayed proof";
a proof for `?x=2` checked against another query is "another query is
another target"; and "an iat outside the window is refused".

## What to look for

- **The query.** The page signs `htu` with the query cut off
  (`url.split('?')[0]`); check 3 compares the path **and** the query. A
  page request with a query and a proof would fail. No routed page makes
  one today.
- **The key is the login's, not the token's.** Nothing in the session
  token names the key; the server's map from login to JWK is the binding.
  A second browser signing in as the same login replaces the key, and the
  first browser's next request fails check 1.
- **A reload is a sign-out.** The private key is not extractable and lives
  only in the page's memory.

## What it cannot show

- **A refusal in a run.** The refusals are unit-tested only.
- **RFC 9449's other fields.** There is no `ath`, no `cnf.jkt` in the token,
  no server nonce and no `DPoP` authorization scheme to show.

## Source

`web/src/dpop.ts` (`generateKeypair`, `createProof`), `web/src/api.ts`
(`login`); `src/ytc/auth.rs` (`htu_target`, `verify_dpop_key`, and the tests
`a_dpop_target_is_the_full_path_with_its_query`,
`a_dpop_proof_is_bound_to_its_query_and_used_once`,
`the_guard_checks_the_dpop_proof_against_the_target_as_sent`) - `yui`, MIT,
at `f1f521f`.
