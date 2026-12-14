# 06-password-policy - the length policy, the salt and the address's form

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `signon`, trimmed where marked. The suite runs the
crate's library and binary tests with its default features
(`cargo test --workspace --lib --bins`, from
`yt-cluster-lite/tests/nightly/nightly.sh`).
The tests are the crate's own unit tests, in its internal repository; the
crate's tree the run compiled is at 1.2.0, the version published on crates.io
on 2026-11-29. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of the crate and `cargo`;
these tests need no database.

**Chapter:** 3.06, *Identity: `signon`*
**Supports:** the section *argon2id at the crate's defaults, and a policy
that is only length* - that a password is hashed with a fresh salt each time
and verified against its PHC string, and that the policy is a length between
8 and 256 characters and not the account's address. And, in the section *An
account is one row, and both of its halves are optional*, that an address is
kept lowercased and trimmed.

## What it shows

Five tests, each of pure logic, with no database and no network:

| test | what it checks | the chapter's status |
|---|---|---|
| `password::tests::round_trip` | a password hashed and then verified is accepted; the same words with one letter's case changed are refused | **tested** |
| `password::tests::hash_is_salted` | the same password hashed twice gives two different strings: a new salt each time | **tested** |
| `password::tests::garbage_hash_never_verifies` | a stored value that is no PHC string, or is empty, verifies nothing | **tested** |
| `password::tests::policy` | a password under 8 characters is too short, one of 257 too long, the address itself (in another case) refused, a long enough one accepted | **tested** |
| `routes::tests::email_normalisation` | an address with spaces around it and capitals is kept lowercased and trimmed; one with no `@`, nothing before or after it, a space inside, or over the length bound is not an address | **tested** |

The third row is why an account with no password - one made through single
sign-on - has nothing to guess: an empty stored hash matches no password.

## The run

```
== signon: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
   Compiling argon2 v0.5.3
[...]
     Running unittests src/lib.rs [path cut]

running 87 tests
[...]
test password::tests::garbage_hash_never_verifies ... ok
[...]
test password::tests::policy ... ok
[...]
test routes::tests::email_normalisation ... ok
[...]
test password::tests::hash_is_salted ... ok
test password::tests::round_trip ... ok
[...]

test result: ok. 87 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 11.79s
```

The lines are in the order the log has them; the test harness prints a test
when it finishes, not in source order.

## What to look for

- **The bounds are the policy.** The test checks both ends and the address,
  and nothing about digits or symbols, because there is no such rule.
- **The address case.** The password equal to the address in another case is
  refused: the comparison is made on the address's normalised form.
- **The argon2 version.** The log builds the `argon2` crate 0.5.3, and the
  crate's defaults are what hashes; the tests check the salt and the round
  trip, not the cost parameters, which the chapter does not print.

## What it cannot show

- **The released crate.** The tree under test is at 1.2.0; the run is of
  that tree, not of the 1.2.0 package on the registry.
- **The answer a person gets.** That a rejected new password is told why,
  in the request's language, is an answer of the API; no test here sends a
  request.
- **The account routes.** The crate's tests that need a scratch PostgreSQL
  return early where there is none and are counted as passed, so the run is
  no evidence about registration, sign-in or sessions.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from the crate's source,
which is internal and is not reproduced. The run is the one chapter 19
reads for the crate tests.
