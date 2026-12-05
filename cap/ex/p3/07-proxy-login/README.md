# 07-proxy-login - the proxy proves a program's login with its own verifiers

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `ytproxy`, trimmed where marked. The suite runs the
proxy's library and binary tests with its default features
(`cargo test --workspace --lib --bins`). The tests are the proxy's own unit
tests, in its internal repository, built from its tree as it stood for that
run; the log prints no version for it. Nothing was run on the authoring
machine.
**Requires:** to read: nothing. To run: a checkout of `ytproxy` and `cargo`.
These tests need no database and no network: each login is a handshake
between the proxy's server side and a client over an in-memory pipe.

**Chapter:** 3.07, *Authentication for machines*
**Supports:** the section *In the proxy, a machine is its database user
name* - that the proxy does not ask `signon` whether a login is good, and
proves a client's password against its own per-user verifiers: SCRAM-SHA-256
verifiers it makes, or a SCRAM verifier or md5 hash read from a PgBouncer
user list.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `auth::scram::tests::rfc7677_test_vector_matches_on_both_sides` | the SCRAM-SHA-256 example exchange of RFC 7677 section 3: the client's proof and the server's signature come out as the RFC prints them, a verifier made from the password accepts the proof, and one made from another password does not | **tested** |
| `auth::scram::tests::verifier_text_round_trips` | a verifier made from a password is written in PostgreSQL's `SCRAM-SHA-256$<iterations>:...` form and read back to the same verifier | **tested** |
| `auth::tests::scram_login_succeeds_and_reports_the_backend` | a user configured with a SCRAM verifier logs in with the right password | **tested** |
| `auth::tests::scram_wrong_password_is_refused_on_both_sides` | the same user with another password is refused: `28P01`, "password authentication failed" | **tested** |
| `auth::tests::a_startup_user_other_than_the_configured_one_is_refused` | the right password under another user name is refused, with the same text as a wrong password | **tested** |
| `auth::tests::md5_login_succeeds_both_ways` | a user configured with an md5 hash logs in with the right password; the hash is the one `md5sum` gives | **tested** |
| `auth::tests::md5_wrong_password_is_refused_on_both_sides` | the same user with another password is refused with `28P01` | **tested** |
| `auth::tests::a_malformed_stored_verifier_is_an_error_not_a_wrong_password` | a configured secret that is no verifier is an error of the configuration, not a login | **tested** |
| `pgbouncer::userlist::tests::the_three_kinds_of_secret_are_told_apart` | a PgBouncer user list's secret is read as a SCRAM verifier, an md5 hash, or a plaintext password | **tested** |
| `pgbouncer::tests::a_plaintext_userlist_password_becomes_a_verifier_that_logs_in` | a plaintext password in a user list becomes a verifier the proxy logs that user in with, and another password is refused | **tested** |

None of these names `signon`. That is the chapter's point: on YT's path the
proxy's own configuration proves who a program is, and the service account's
row, read on a timer, says only what it may reach.

## The run

```
== ytproxy: cargo test --workspace --lib --bins
[... a build warning and its lines cut ...]
     Running unittests src/lib.rs [path cut]

running 483 tests
[...]
test auth::scram::tests::rfc7677_test_vector_matches_on_both_sides ... ok
[...]
test auth::tests::a_malformed_stored_verifier_is_an_error_not_a_wrong_password ... ok
[...]
test auth::scram::tests::verifier_text_round_trips ... ok
[...]
test auth::tests::md5_login_succeeds_both_ways ... ok
[...]
test auth::tests::md5_wrong_password_is_refused_on_both_sides ... ok
[...]
test auth::tests::a_startup_user_other_than_the_configured_one_is_refused ... ok
[...]
test auth::tests::scram_login_succeeds_and_reports_the_backend ... ok
[...]
test auth::tests::scram_wrong_password_is_refused_on_both_sides ... ok
[...]
test pgbouncer::userlist::tests::the_three_kinds_of_secret_are_told_apart ... ok
[...]
test pgbouncer::tests::a_plaintext_userlist_password_becomes_a_verifier_that_logs_in ... ok
[...]

test result: ok. 483 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 63.01s
```

The lines are in the order the log has them; the test harness prints a test
when it finishes, not in source order.

## What to look for

- **An independent check.** The RFC 7677 vector ties the proxy's SCRAM to a
  value it did not compute itself, so the round trips of the other tests are
  not the proxy agreeing with itself only.
- **The name is part of the login.** A right password under another user name
  is refused, and refused with the wrong password's text. A program is the
  user it signs in as, which is what lets the proxy look up the service
  account of that name afterwards.
- **What the proxy stores.** A verifier or an md5 hash, or a plaintext from a
  user list that it turns into a verifier on load. The proxy's check is
  PostgreSQL's own, not `signon`'s argon2.

## What it cannot show

- **The service account.** These tests configure users directly. The read of
  `signon`'s enabled accounts, and the ids the proxy works out from them, are
  not in this log; the proxy's build without its LABAC feature has no `signon`
  in it.
- **A cluster.** The handshakes run over an in-memory pipe, not against a
  PostgreSQL node or a running proxy.
- **`signon`'s password check.** The argon2 column of a service account is
  checked by a test of `signon`'s own that needs a scratch PostgreSQL and a
  feature the nightly does not build; see `ex/p3/07-the-crates-own-tests/`.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from the proxy's source,
which is internal and is not reproduced. The SCRAM vector: RFC 7677
section 3. The verifier and user-list forms the proxy reads are described in
`ytproxy/README.md` (MIT), sections Usage and PgBouncer configuration.
