# 10-the-proxys-levels - a session's levels, its statements and a token as a password

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `ytproxy`, trimmed where marked. The suite runs the
proxy's library and binary tests with its default features
(`cargo test --workspace --lib --bins`); the proxy's `labac` feature, which
reads `signon`'s tables, is not among them, and the tests quoted here are
the ones compiled without it. Three are pure logic. The fourth runs inside
the test process: the proxy, stand-in nodes and a stand-in source of persons
that takes one test token, talking over loopback with a certificate authority
the test makes; it needs no database and no `signon`. Nothing was run on the
authoring machine.
**Requires:** to read: nothing. To run: a checkout of `ytproxy` and `cargo`.

**Chapter:** 3.10, *Mapping roles to attributes*
**Supports:** the section *A level asked lives in the session, never in the
shared ids* - that a session's level is the lowest of the person's own, the
token's top and what the session asked; that the subject's ids are shared and
a session that lowers something gets a copy of its own; that the level
statements are the proxy's own; and that a token is a person's password only
over TLS.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `security::tests::the_levels_a_session_works_at` | with a subject's own ids at the security access level 4 and a review level of 2: nothing asked and no top give back the subject's own ids, not a copy; a top above the person's own raises nothing and is still the shared ids; a top of 3 with a session asking 2 gives 2, and asking a review level of 0 gives 0 - the lowest of the three; asking above the token's top does not pass it; the ids themselves are unchanged in the copy, and the subject's own ids keep 4 | **tested** |
| `security::tests::the_level_statements` | the statements that set and reset a session's level - with a name or without, to a number, to the default, or reset - are read as the proxy's own; anything else that sets the level is told apart as a level statement [cases cut] | **tested** |
| `security::tests::a_persons_own_statements` | the SET statement that enters a token, and its reset, are read as the proxy's own, one statement alone [further cases cut] | **tested** |
| `server::tests::a_token_is_a_persons_password_over_tls` | a login under the name the proxy keeps for tokens, with a token as its password: refused over a plain connection; refused over TLS for a token the source does not take; refused under another user name; accepted over TLS for a good token, and the statement after it runs as the person's first PostgreSQL role | **tested** |

## The run

```
== ytproxy: cargo test --workspace --lib --bins
[... a compiler warning and the build lines cut ...]
     Running unittests src/lib.rs [path cut]

running 483 tests
[...]
test security::tests::a_persons_own_statements ... ok
[...]
test security::tests::the_levels_a_session_works_at ... ok
test security::tests::the_level_statements ... ok
[...]
test server::tests::a_token_is_a_persons_password_over_tls ... ok
[...]
test result: ok. 483 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 63.01s
```

The lines are in the order the log has them; the test harness prints a test
when it finishes.

## What to look for

- **Shared until something lowers.** The first two checks of the first test
  are that the session gets the very same ids as its subject. The person's
  sessions share one set; a copy is made only for a session whose top or ask
  is lower, which is why a session at level 2 and another at full level do
  not leak into each other.
- **Three bounds, one minimum.** The person's own, the token's top and the
  session's ask: the lowest wins, and nothing raises.
- **TLS or nothing.** A good token over a plain connection is refused before
  anything else is looked at.

## What it cannot show

- **`signon`'s side.** These tests take the subject's levels and the token
  as given; the crate's tests of minting a token at a level, and of refusing
  one above the person's own, are `ex/p3/10-the-crates-mapping-tests/`, not
  in any run read.
- **A level statement answered end to end.** The proxy's test that sends
  these statements through a session and reads what reaches a node sits
  behind its `labac` feature and was not in this run, so that the proxy
  answers them itself without a node stays **shipped**.
- **A real token.** The stand-in source takes a test token of its own; no
  token minted by `signon` is checked here.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from `ytproxy`'s
`src/security_test.rs` and `src/server/tests.rs` (MIT), and its default
features from its manifest.
