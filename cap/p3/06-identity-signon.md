---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "06"
order: 306
title: "Identity: `signon`"
permalink: /cap/3/06-identity-signon/
---

# 06. Identity: `signon`

> Chapter 01 split this part between two adversaries, the box and the person;
> this chapter opens the second half. Before anything can decide what a person
> may read, something has to say who the person is, and here that is `signon`:
> a Rust crate a site's back office mounts, with its tables in the site's own
> database. The chapter says what an account is, how a password is kept and
> checked, what a session is and how it ends, what each table keeps and in
> what form, and what the crate deliberately does not do. The accounts, the
> hashing and the sessions are shipped; the keyed storage of a mailed code is
> shipped in 1.2.0, published on crates.io on 2026-11-29; the crate's place
> inside a replicated cluster is one stated rule and a design. Nothing in it is
> measured, and no public check exercises an account route. The reader should
> finish able to say what a reader of the tables gets, what a rejected caller
> learns, and when a suspension takes effect.

## `signon` is a crate, and it solves half the problem

`signon` is a library, not a service. A site's back office applies its schema
at startup, builds its state from the environment and mounts its router under
a path of its own. What it brings is registration, email verification,
password sign-in, sessions, password reset, OAuth2 and OIDC sign-in, SAML 2.0
and, for a program, a service account. Each site keeps its own database, and
nothing is shared between sites but the code: one schema, one set of handlers,
one session mechanism, one set of security invariants.

The crate's own architecture draws the line the rest of this part is read
against.

- **Authentication is `signon`'s.** It says who the caller is.
- **Authorization is the services'.** `signon` decides the levels - roles,
  key-range permissions, leveled attributes - and a service enforces them:
  `ytproxy` rewrites a statement, a database's row-level policy compares with
  what `signon`'s SQL half answers, an etcd server checks key ranges.

The second half is chapters 09 to 11. `signon` depends on no other service:
an etcd server depends on `signon`, never the reverse.

The account side is **shipped**; release 1.1.0 is dated 2026-11-22 and is on
the public crate registry. Release 1.2.0 is there too, published 2026-11-29,
though its release note still says it is not; the one thing in this chapter
that only it carries is said where it comes up. A guardrail for the LLM paths,
which runs a model's statement as the asking subject, is described in the
crate's documentation and built later: **design**.

<figure>
<img src="/cap/img/p3-06-place.svg" alt="signon as a crate inside a site's back office with the site's own database, the services that enforce what it decides on one side, and the cluster's secret store of the box half on the other, offering the host's data key">
<figcaption><b>Figure 3.06.1.</b>
`signon`'s place: a crate a site's back office mounts, with its tables in
the site's own database; it says who the caller is and the services of
chapters 09 to 11 enforce; the box half's secret store is named as the source
of the host's data key, in release 1.2.0; an etcd server depends on
`signon`, and its use inside YT is design.
</figcaption>
</figure>

## An account is one row, and both of its halves are optional

The accounts table holds one person per row: a local password, a federated
identity, or both. Both credential columns may be empty.

- **The password hash** is empty for an account made through single sign-on
  that never set a local password. Such an account has no password to guess.
- **The address** is unique, stored lowercased and trimmed, and may be empty.
  An account made from a brokered sign-in whose provider gave no address, or
  gave one it does not vouch for, has none. It reads as verified, because
  nothing is waiting to be confirmed, and it can never be found by address.
  Uniqueness still holds: PostgreSQL lets any number of NULLs through a
  unique constraint.

An empty address is the right answer rather than a placeholder, and the
design says why: an address nobody vouched for, kept on the account, would let
a later sign-in vouched for that same address merge into an account someone
else created. The rule that keeps an unvouched address out of an existing
account is chapter 08's; here it shows as a column allowed to be empty.

A linked provider account is a row of its own in a separate identities table,
keyed by the provider's stable subject id and never by the address, which the
person can change. One account can therefore hold several providers, which two
provider columns on the account row could not express. Suspension is a flag on
the account row, read on every request rather than carried in a token, which
is section 5's point. **Shipped**.

## argon2id at the crate's defaults, and a policy that is only length

A password is hashed with argon2id at the defaults of the `argon2` crate, with
a fresh random salt per password, and kept as a PHC string. The design gives
the reason no number is pinned: the defaults follow OWASP's recommended
parameters, and numbers pinned locally would only stop following them when the
crate is updated. The consequence for this book is that the memory, time and
parallelism cost belong to a dependency, and no chapter can print them.

The policy is length: at least 8 characters, at most 256, and not equal to
the account's address. Composition rules - a digit, a symbol - are absent on
the grounds NIST SP 800-63B gives, that length is the property that matters.
The upper bound is not about people. argon2's cost grows linearly with the
input, so an unbounded password field would be a cheap way to spend the
server's time.

A rejected new password is the one authentication message that says why: too
short, too long, or the address. Being vague about a password someone is
choosing only hides the rule from its own owner. Every other rejection is the
next section's single answer. **Shipped**; the length policy, the address
check and the fresh salt per password are **tested**, by the crate's own unit
tests in the nightly's run of them.

*Example: `ex/p3/06-password-policy/`.*

## One answer for every rejection

Two leaks are closed together: whether an address has an account, read from
what an answer says and from how long it takes.

- **What it says.** Registration answers `201` and the same body whether or
  not the address was taken. A request to resend verification and a request
  for a password reset always answer `200`. Every credential failure - no
  account, a wrong password, an unverified or suspended account, a bad token -
  is one `401` with one body and one error code, whichever check failed. The
  code is the same in all six languages the crate answers in, and a client
  acts on the code and shows the text.
- **How long it takes.** When no account matches, sign-in still runs argon2,
  against a real hash computed once per process and never matched, so an
  unregistered address does not answer measurably faster than a wrong
  password on a real account.

The hard case is the mail relay. Three endpoints take an address and send
mail: registration, the resend and the reset request. If the relay's health
check fails, all three answer `503` to every caller, decided before any lookup
by address. The design names the reason: the uniformity carries the guarantee,
not the status code, and a `503` that appeared only for addresses that would
really have triggered a send would name exactly those addresses during an
outage. A service with no relay configured at all does not reach this point:
it refuses to start.

The answers are **shipped**, and the code being one in every language is
**tested** by the crate's unit tests. That they leak nothing is the design's
claim, **asserted**; section 13 says what exercises it.

*Examples: `ex/p3/06-one-code-six-languages/`, `ex/p3/06-timing-decoy/`.*

<figure>
<img src="/cap/img/p3-06-one-answer.svg" alt="the requests that could tell an address with an account from one without, and the single answer each gets: 201, 200, one 401, the same time, 503 to everyone, and the one answer that says why">
<figcaption><b>Figure 3.06.2.</b>
What a rejected caller learns: registration and the two mail requests
answer alike whatever the address, every credential failure is one `401`
with one code, a missing account still costs an argon2 verification, a
failing relay refuses everyone, and only a new password is told why.
</figcaption>
</figure>

## Sessions are rows, and the cookie is not one of them

A session is an opaque row on the server, not a signed token. The browser
only ever talks to its own site, same-origin, through the site's Worker, so
there is no cross-site cookie problem to design around, and a row can be
deleted.

- **The cookie** carries 32 random bytes. The sessions table keeps only their
  SHA-256, so a reader of the table - a backup, a log, an injection elsewhere
  in the application - gets no cookie that works.
- **The handle** is a separate uuid, which listing and revoking use. The
  handle is never the cookie.
- **The route in** is recorded on each session: a password, a verification
  link, a reset, a provider, a customer connection, or a caller that is not a
  browser. Ending exactly the sessions one connection minted is one statement.
- **The attributes** are `HttpOnly`, `SameSite=Lax`, `Secure` and a root
  path. `Secure` can be dropped only by a setting meant for local plain HTTP.

Revocation is the reason for the shape. A password change ends every other
session of the account; a reset ends all of them, because a reset that leaves
another session alive is not a recovery. A signed-in person can list their
sessions, the current one marked, and end one or all the others; ending one is
scoped to the caller in the SQL itself. Signing out deletes the row, and an
optional task the host starts sweeps expired rows.

On every request the crate reads the account and its roles again. A
suspension, a revoked role or a sign-out of every device takes effect on the
next request, where a signed token carrying the account's verification and
roles would stay valid until it expired. **Shipped**.

<figure>
<img src="/cap/img/p3-06-session.svg" alt="a session from the route it came in by, through the cookie the browser holds and the row that keeps only its hash, the account read again on every request, to the six ways a session ends">
<figcaption><b>Figure 3.06.3.</b>
A session's life: the browser holds 32 random bytes and the table their
SHA-256, a handle and the route in; every request finds the row by the hash
and reads the account and its roles again; signing out, ending one or the
others, a password change, a reset, a connection's sessions and a sweep end
it.
</figcaption>
</figure>

## No secret is compared in application code

The crate holds an invariant that removes a class of timing and race bugs
rather than mitigating it.

- **Looked up by its own hash.** A link token or a session token is found by
  the hash of what was presented. The database finds the row or does not, and
  there is no comparison in the application whose duration could be measured.
- **Checked and spent in one statement.** A verification or reset token is
  matched by an update that applies only while it is unused and returns the
  row. Nothing separates validating a token from consuming it.
- **A short code the same way.** A mailed six-digit code is matched inside the
  guarded update that spends it.

The single exception is stated with it: the key a site's Worker presents to
vouch for a client's address, section 10's, is a configuration secret, and it
is compared in constant time over the SHA-256 of both sides, so that neither
its content nor its length leaks. Two neighbouring rules complete the
invariant: passwords and tokens never reach a log line, a debug rendering or
an error body, and payload limits are checked before anything touches the
database. **Shipped**; the invariants are the design's, **asserted**.

## A mailed code the database cannot read, and the key it takes from the host

A six-digit code is drawn from a million values, and chapter 01's rule asks
for something slower or keyed for a value drawn from few. The crate keys it.

With the host's data key, 32 bytes or more, a mailed code is kept as
HMAC-SHA256 under that key of a first hash the page may compute itself:
SHA-256 over a fixed domain label, a salt and the code. The salt is the
address for a verification code, and the hash of the pending sign-in's token
for a code that finishes a provider sign-in. A page that sends the first hash
never sends the code; one that sends the code has the server compute the same
hash. The stored value is still matched inside the update that spends it.

The same key removes a second stored value. The PKCE verifier of an OAuth
flow is derived at the callback from the data key and the state the provider
hands back, and kept nowhere; chapter 08 has the flow. A key under 32 bytes is
refused.

Where the key comes from is the host's business. For YT, the crate's
documentation names the cluster's secret store of chapter 05 as the host's
store, which makes this the one direct tie between the person half of the part
and the box half. All of it is in 1.2.0, which crates.io lists as published
on 2026-11-29, though its release note still says it is not: **shipped**. Its
unit tests pass in the crate's tree, in the nightly's run of the crate tests;
that is evidence about the code, not about the published package.

*Example: `ex/p3/06-keyed-code/`.*

## What the schema keeps, and the one secret kept in the clear

The schema is a YAML file Schema Guard applies at every boot, diffed against
the live database and never destructive, so every site that mounts the crate
converges on one schema without an ordered chain of migrations. Its column
descriptions say what each table keeps.

| table | a row is | secret material, and its form |
|---|---|---|
| accounts | a person | the password as argon2id; the verification token as SHA-256, the token never stored; a mailed code keyed (1.2.0); the unsubscribe token in the clear |
| linked identities | a provider account linked to an account | none: the provider's subject id, and the address it reported, kept for audit only |
| password resets | one reset | the mailed token as SHA-256; a used flag and an age checked in code |
| sessions | one session | the cookie as SHA-256 |
| roles and grants | a role name; a grant | none; read on every request, so a revocation is immediate |
| authentication events | one event | none, by rule: never a password or a token; append only |
| OAuth states | an authorization in flight | the state as SHA-256; the PKCE verifier, kept nowhere with a data key |
| pending sign-ins | a provider sign-in that cannot finish yet | its token as SHA-256; a mailed code keyed (1.2.0); swept after an hour |
| browser marks | which accounts one browser made or signed in to | the cookie as SHA-256 |
| list subscribers | an address on the mailing list | the confirmation token as SHA-256; the unsubscribe token in the clear |
| the send log | one non-essential mail per account and kind | none: a failure's reason from the relay, never a credential |

Every secret the crate hands out by mail or cookie is 32 bytes of the
operating system's randomness, and what lands in the database is its SHA-256 -
chapter 01's rule, whose second branch allows a plain hash for exactly that.

The unsubscribe token is the exception, in both places it appears. The schema
calls it the one secret stored unhashed, and forced rather than careless: every
later mail has to rebuild a working link next to the address, and a link in
mail sent long ago has to keep working, which a hash makes impossible. What the
token grants is turning that mail off, so a database read that yields it gives
nothing a reader of the database could not already do. Chapter 01's rule counts
it as no secret for that reason.

The accounts table also records where its people connect from: the address
an account was created from, and the time and address of the last sign-in.
Each session and each authentication event keeps the client's address and
user agent. Chapter 18 reads the event table. **Shipped**.

<figure>
<img src="/cap/img/p3-06-tables.svg" alt="signon's tables one per row, each with the secret material it keeps and its form written beside it - argon2id, SHA-256, keyed, in the clear or none - with the accounts row highlighted">
<figcaption><b>Figure 3.06.4.</b>
What each table keeps, and in what form: the password as argon2id, every
token and cookie as SHA-256, a mailed code keyed under the host's data key
in release 1.2.0, the unsubscribe token in the clear, and the
tables that hold no secret at all.
</figcaption>
</figure>

## The origin guard, and a browser mark that is not a boundary

Two mechanisms look like security, and the sources price them differently.

**The origin guard** refuses a state-changing request from an origin the site
does not claim. The list defaults to the site's own public origin. The design
calls it belt to braces: `SameSite=Lax` and an API that takes only JSON
already stop a cross-site form post, which cannot set a JSON content type, and
the explicit list is one line of middleware that removes the argument. It has
two exemptions by exact path - a provider's callback posted across sites with
the single-use state, and the one-click unsubscribe of RFC 8058 posted by a
mail client - and nothing else. Chapter 08 has both.

**The browser mark** is a random cookie, `HttpOnly` and host-only, kept 400
days and set on every sign-in and every registration answer. Its hash and the
accounts that browser made or signed in to are kept in a table. It has one
use: to ask before a second account is registered from one browser, with a
`409` a client switches on and a flag that goes ahead anyway. Because it is
set on every registration answer alike, and the question depends on the cookie
alone and never on whether the address is registered, it does not undo the
single answer of section 4. The schema calls it a nudge, not a security
boundary: clearing cookies resets it. **Shipped**.

## Who the caller is, and the limits that depend on the answer

Every limit per client address rests on one question, which address is the
client's, so the crate settles it before any handler runs. It is written for
one deployment: the service binds the loopback, and the only way in is a
tunnel that reports the client's address in a header. A site's Worker may
forward to another zone, where the tunnel reports the Worker's own address for
every visitor. There the Worker vouches for the real client with a second
header and a shared key of at least 16 characters, and that address replaces
the tunnel's for the limits, the sessions, the audit rows and the recorded
sign-up and sign-in addresses. A forwarded address without the right key is
stripped and ignored, because the tunnel's hostname is public. Without the
rule, every visitor would share one bucket.

The limits themselves are of two kinds.

- **Volume.** Every endpoint that takes no session and either sends mail or
  tests a credential is limited per client address and per account address,
  in sliding windows. A program's sign-in, section 11's, shares sign-in's
  counts: one count per address.
- **One address, repeated.** A resend is refused within 60 seconds of the
  last one for the same account, and a six-digit code allows 5 wrong tries,
  reset at each send. A 32-byte token needs no such cap.

The counters live in the process, and the crate's source states that scope: it
fits a service run as one instance behind its proxy, and a shared store is the
change it names for a service run as several, with the handlers unchanged.
**Shipped**; the window sizes are the code's, and no document states them.

## One check per request would be one replicated write

Here, once, the crate reasons about living in a replicated database. It
serves callers that are not browsers - an etcd server's Auth API first - over
the same accounts and sessions.

- **A sign-in without a browser** applies the browser sign-in's limits, its
  single sign-on rules and its single answer, and returns a session token with
  no cookie. The session records the caller, so every session it opened ends
  in one call.
- **An identity check** answers the account and its roles as they are now,
  or nothing for an unknown, expired, unverified or suspended session.
- **The last-seen time** is written at most once a minute. The documentation
  gives the reason: a caller checks on every request, an etcd server on every
  key read, and a replicated database would otherwise carry a write per
  check.

`etcds`' own public documentation states the other side. With its auth
feature an etcd user is a `signon` account named by its address, its sign-in
is `signon`'s with the limits and rules above, and its token is a `signon`
session. For YT, adopting it means `signon`'s tables in the cluster's database,
synced like any other table, so that a token signed in on one node is known on
every node. As chapter 05 said, the cluster does not turn this on: the crate
side is **shipped** in 1.1.0, and its use inside YT is **design**.

One degradation rule is stated beside it. The tables stay in the database,
and with PostgreSQL not answering, or a feature's tables absent, a TOML file
serves the role permissions while grants and revocations are skipped and
logged. The file answers as written, so a permission revoked in the table
stands in the file until the table answers again; the documentation says to
keep the two in step. **Shipped**.

## What this design deliberately avoids

The design names five mechanisms common in account code that the crate does
not have, each by the failure it causes.

- **Passwords under an unsalted fast hash**: a precomputed-table target.
- **A token signing key written into the source.**
- **A unique index over login and password together**, which reports that
  someone else already has this password as an insert failure.
- **An enum discriminant read through an unsafe pointer cast**: undefined
  behaviour on an enum with no fixed representation.
- **Token claims that carry verification and roles**, so a suspension or a
  role change takes effect only when the token expires.

One more choice belongs with them: the verification token is random, not a
hash of the address. An address is not a secret, so a hash of it proves
nothing about access to the inbox.

What is **not built**, each with its reason:

| not built | the reason the design gives |
|---|---|
| MFA and TOTP | no site asks for it yet; a column can be added when one does |
| account deletion, soft-delete columns | no product has the feature, and the schema carries no unused deletion columns ahead of one |
| notifications to a person's own channels, with proof of ownership | the crate's notifier sends to channels a site sets up, not to a person's |
| translated web components | the API's errors and the mail are in six languages; the components are English |
| single sign-on across sites | two sites are two products with two sets of customers |
| sending the newsletter | the crate collects the list; a bulk-send job, its retries and its bounces stay out of a crate on the request path |

## What is tested, and from where

Three kinds of check exist, and none of them is a public check of an account
route.

- **The crate's unit tests** cover pure logic: token shapes, the password
  policy, the limiter's window, redirect validation, address normalisation,
  mail-template contents, the PKCE challenge and the provider registry. The
  1.1.0 release notes record 197 tests passing with every feature. The
  nightly runs them too, with the default features: in the run of 2026-12-04
  05:00 UTC, 87 passed on the crate's tree. A test that needs a scratch
  PostgreSQL returns early where there is none and is counted as passed, so
  that run proves the pure logic and nothing about an account route.
- **A smoke script of 41 checks** drives a running service of a site over
  HTTP and reads the verification, reset and subscription links back out of
  its log: registration, the enumeration guards, verification and its replay
  refused, sessions, password change, reset, and the mailing list end to end.
  It belongs to the site, not to the crate's repository.
- **The crate's flow suite** drives the real router in process against a
  scratch PostgreSQL, with a mock provider and a mock single sign-on service,
  and is skipped with a note where there is no database. Among what it covers:
  the browser mark's question, the unsubscribe paths and the forwarded client
  address counting only with the shared key. The keys its signing tests need
  are made on first run and never checked in.

The public suite for the leveled access path builds on 1.1 from the public
registry, applies the schema and makes its accounts through the call that
makes one from a tool; it exercises the mapping of chapters 09 and 10, not
sign-in, sessions or the single answer. So
the tag for this chapter's account claims is **shipped**, not **tested** in
this book's sense; what is **tested** is the pure logic under them - the
password policy and its salt, the address's form, one code in every
language.

*Example: `ex/p3/06-labac-accounts/`.*

## Where the argument fails

**No public check covers an account route.** The checks that do exist are
the crate's own or a site's. The nightly runs the crate's unit tests, and
the ones that would drive a route return early there without a database.

**Nothing is measured.** No source gives a sign-in's latency, argon2's
verification cost on any machine, a throughput, or the limiter under load.

**The cost parameters are a dependency's.** That is the stated choice, and it
also means an update of the `argon2` crate can change them with nothing in
this estate recording the values.

**The cluster story is one rule.** The once-a-minute write is the only place
a source reasons about these tables being replicated. No source documents
their commit level, or what a partition does to a live session or to a
sign-in.

**Compliance is unargued.** Account deletion and a second factor are not
built, with reasons, and the schema keeps client addresses against people. No
source reasons about what either costs an operator who must answer for them.

## What follows

Chapter 07 takes the same accounts and asks what a program signs in with: a
client secret, an API key, a PostgreSQL password, each kept hashed and each
closable at once. Chapter 08 takes the provider side, where the rule this
chapter only named - never join an account on an address nobody vouched for -
gets its flows, with the state, the PKCE verifier and the two exemptions of
the origin guard. Chapters 09 to 11 take what a signed-in subject is allowed
to do, the half section 1 said `signon` does not solve. Chapter 18 reads the
authentication events this chapter only listed.

## Examples

Three are **verified**: the crate's own unit tests, as the nightly's run of
them logged them on the run read for chapter 19, trimmed where marked. That
run compiled the crate's tree at 1.2.0, with its default features, and the
tests it counts are the ones that need no database. One is **simulated**: a
program run on the machine this book was written on, with the same `argon2`
crate, and its real output. One is **illustrative**: the public suite's
sign-in, described from its scripts with no output, because it is run by
hand and no run of it was read. `ex/README.md` defines the classes.

- `ex/p3/06-password-policy/` - the crate's tests of the password: a round
  trip, the same password hashed twice to two strings, an empty or broken
  stored value verifying nothing, and the policy at both bounds and against
  the address in another case; with them, an address kept lowercased and
  trimmed. It marks what the run is not: the released package, or a request.
- `ex/p3/06-one-code-six-languages/` - the crate's tests of its messages:
  every error starts with its code, every language has every English message
  with the same places, and the single credential failure carries one code in
  English and in German. It marks that the single answer itself is a test that
  needs a database and proves nothing in this run.
- `ex/p3/06-timing-decoy/` - argon2id at the crate's defaults, a fresh salt
  per hash, and three sign-ins timed: the right password, a wrong one, and a
  name with no account verified against a decoy hash made once at start. The
  two refusals take as long as each other. It marks that the times are a
  model's on one machine, not the product's.
- `ex/p3/06-keyed-code/` - the crate's tests of the keyed code, in the
  crate's tree at 1.2.0: the HMAC is the standard one, the code and the page's
  first hash of it reach one stored value, another code, address or key does
  not, the PKCE verifier is made again from its state, and a short key is
  refused. It marks that the run is of the tree, not of the published package.
- `ex/p3/06-labac-accounts/` - the public suite's host program, the smallest
  site the crate can be mounted in: the person signs in at the provider, and
  the host finds or makes the account and runs the mapping rules. It marks
  that no account route is on that path.

## Sources

Public, quotable with attribution:

- the public suite for the leveled access path in `yt-cluster-lite/tests`
  (PolyForm Noncommercial), its README: built on `signon` 1.1 from the public
  registry, accounts made from a tool, no account route exercised.
- `etcd/agent.md` (the `etcds` repository, MIT), sections Auth and "Auth - not
  adopted yet": an etcd user as a `signon` account, its sign-in and token, and
  what adopting it in YT means.

Release notes: `signon/release-notes/1.1.0.md` (2026-11-22: sign-in without a
browser, the file fallback, 197 tests) and `signon/release-notes/1.2.0.md`
(published on crates.io 2026-11-29, though the note still says "Not published
yet": mailed codes kept under the host's data key, the PKCE verifier derived,
a data key under 32 bytes refused).

Internal, read for mechanism and not reproduced: `signon/README.md` on the
architecture, the endpoints, the browser mark, sign-in without a browser,
keys and what the tables keep, the environment, the schema, the tests and the
languages and codes; `signon/DESIGN.md` on what the crate keeps and avoids,
its decisions, what it adds, its security invariants, the origin guard's
exemptions, the unsubscribe token and what is not built; `signon/schema.yaml`
for every table's column descriptions; the crate's source for the password
policy and the timing decoy, the limiter's stated scope, the keyed code and
the once-a-minute write; `yt-cluster/secrets.md` on the rule and the
unsubscribe token; `yt-cluster/arch1_22.md` for the tables staying in the
database, with the file fallback.

External, cited by the design and not read here: NIST SP 800-63B on
composition rules, OWASP's guidance behind the argon2 defaults, and RFC 8058
for one-click unsubscribe.

<!-- nav -->
*[&larr; 3.05 SecretKV on the etcd KV](05-secretkv-on-the-etcd-kv.md) &middot; [up: Part 3](00-part.md) &middot; [3.07 Authentication for machines &rarr;](07-authentication-for-machines.md)*
<!-- /nav -->
