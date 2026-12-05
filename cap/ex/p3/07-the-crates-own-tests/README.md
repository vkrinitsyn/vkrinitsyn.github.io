# 07-the-crates-own-tests - the feature's four tests, and no run of them

**Class: Illustrative** - described from the text of `signon`'s own tests of
its service accounts, in the crate's internal repository. No run of them was
read for this book, so no output is shown. The nightly's `deps` suite runs
the crate's tests with its default features, and the service accounts are a
feature that is off by default: in the run `20261204-050027`, whose 87
`signon` tests chapter 06 cites, none of these four is compiled. Two of them
also need a scratch PostgreSQL and return early without one.
**Requires:** a checkout of the crate, `cargo`, and a build with the
crate's service-account feature switched on (and its LABAC feature, for the
second test). For the third and fourth, a scratch PostgreSQL the crate's test
harness can reach.

**Chapter:** 3.07, *Authentication for machines*
**Supports:** the section *Status: shipped in signon, unused in the test
estate* - that four tests cover the feature, two of them pure and two against
a database, and that none of them is in a run this book read; and, for what
they would show, the sections *The token is a claim; the row is the
authority*, *The PostgreSQL password: argon2, and a wrong name costs the same*
and *Rotation and the switch are the whole of revocation*.

## What it shows

| test | what it checks | needs |
|---|---|---|
| `a_token_carries_the_account_and_its_role` | a token issued for an account verifies to that account, with its role and groups, under the key that signed it and not under another; HTTP Basic splits at the first colon, so a secret may contain one | nothing |
| `labac_sees_a_service_account_by_its_groups` | an account's LABAC subject has its groups and version 1 | nothing; the LABAC feature too |
| `three_ways_in_each_rotated` | a name with a colon is refused; a client secret lets the account in and, once rotated, the old one no longer does; an API key lets it in and a string without the prefix does not; a short PostgreSQL password is refused, a long enough one lets it in, a wrong password and an unknown name do not; switched off, the account leaves the enabled list and no way lets it in | a scratch PostgreSQL |
| `a_token_stops_with_its_account` | the current check takes a token under its key and not another; a role changed in the row is the role it answers; switched off, the token stops; switched on again, the token issued before stays stopped, and a new one works | a scratch PostgreSQL |

## How to run it

In a checkout of the crate, with a scratch PostgreSQL for the last two:

```sh
cargo test --features <the service-account and LABAC features> service
```

Without a database the last two return early and are counted as passed,
which is why a passing line for either proves nothing unless the run had
one.

## What to look for

- **The checks the chapter leans on are the database ones.** Rotation, the
  switch, the argon2 check and the current check all need the row, so they
  are the two tests that need PostgreSQL.
- **The one-second wait.** The fourth test waits a little over a second
  before the switch, because the current check compares whole seconds: a
  token of the switch's own second would stand.

## What it cannot show

- **A result.** No run of these tests was read. The 1.1.0 release notes
  record the crate's whole suite passing with every feature; that is the
  release's statement, **asserted** here, not a run this book read. The
  chapter's tag for the mechanism is therefore **shipped**, not **tested**.
- **The proxy.** These tests call the crate; `ytproxy` reads only the enabled
  list. The proxy's own login check is `ex/p3/07-proxy-login/`.
- **A running service.** No test here drives the token endpoint over HTTP.

## Source

The test names and what each checks are read from the crate's test source,
which is internal and is not reproduced. The nightly's `deps` log of the run
`20261204-050027` for their absence; `signon/release-notes/1.1.0.md` for the
suite's recorded pass.
