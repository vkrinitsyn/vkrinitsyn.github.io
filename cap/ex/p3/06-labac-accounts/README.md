# 06-labac-accounts - the public suite makes accounts and never signs in to one

**Class: Illustrative** - described from the text of the public leveled
access suite in `yt-cluster-lite/tests/labac/` (PolyForm Noncommercial): its
`README.md`, `40_login.sh` and the host program `host/src/main.rs`. The suite
is run by hand; it is not in the nightly, no result of it is committed, and
no run of it was read for this book. So no output is shown.
**Requires:** what the suite's `README.md` lists - `cargo`, `curl`,
`python3`, a Docker host reached over `ssh`, and a `ytproxy` checkout beside
the repository. It brings up PostgreSQL, etcd and the FerrisKey identity
provider itself.

**Chapter:** 3.06, *Identity: `signon`*
**Supports:** the section *What is tested, and from where* - that the public
suite builds on `signon` 1.1 from the public registry, applies its schema and
makes its accounts through the call that makes one from a tool, so that it
exercises the mapping of chapters 09 and 10 and not sign-in, sessions or the
single answer.

## What it shows

The suite's host program is, in its own words, the smallest site `signon`
can be mounted in. It builds on `signon` 1.1 from crates.io and applies the
crate's schema at start. A person signs in at the identity provider, not at
`signon`: the script asks the provider for an ID token with the password
grant, with no browser, and hands it to the host program. The host then

1. checks the token against the provider's keys, its issuer and its
   audience;
2. finds the `signon` account of the token's address, or makes one through
   the crate's call for adding an account from a tool;
3. runs `signon`'s mapping rules over the token's groups;
4. answers `signon`'s token for the subject that gives.

`40_login.sh` checks the answers person by person: five people get a token
whose groups, role and levels the rules made; a sixth, in no group, signs in
at the provider and gets no token here; a text that is no token, a token of
another realm and a token with one character of its signature changed are
refused.

## How to run it

From the root of `yt-cluster-lite/tests`, on a machine with what **Requires**
lists:

```sh
labac/run_all.sh
```

## What to look for

- **Where the password goes.** To the provider. The account the host makes
  in `signon` is never signed in to with a password, so the crate's password
  sign-in, its sessions and its single answer for a rejection are not on
  this path.
- **What `signon` does here.** It keeps the account and runs the mapping
  rules: the half of the part chapters 09 to 11 take.

## What it cannot show

- **A result.** The suite is run by hand and nothing of a run is committed;
  chapter 19 reads its scripts, not a run.
- **An account route.** Registration, verification, password sign-in,
  password reset and sessions are not exercised by any script of the suite.
- **Version 1.2.0.** The host builds on 1.1; nothing of 1.2.0 is
  on this path.

## Source

`yt-cluster-lite/tests/labac/README.md`, `labac/40_login.sh` and
`labac/host/src/main.rs`, public under PolyForm Noncommercial.
