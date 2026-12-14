---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "07"
order: 307
title: "Authentication for machines"
permalink: /cap/3/07-authentication-for-machines/
---

# 07. Authentication for machines

> A program does not sign in the way a person does. It has no inbox to verify,
> no browser to hold a cookie and nobody to type a code, and it runs for months
> on one credential. This chapter takes `signon`'s answer: a service account,
> one row that names the PostgreSQL role the program works as and the groups
> LABAC sees it in, with three ways in - OAuth2 client credentials, an API key
> and a PostgreSQL password - each kept hashed and each switched on separately.
> The accounts and the three checks are shipped in `signon` 1.1.0. The
> asymmetric token key and an account for the cluster's own jobs are in 1.2.0,
> published on crates.io on 2026-11-29. `ytproxy` reads the accounts and
> proves a program's login with verifiers of its own, not with `signon`'s
> password check. Nothing is measured, and no public check uses a service
> account. The reader should finish able to say what each credential is kept
> as, what a token is worth once its account changes, and how one call closes
> every way in.

## Three ways in, one row, and no way in until one is set

A service account is a row of its own table, apart from the accounts of
chapter 06. A person's row has an address and a password; a program's has
neither. The row carries:

- **A name**, unique, which is also the account's OAuth2 client id. A name
  with a colon in it is refused when the account is made, because HTTP Basic,
  one of the two ways a client id travels, splits the id from the secret at
  the first colon.
- **One PostgreSQL role**, the role the program works as. One, not a list.
- **Its groups**, the ABAC groups LABAC sees it in, kept as a JSON array.
- **Three secret columns**, one per way in and each empty until set: the
  client secret as SHA-256, the API key as SHA-256, the PostgreSQL password as
  argon2.
- **A switch**, on by default, the time the account was made, and the time of
  its last rotation or switch, which section 3 reads.

An account is made enabled and with no credential at all. It exists, the proxy
can see it, and nothing can sign in as it until a secret is set. The ways in
are off in the crate's configuration until the host turns them on, and each
is turned on by itself: a host that wants only API keys turns on only that
one.

Which way a program came in by changes nothing about what it may do. All three
lead to one row, so to one role and one set of groups. **Shipped** in 1.1.0,
behind a feature that is off by default.

<figure>
<img src="/cap/img/p3-07-row.svg" alt="one service account as one row, with three ways in - a client secret and an API key kept as SHA-256, a PostgreSQL password kept as argon2 - all leading to one role and one set of groups, and a switch that closes them together">
<figcaption><b>Figure 3.07.1.</b>
One row, three ways in: a client secret and an API key the crate makes and
keeps as SHA-256, a password an administrator chooses and the crate keeps as
argon2, each empty until set and each way switched on by itself; all three
lead to one role and one set of groups, and the switch closes them together.
</figcaption>
</figure>

## Client credentials: RFC 6749 section 4.4, and nothing above it

The first way is the OAuth2 client-credentials grant of RFC 6749 section 4.4,
the grant for a client acting on its own behalf rather than for a user. The
crate mounts one token endpoint for it.

- **In.** A form post naming the grant, with the client id and secret either
  as form fields or as HTTP Basic, the two ways the RFC lets a client
  authenticate.
- **Out.** The RFC's response: an access token of type `Bearer`, its lifetime
  in seconds, and `Cache-Control: no-store`. The token is a signed JWT, and
  its lifetime is a setting with a short default.
- **Refused.** Another grant type is `unsupported_grant_type`. A request with
  no credentials, an unknown client id, a wrong secret and an account that is
  switched off all get the same `invalid_client`, so the answer does not say
  which names exist. A client id that asks too often is turned away, as a
  person's sign-in is, by a limit kept per client id. With the way switched
  off, the endpoint answers not found.

The secret is made the way chapter 06's session token is, from 32 random
bytes, and shown once, when it is made. The table keeps its SHA-256, which
chapter 01's rule allows for 32 random bytes and for nothing weaker. The check
is a single query for the row with that name and that hash, among enabled
accounts only.

That is the whole of the OAuth2 surface. There is one grant. There is no
refresh token, no scope, no discovery document, and no endpoint to introspect
or revoke a token; section 12 names the parts of the standard family a
machine-to-machine deployment would reach for next, and section 7 says what
does the revoking instead. **Shipped**; the further parts are **not built**.

*Example: `ex/p3/07-client-credentials/`.*

## The token is a claim; the row is the authority

A signed token says what was true when it was issued: the account's id and
name, its role and its groups. The crate reads a token in two ways, and they
answer different questions.

- **The signature check** asks whether the crate's key signed the token and
  whether it has expired. It returns the account as the token states it.
- **The current check** asks what the token's account is now. It makes the
  signature check, then reads the row: the account must be switched on, and
  the token must have been issued at or after the account's last rotation or
  switch. It returns the role and the groups from the row, not from the token.

The crate's documentation names the second as the way a token is taken. Its
consequences are the ones chapter 06 drew for a person's session, carried
over to a token that has to stay stateless on the wire:

- A role changed in the row shows on the next check, even for a token that
  names the old one.
- Switching an account off ends every token issued before the switch, and
  switching it back on does not revive them.
- JWT times are whole seconds, so the comparison is to the whole second: a
  token issued in the same second as a rotation stands.

A token that carried the role and nothing else would hold that role until it
expired. Reading the row is what makes a bearer token revocable without a
list of tokens. **Shipped**, with a database test of its own in the crate
that no run read for this book has executed; section 13 says why.

*Example: `ex/p3/07-client-credentials/`.*

## The algorithm is the key's, never the token's

Which algorithm signs a token is decided by the key the host configures, not
by the token's header. The checker builds its validation from the key's
algorithm alone and requires an expiry and a subject, so a token that names
another algorithm in its header is refused: a token cannot choose how it is
checked. The checker allows a few seconds of clock skew between the side that
issued a token and the side that checks it.

There are two kinds of key.

- **A shared secret, HS256.** This is the case in 1.1.0, and in 1.2.0 it is
  what any key bytes that are not the next kind become. The side that checks a
  token holds the same bytes the crate signs with, so it could sign one too.
- **An EC P-256 private key, ES256.** In 1.2.0, a key given as a P-256 private
  key in PKCS#8 PEM signs ES256, and the side that checks holds only the
  public half: it can verify a token and cannot make one.

The same rule covers the crate's LABAC token, chapter 10's. 1.2.0 is published
on crates.io, so in this book's terms the ES256 case is **shipped**, and a
deployment still on 1.1.0 checks its service tokens with the signing secret.

## An API key is looked up by its hash, never compared

The second way is an API key: a string the crate makes, a fixed prefix in
front of 32 random bytes, shown once and kept as SHA-256. A presented string
without the prefix is turned away before any query runs. One with the prefix
is hashed, and the row is found by that hash among enabled accounts; the
database finds the row or it does not.

That is chapter 06's invariant - no secret is compared in application code -
applied to a program. There is no comparison in the application whose
duration could be measured. The client secret of section 2 is checked the
same way, by a query for the name and the hash together.

An API key is not a token. It carries no expiry and no signature, and every
use is a lookup in the row. It lasts until the account's key is rotated or the
account is switched off. **Shipped**.

## The PostgreSQL password: argon2, and a wrong name costs the same

The third way is a password a program gives when it signs in to PostgreSQL.
Unlike the other two secrets, the crate does not make it: an administrator
chooses it and sets it on the account. A chosen value is the case chapter 01's
rule puts under argon2 rather than a plain hash, and the crate keeps it so,
with a minimum length of its own for an account's password.

The check takes a name and a password. When the name is unknown, or the
account has no password set, argon2 still runs, against the same
never-matching hash chapter 06's sign-in uses, so a wrong name takes the time
of a wrong password. The mechanism is chapter 06's; here it covers a program's
name instead of a person's address.

The check is in the crate, with a test of its own. `ytproxy` does not call it:
section 9 says what proves a program's login there. So the argon2 column is a
facility the crate offers an embedder, **shipped**, and not the check in force
on YT's path.

## Rotation and the switch are the whole of revocation

Every write that sets a credential, and every switch, also stamps the row's
rotation time. Revocation is those writes and nothing else.

- **A rotation replaces.** Making a new client secret or API key, or setting a
  new password, overwrites the one before, which stops working at once
  because its hash is no longer in the row. An account holds one credential of
  each kind at a time.
- **A rotation ends tokens.** The stamp is one per row, so any of those writes,
  whichever way it rotated, makes every token issued before that second fail
  the current check.
- **The switch closes everything.** Switching an account off closes all three
  ways in one statement, because every lookup asks for an enabled row, and
  drops the account from the list the proxy reads.

There is no list of issued tokens, no token id and nothing to put on a deny
list. The price is the read the current check makes on every use, the same
trade chapter 06 made for sessions. **Shipped**. The crate's database tests
check that each way works with the new secret and not the old one, and that
none works after the switch; no run of them was read, section 13.

*Examples: `ex/p3/07-client-credentials/`, `ex/p3/07-the-crates-own-tests/`.*

## A machine's subject: its groups, one role, version 1 forever

LABAC, chapters 09 and 10, decides on a subject. A person's subject is made by
mapping rules at sign-in - groups, labels, roles in rule order - and carries a
version that every change moves; the embedder is told through a hook. A
service account's subject is built straight from the row: its groups, its one
role, no labels, and version 1, always.

So a program is evaluated by the same access lists as a person, through the
entries of its groups. What differs is how a change travels. A person's
version moves and the move is announced; a machine's never moves, so a holder
of a machine's subject sees a change only by reading the row again. That is
what the proxy does, section 9. The subject and its version are chapter 10's;
this chapter needs only that a machine's is the row. **Shipped**.

## In the proxy, a machine is its database user name

`ytproxy`'s own documentation states the binding: a service account is the
`signon` account named as the session's database user. A program that signs
in to the proxy as a given user is, for LABAC, the account of that name.

- **Read on a timer.** On its refresh interval the proxy reads every enabled
  account from `signon`'s database together with the access lists, works out
  each account's reachable ids for every kind and action, and keeps them by
  name, with the account's groups beside them. Column encryption reads the
  same groups, chapter 13's.
- **Changes arrive with the next read.** An account switched off, or a group
  changed, takes effect on the proxy's next read, not before.
- **No answer, no access.** When `signon`'s database cannot be read for too
  long, the proxy drops every subject's ids rather than keep serving the last
  ones it had.
- **The row-level security mode.** There the proxy enters each connection for
  the service account as it does for a person, with the cluster extension's
  session lock; chapter 11 has the mode.

What the proxy does not do is ask `signon` whether the login is good. It
proves a client's password against its own per-user verifiers: SCRAM-SHA-256
verifiers it makes, or a SCRAM verifier or md5 hash read from a PgBouncer
user list, PgBouncer's way. On YT's path, then, the proxy's configuration
proves who the program is, and `signon`'s row says what it may reach. The one
call into the service-account side the proxy makes is the read of the enabled
list. **Shipped** in `ytproxy`; its login check against its own verifiers is
**tested**, by the proxy's unit tests in the nightly's run of them.

*Example: `ex/p3/07-proxy-login/`.*

<figure>
<img src="/cap/img/p3-07-proxy.svg" alt="how each credential reaches a PostgreSQL role: a client secret and an API key through signon's checks to the row's role and groups in a host, and a PostgreSQL password through ytproxy's own verifiers to the account of that user name, read from signon on a timer">
<figcaption><b>Figure 3.07.2.</b>
Two paths to a role: in a host, a token's current check and an API key's
lookup both end at the row; on YT's path the proxy proves the password with
its own verifiers, takes the user name as the account, and has its groups
and ids from a timed read of the enabled list, while `signon`'s argon2 check
goes uncalled.
</figcaption>
</figure>

## The cluster's own jobs hold service accounts

The one worked example of a machine identity inside the product is the
column-encryption jobs, the work that encrypts the existing values of a
column and the work that reverts it. In the design, `ytserv` signs in to
`ytproxy` as a `signon` service account of its own, at the top level of the
encryption scale, so the jobs are a machine with an account like any other.
The person who asked for the job is not lost behind it: the leader checks the
requester's own encryption level when the job is approved, and every audit
row names the requester.

`signon` 1.2.0 lists the account for these jobs among its changes, and its
documentation says the jobs sign in to the proxy as an account of their own.
1.2.0 is published on crates.io, so in this book's terms the jobs' account is
**shipped**. Chapter 13 has the jobs, their levels and their approval.

## The other machine surface: a daemon that authenticates people

One more path through `signon` is used by programs, and it is easy to
confuse with this chapter's. Chapter 06's sign-in without a browser serves an
etcd server's Auth API: the program passes on a person's address and
password, gets a session token with no cookie, and checks that token on each
request. The program there is a relay. It proves a person's credentials, not
its own, and it holds no service account.

The two paths meet in nothing but the crate. A service account is a program
signing in as itself, under a role it was given; the browserless sign-in is a
program signing a person in, under the person's account and roles. Chapter 06
has the second, with its shared limits and its once-a-minute write.

<figure>
<img src="/cap/img/p3-07-person-program.svg" alt="a person and a program signing in as itself compared row by row - what proves it, what it holds, what is read on every use, its LABAC subject and what ends it - with a daemon that relays a person placed in the person's column">
<figcaption><b>Figure 3.07.3.</b>
A person and a program side by side: a password or a provider against the
program's own secret, a session against a token or a key looked up each time,
a subject from mapping rules with a moving version against one built from the
row at version 1, and a daemon that relays a person on the person's side.
</figcaption>
</figure>

## What the token does not say

The token's claims are the account's id as the subject, its name, its role,
its groups, the time it was issued and the time it expires. That is the whole
set.

- **No issuer and no audience.** Nothing in it names who issued it or the
  service it is meant for; a checker knows it by the key alone.
- **No scope.** A token is the whole account, for the reason section 1 gave.
- **No token id.** Nothing identifies one token to revoke it; section 7's
  stamp does that for all of an account's tokens at once.
- **No binding to its holder.** It is a bearer token in RFC 6750's sense.

The OAuth2 family has standard answers for each of these, and none is built:
mutual-TLS client authentication and certificate-bound tokens (RFC 8705), a
client that proves itself with a signed assertion instead of a secret
(RFC 7523), sender-constrained tokens (DPoP, RFC 9449), and endpoints to
introspect or revoke a token (RFC 7662, RFC 7009). They are named here as
background, **not built**, and no source of this book argues for or against
them. What stands in for them is section 3: a short life, and a row read on
every use.

## Status: shipped in signon, unused in the test estate

- **Shipped.** Service accounts are in `signon` 1.1.0, dated 2026-11-22, behind
  a feature that is off by default: the table, the three ways in, the token
  endpoint, the two token checks, rotation and the switch.
- **Shipped in 1.2.0.** The ES256 key and the account for the encryption
  jobs, in the release published on crates.io on 2026-11-29.
- **Tests in the crate, and no run of them read.** Four tests cover the
  feature. Two need nothing: a token carries the account, its role and its
  groups and fails under another key, HTTP Basic splits at the first colon so
  a secret may contain one, and a machine's subject has its groups and
  version 1. Two run against a scratch PostgreSQL and return early without
  one: the three ways, each rotated and each closed by the switch, and a
  token that stops with its account. The nightly runs the crate's tests with
  its default features, which leave the service accounts out, so none of the
  four is in its run. The 1.1.0 release notes record the crate's whole suite
  passing with every feature; that is the release's statement, not a run
  this book read.
- **Tested in the proxy.** `ytproxy`'s login against its own verifiers -
  SCRAM-SHA-256 and md5, a right password, a wrong one, another user name, a
  PgBouncer user list's secrets - is covered by the proxy's unit tests, which
  need no database. In the nightly's run of 2026-12-04 05:00 UTC, 483 of them
  passed.
- **Unused in the public suite.** The public suite for the leveled access
  path migrates the feature so that the table exists for the proxy to read,
  and states that no service account is used.
- **Made by the host.** The crate's HTTP surface for machines is the token
  endpoint alone. Accounts are made, rotated and switched by the crate's
  library calls, from the program that embeds it.

The tag for this chapter's mechanism is therefore **shipped**, not **tested**
in this book's sense; what is **tested** is the proxy's own login check.

*Example: `ex/p3/07-the-crates-own-tests/`.*

## Where the argument fails

**Nothing is measured.** No source gives the token endpoint's latency, the
cost of the current check's read, the cost of argon2 on any machine, or the
per-client limit under load.

**No public check uses a service account.** The crate's four tests are the
evidence; the nightly does not build the feature they test, and two of them
need a database besides. None of the three ways has been driven against a
running cluster.

**The password way is not the proxy's check.** On YT's path the program's
PostgreSQL password is proven by the proxy's own verifiers, and the account
row decides only what it may reach. The argon2 check of section 6 is a
facility, built and with a test of its own in the crate, that nothing in the
estate calls.

**Part of it is new.** The ES256 key and the account the encryption jobs sign
in with are only in 1.2.0, published on crates.io on 2026-11-29; a deployment
still on 1.1.0 has neither.

**No guidance on choosing.** No source says which of the three ways suits
which kind of program, or why a host would turn on more than one.

## What follows

Chapter 08 takes the flows this chapter left to people: OAuth2 and OIDC
sign-in, SAML and the broker. Chapters 09 and 10 define the levels and the
mapping a machine's groups feed into, and chapter 10 owns the subject and its
version that section 8 only borrowed. Chapter 11 has the row-level security
mode the proxy enters a service account's connection under. Chapter 13
returns to the encryption jobs whose login appeared here, and chapter 19 says
what the estate actually verifies.

## Examples

One is **verified**: the proxy's own unit tests, as the nightly's run of them
logged them on the run read for chapter 19, trimmed where marked. One is
**simulated**: a program run on the machine this book was written on, and
its real output. One is **illustrative**: the crate's own tests of the
service accounts, described with no output, because no run of them was read.
`ex/README.md` defines the classes.

- `ex/p3/07-client-credentials/` - one row with a secret per way kept as its
  SHA-256, a model of the token endpoint taking the grant as form fields and
  as HTTP Basic, and a current check that reads the row. Every refusal reads
  `invalid_client`, a role changed in the row is the role the check answers,
  the switch ends a token and switching back does not revive it, and
  rotating the API key ends a token the client secret got. It marks that the
  names, the lifetime and the claims are the model's, not the crate's.
- `ex/p3/07-proxy-login/` - the proxy's tests of its login: the SCRAM vector
  of RFC 7677, a verifier written and read back, a SCRAM and an md5 login
  that pass with the right password and are refused with a wrong one or
  under another user name, and the three kinds of secret in a PgBouncer user
  list. It marks that no service account and no `signon` is on that path.
- `ex/p3/07-the-crates-own-tests/` - the crate's four tests of the feature,
  what each checks and what each needs. It marks that the nightly builds none
  of them and that two need a database, which is why the tag stays
  **shipped**.

## Sources

Public, quotable with attribution:

- `ytproxy/README.md` (MIT), the security configuration, Subjects, and the
  PgBouncer configuration with its user list: a service account as the
  session's database user, the refresh interval, the row-level security mode
  entering a connection for a service account, and the proxy's own login
  verifiers.
- the public suite for the leveled access path in `yt-cluster-lite/tests`
  (PolyForm Noncommercial), its README, Notes: the feature migrated for the
  table's sake, no service account used.

Release notes: `signon/release-notes/1.1.0.md` (2026-11-22: service accounts,
three ways in, the token endpoint; the suite passing with every feature) and
`signon/release-notes/1.2.0.md` (published on crates.io 2026-11-29, though
the note still says "Not published yet": ES256 token keys, a service account
for the column encryption's jobs).

Internal, read for mechanism and not reproduced: `signon/README.md` on the
architecture, service accounts, groups that encrypt columns, and keys; the
crate's service-account schema for the table's columns; the crate's
service-account source and its tests, for the checks, the token and its
claims, rotation, the switch and the subject; `signon/DESIGN.md` on the
security invariants; `ytproxy`'s source for its single read of the enabled
accounts; `yt-cluster/arch1_22.md` for the place of service accounts in the
crate's architecture; `yt-cluster/secrets.md` for the jobs' login.

External, named and not read here: RFC 6749 (section 4.4, client
credentials), RFC 6750 (bearer tokens), RFC 7523, RFC 7662, RFC 7009,
RFC 8705 and RFC 9449 (DPoP); RFC 7677 (SCRAM-SHA-256), whose example
exchange the proxy's tests check against.

<!-- nav -->
*[&larr; 3.06 Identity: `signon`](06-identity-signon.md) &middot; [up: Part 3](00-part.md) &middot; [3.08 SSO: OAuth2, SAML and the broker &rarr;](08-sso-oauth2-saml-and-the-broker.md)*
<!-- /nav -->
