# 08-id-token-verifier - from this IdP, for us, for this attempt

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `signon`, trimmed where marked. The suite runs the
crate's library and binary tests with its default features, on the crate's
tree at 1.2.0 (published on crates.io on
2026-11-29). The `id_token` verifier is part of the default build, so its tests
are compiled and run there. They need no database: each serves a key set on a
loopback port of its own and checks tokens signed by test keys that are made
on the machine running the tests, never kept in the repository. Nothing was
run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of the crate, `cargo` and
`openssl` for the test keys; no database.

**Chapter:** 3.08, *SSO: OAuth2, SAML and the broker*
**Supports:** the section *`id_token` verification is where "from this IdP,
for us, for this attempt" is decided* - the key fetched and picked by `kid`,
an unknown `kid` refused, HMAC and `none` refused whatever the key, the
required claims, `azp` and the nonce; and, in *One authorization-code flow,
and a table instead of a module per provider*, Apple's client secret as an
ES256 JWT the crate mints.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `jwt::tests::a_good_token_verifies` | a token signed by the key the served set holds, with the right issuer, audience, expiry and nonce, verifies, and its subject and address come back | **tested** |
| `jwt::tests::[prefix cut]every_bad_claim_is_refused` | a token is refused for each of: another issuer, another audience, expired, not yet valid, another nonce, no nonce when one was sent, no expiry, an `azp` naming another party | **tested** |
| `jwt::tests::[prefix cut]a_tampered_signature_is_refused` | a token whose payload is swapped for one naming another subject, under the old signature, is refused | **tested** |
| `jwt::tests::[prefix cut]hmac_and_none_are_refused_whatever_the_key` | a token in HS256 "signed" with a value from the public key, and a token with algorithm `none` and no signature, are both refused | **tested** |
| `jwt::tests::an_unknown_kid_is_refused` | a token signed by a key the served set does not hold is refused | **tested** |
| `jwt::tests::apple_client_secret_is_an_es256_jwt_for_apple` | the client secret minted for Apple is an ES256 JWT with the developer key's id in its header, Apple as its audience, the team as its issuer and the site's client id as its subject, and it verifies under the matching public key | **tested** |

`[prefix cut]` marks a prefix of three test names that numbers an internal
document and says nothing about the test; it is cut here and nowhere else.

## The run

```
== signon: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
   Compiling signon v1.2.0 [path cut]
[...]
running 87 tests
[...]
test jwt::tests::a_good_token_verifies ... ok
test jwt::tests::an_unknown_kid_is_refused ... ok
test jwt::tests::apple_client_secret_is_an_es256_jwt_for_apple ... ok
test jwt::tests::[prefix cut]a_tampered_signature_is_refused ... ok
test jwt::tests::[prefix cut]every_bad_claim_is_refused ... ok
test jwt::tests::[prefix cut]hmac_and_none_are_refused_whatever_the_key ... ok
[...]

test result: ok. 87 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 11.79s
```

## What to look for

- **The key is the set's, not the token's.** Every test serves the key set
  from a URL the verifier is given; the token names a `kid` and nothing
  more. A `kid` the set does not hold gets no key.
- **The confusion case.** The HMAC test signs with a value anyone can read
  from the public key - the classic way to make a verifier that trusts the
  header check a public key as a shared secret. The verifier never gets that
  far: HMAC is not on its list.
- **The nonce both ways.** A token with another nonce and a token with none
  are both refused when the attempt sent one.

## What it cannot show

- **A real provider.** The key set is served by the test on a loopback port;
  no test fetches Apple's or a customer's keys. The key cache and its refetch
  limit are not exercised here.
- **The customer connection's use of the verifier.** The OIDC relying party
  that calls it for a customer is behind a feature this run does not build;
  see `ex/p3/08-saml-and-oidc-tests/`.
- **The public suite's host.** The chapter's last section describes a host
  that uses this verifier against a real provider; no run of that suite is
  recorded, and it is not this example.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from the crate's source,
which is internal and is not reproduced. The test keys were not opened.
