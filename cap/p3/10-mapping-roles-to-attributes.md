---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "10"
order: 310
title: "Mapping roles to attributes"
permalink: /cap/3/10-mapping-roles-to-attributes/
---

# 10. Mapping roles to attributes

> Chapter 09 defined what LABAC decides on: a subject of groups, labels,
> levels and a ceiling. This chapter is how a person gets one, and how the
> answer travels. The title names two mappings, and `signon` keeps them apart:
> a role onto a range of keys, for an etcd server, and what an identity
> provider says of a person onto a LABAC subject, for everything that reads
> rows. The chapter takes each apart - the table, the decision, the fallback,
> the rule, the subject and its version - and then the token, which carries an
> account, a version and the levels asked, and nothing an enforcing side could
> trust on its own. Both mappings ship in `signon` 1.1.0, with tests in the
> crate that no run read here compiled; the key-range half has no consumer
> inside YT yet, and the subject's path to the rows is exercised by a public
> fixture run by hand, with no run of it recorded. Nothing in it is measured.
> The reader should finish able to say, for a change made at the identity
> provider or in a table, which consumer sees it and when.

## Two mappings, not one: a role onto a key range, a claim onto a subject

The chapter's title reads as one mechanism. The sources have two, with separate
tables, separate features of the crate and separate consumers.

| | the role half | the subject half |
|---|---|---|
| what is mapped | a `signon` role | an identity provider's attribute, claim or group |
| onto | a range of keys in one key space, with read, write or both | an ABAC group, a label with its level, a ceiling, a PostgreSQL role, a named level |
| the feature | key-range permissions | LABAC |
| decided | per request, from the role grants | at each sign-in and each SCIM change, stored as the subject |
| consumer | an etcd server's Auth API | `ytproxy`'s rewrite, row-level security policies |

Chapter 06 drew the line both halves sit on: `signon` decides the levels and a
service enforces them, and `signon` depends on no other service. An etcd server
depends on `signon`, never the reverse.

What no source does is map a `signon` role onto an attribute. The mapping rules
read what a provider says, never the roles an account holds, and no rule's
output is a role of the first half. The two vocabularies touch in exactly two
places, and both are named where they come up:

- **Deleting a role** takes its key-range grants with it, even in a build
  without the key-range feature (section 3).
- **The approval feature of `etcds`** reads both an account's LABAC subject and
  its `signon` roles to decide who may approve a queue's message. That feature
  is chapter 16's, and its use inside YT is **design**.

So the chapter is about mapping identity onto access twice, in two shapes, and
the reader looking for a bridge from a role to an attribute will not find one.
**Shipped** as the crate's stated architecture; the absence of a bridge is
**derived** from the rules' columns.

<figure>
<img src="/cap/img/p3-10-two-mappings.svg" alt="two columns kept apart - an account's roles, a grant on a key range, the decision on a range and an etcd server's Auth API on one side; a provider's claims, the mapping rules, the subject and its version and the proxy and row-level security on the other - with no bridge between them and the two places they touch">
<figcaption><b>Figure 3.10.1.</b>
The two mappings, side by side: a role onto a key range, decided on every
request for an etcd server, and a provider's claims onto a subject, decided at
sign-in for everything that reads rows. No rule reads a role and none gives
one; the two touch where a role is deleted and in `etcds`' approvals.
</figcaption>
</figure>

## A role is a name, re-read on every request

The role half hangs off the account tables of chapter 06. A role is a row with
a name, and a grant links it to an account. Chapter 06 gave the property that
matters here: the crate reads an account's roles from the database on every
request, so a revoked role stops working on the next one, where a token that
carried the roles would keep them until it expired.

A service that is not a web page reaches the same tables through the crate's
library calls, chapter 06's sign-in without a browser. Three of them carry this
half.

- **The identity check** answers the account behind a session token and its
  roles as they are at that moment, and nothing for an unknown, expired,
  unverified or suspended one.
- **Role management** is a short list: list the roles, add one, delete one,
  grant one, revoke one. An etcd server's own user and role calls are answered
  through them.
- **The last-seen time** is written at most once a minute, for chapter 06's
  reason: a caller checks on every request, and a replicated database would
  otherwise carry a write per check.

That is the whole management surface. Nothing in it is a policy language: a
role means what its grants say, and the grants are the next section.
**Shipped** in 1.1.0.

## A role's grant: a range of keys in one key space

With the key-range feature, the crate's migration adds one table. Each row is
one grant.

- **The role** it belongs to.
- **The key space**, as the caller names it: `etcd` for an etcd server. The
  design names an etcd server as the first key space and leaves room for
  others.
- **A key and a range end**, both bytes, with etcd's own range convention. An
  empty end is the key alone. A single zero byte is every key from the key on.
  Anything else is the end of the range, not included, so a prefix such as
  `/app/` is the range up to `/app0`.
- **The permission**: 1 read, 2 write, 3 both.

The table is unique on the role, the key space, the key and the end, so the
same range granted again replaces the permission it had, as etcd's own grant
does. A grant of 3 serves a request for read alone and a request for write
alone; a grant of 1 serves only a read. The table is read per request, as the
role grants are, so a change takes effect at once on the side that reads it.

Deleting a role takes its grants with it, also from a build without the
feature, so a role removed by a site that never turned key ranges on leaves no
orphaned grant behind. **Shipped** in 1.1.0.

`etcds` reads a range in the same convention. Its own tests, in the nightly's
run, check the three forms - an empty end is one key, a zero byte runs to the
end of the key space, any other end is not included - and a prefix sent as the
range up to its last byte bumped: **tested** in `etcds`.

*Examples: `ex/p3/10-etcds-ranges/`, `ex/p3/10-the-crates-mapping-tests/`.*

## Adjacent grants cover together: the decision on a range

The decision is one pure function: given a role's grants, a key, a range end
and the permission wanted, may the caller touch that range. The documented rule
is coverage by the grants together, not containment in one of them.

- **Only grants that give the permission count.** A write grant does not close
  a gap in a read.
- **The grants are sorted and swept.** Each grant is turned into an interval of
  keys; the covered stretch starts at the asked key and grows with every grant
  that starts at or before its end. The first grant that starts past the
  covered stretch is a gap no later grant can close, and the answer is no.
- **An unbounded grant answers at once.** A grant to every key from some key on
  covers anything that starts within reach of it, and a bounded grant never
  covers an unbounded range.
- **A permission that is not 1, 2 or 3** is refused, and so is a request for
  nothing.

The crate's tests read as the rule's specification: a key alone is allowed only
where it is granted and a longer key is another key; a prefix grant covers its
keys and sub-ranges and nothing past either end; two adjacent grants cover a
range across both, in either order, and a gap between them refuses the range
that spans it; a mixed pair does not cover for the permission only one of them
gives. **Shipped**: those tests need no database, and none was in a run read,
because the nightly builds the crate without the key-range feature. A model of
the rule, with its own grants, gives the same answers.

`etcds`' public documentation states the consumer's side in the same words: a
range read or written needs a permission covering it, adjacent grants together,
and a transaction is checked for each range it compares, reads or writes. The
list of ranges is **tested** in `etcds`' own tests in the nightly's run: a
transaction's compares and ranges read, its puts and deletes write, nested
transactions included. That each entry is then checked against `signon`'s
grants sits behind a feature that run does not build, so it stays **asserted**
from the documentation. The crate's documentation states that etcd's grants
behave this way; this book did not read upstream etcd's specification to
confirm it, so that comparison is **asserted**.

*Examples: `ex/p3/10-two-mappings/`, `ex/p3/10-the-crates-mapping-tests/`,
`ex/p3/10-etcds-ranges/`.*

<figure>
<img src="/cap/img/p3-10-adjacent-grants.svg" alt="three cases on one axis of keys - two read grants side by side covering a range across both, a gap between two grants refusing the range that spans it, and a write grant failing to close a gap in a read - over the sort and sweep that decides them">
<figcaption><b>Figure 3.10.2.</b>
Coverage by the grants together, not containment in one: `a..c` and `c..e`
cover `b..d` though neither does alone; a gap no later grant can close refuses
the range across it; a grant of the other permission closes nothing. The
decision is one sort and sweep.
</figcaption>
</figure>

## The TOML file is a working backup, and it can be out of step

Chapter 06 gave the degradation rule in one paragraph. For the role half it is
the mechanism that keeps an etcd server answering when the database does not.

- **When it serves.** With PostgreSQL not answering, or the key-range table
  absent, the two reads - a role's grants, an account's grants through its
  roles - answer from a TOML file the host names, by a library call or an
  environment setting.
- **What it does not do.** A grant or a revoke is skipped, answered as not
  done, and said in the log, as for a role that does not exist.
- **What it says.** The file answers exactly as it is written. A permission
  revoked in the table still stands in the file until the table answers again.
  The documentation's instruction is to keep the two in step.

The file has the table's shape in two parts: roles, each with its grants as a
key space, a key, a range end and a permission; and accounts by id, each with
its roles. The documentation's own example has a reader of one prefix, a role
with every key of the key space, and one account given the reader role. A
permission outside 1 to 3 in the file is refused when the file is read. Both
the reading and the fallback itself are **shipped**, each with a test in the
crate, the fallback's needing a scratch PostgreSQL; neither test was in a run
read.

The subject half has no such file. Its rules, subjects and entries are read from
the database or not at all, so with the database gone a sign-in makes no
subject and no token is minted. The role half degrades to a known, possibly
older, answer; the subject half refuses. **Derived** from the documentation's
statement that the file serves the role mappings and every other table
operation is skipped.

*Example: `ex/p3/10-the-crates-mapping-tests/`.*

## A mapping rule reads one claim and gives up to five things

The subject half starts at a rule. A rule is a row, and the rules are applied in
id order. Each one has two halves.

What it matches:

- **A source**: SAML, OIDC, SCIM, or any of them.
- **A claim name**: the attribute or claim it reads, `groups` for group
  membership.
- **A match kind**, held to four values by a check constraint: by name, the
  value equal to the pattern; by prefix, the value starting with it, the rest
  captured; by regular expression, the pattern matching the whole value, its
  groups captured; or by id, the group's id at the provider, which SCIM
  carries.

What it gives, each optional:

| gives | what it is |
|---|---|
| an ABAC group | a name; the matched value or a capture may be written into it |
| a label | a key and a value, captures allowed, with a level that caps what an entry matched through that label may give - chapter 09's label cap |
| a ceiling | a cap on the action scale |
| a PostgreSQL role | the group role `ytproxy` logs in to a node as for the person; captures allowed |
| a named level | a name and a value, the value a number of 0 or more or a capture of the claim |

Where the claims come from is the crate's own sign-in. An OIDC `id_token`'s
`groups` claim becomes one claim per group, whether the provider sends an
array or a single string, and a value that is not a string is dropped. A SAML
assertion gives one claim per attribute value, and its groups again under the
name `groups`, whatever the attribute was called. Chapter 08 verified both
before they get here.

A rule is checked when it is added: a regular expression that does not compile,
a named level with a name and no value, or a literal level that is not a number
of 0 or more, is refused. **Shipped**, with tests in the crate of every match
kind with its captures, a regular expression held to the whole value, and a
group's claims from an `id_token`; none of them was in a run read.

*Examples: `ex/p3/10-two-mappings/`, `ex/p3/10-the-crates-mapping-tests/`.*

<figure>
<img src="/cap/img/p3-10-one-rule.svg" alt="one rule in three columns - what it matches, a worked case turning the claim /clearance/3 into the named level 3, and the five things it may give - over the subject every rule makes together, its version and the refusal when no rule fires">
<figcaption><b>Figure 3.10.3.</b>
A rule matches one claim by name, prefix, regular expression or id, and gives
up to five things: a group, a label with its level, a ceiling, a PostgreSQL
role, a named level. Every rule against every claim makes the subject, whose
version moves only when the access does.
</figcaption>
</figure>

## The subject is the result; the version is its identity

The mapping runs at each sign-in and each SCIM change. It takes every rule
against every claim, and what fires builds the subject.

- **Groups and labels**, as a set: a group given twice is one group.
- **PostgreSQL roles**, in the order of the rules that gave them, each once.
  Which one a transaction runs as is chapter 11's.
- **The ceiling**: the lowest of the matched rules' ceilings.
- **Named levels**: section 8.
- **The rules that fired**, by id, so a subject can say why it is what it is.

The subject is stored as one row per account: a version and a JSON body. The
version is the point. It moves when the access moved and for nothing else: two
subjects are the same access when their groups, labels, ceiling, PostgreSQL
roles and named levels are equal, and a mapping that reproduces the same access
keeps the version it had. A first subject is version 1, and every change of
access is the next number. A role less is a change of access, and so is a lower
ceiling.

The order of writes is fixed. One mapping of an account runs at a time, under a
lock held in its transaction, so a sign-in and a SCIM change arriving together
each continue from the version the other wrote: neither is lost, and no two
states share a version. When the version moves, the
crate tells the embedder through a hook it sets; what the embedder does with
that is its own.

**Shipped**, with tests in the crate, none of them in a run read: groups,
labels and the lowest ceiling made from three claims; the same claims again
keep the version and a contractor claim moves it; a token current until the
subject moves on; two mappings at once giving versions 1 and 2, each told to
the hook once. The database tests need a scratch PostgreSQL. A machine's
subject is not made this way: chapter 07's is built from its row, version 1
always.

*Examples: `ex/p3/10-two-mappings/`, `ex/p3/10-the-crates-mapping-tests/`.*

## Named levels: the highest rule, and a person's own row above it

Chapter 09 defined named levels and their precedence. Two details belong to the
mapping.

**A rule's level is read from the claim.** A rule matching a clearance claim by
the pattern of an `L` followed by digits, with the level's value written as the
first capture, turns a claim of `L5` into level 5. When several matched rules
give the same name, the highest counts. A value that is not a number of 0 or
more, or a name that is not letters, digits and underscores, gives nothing and
says so in the log; the crate's test puts a negative number, a word and a bad
name through it and gets none of them.

**A person's own row is applied in the same transaction.** Setting or removing a
person's level takes the account's lock, writes the row and recomputes the
stored subject's levels from what the rules gave, which the subject keeps
beside them for exactly this. If the levels changed, the version moves at once
and the hook is told, so a token minted at the level before is stale. Setting
the same level again moves nothing. A row written for an account that has never
signed in waits, and is read at its first sign-in. Removing the row lets the
rules' level count again.

The name is the schema's to choose. The security access level is only the name
a table's declaration gets when it names none; the crate's tests use a review
level and an audit level beside it, and the public fixture maps two names from
two group trees. **Shipped**, with tests in the crate, the per-person row's
needing a database; none of them was in a run read.

*Examples: `ex/p3/10-two-mappings/`, `ex/p3/10-the-crates-mapping-tests/`.*

## A ceiling caps actions, not levels; no rule means no subject

Two edges of the mapping fail closed.

**The ceiling.** The lowest ceiling among a person's matched rules is the
subject's, and it caps what access-control entries give, never a named level.
The crate's test shows the use: a contractor claim with a rule whose ceiling is
2 brings a subject whose ceiling was 4 down to 2 and moves its version. Nothing
about the person's clearance changes. A deployment can lower what someone may
do to rows without touching which rows they may see.

**No rule, no subject.** Authentication succeeding is not authorization
existing. A person whose claims fire no rule has no subject, and the token page
answers such an account with a refusal rather than a token for nothing. The
public fixture is written to check both ways to get there: one person signs in
at the provider in no group and is refused a token, and another, who held one,
loses every group and is refused at the next sign-in. Chapter 09 called the
first one the model refusing to make a subject; here it is the mapping's
output.

**Shipped** in 1.1.0, the crate's tests of the ceiling and of the refusal not
in a run read; the fixture's two refusals are **asserted**, because no run of
it is recorded.

*Examples: `ex/p3/10-two-mappings/`, `ex/p3/10-the-crates-mapping-tests/`,
`ex/p3/10-the-regroup/`.*

## The token carries an account, a version and the levels asked

The token is a pointer, not a bag of claims. It is a JWT whose body is:

- **the account's id**, as the subject;
- **the subject's version**;
- **the issue time and the expiry**;
- **the levels it was minted at**, when any were asked; a token minted with
  none carries no such claim at all.

There are no groups in it, no labels, no roles and no reachable ids. Whoever
enforces must therefore read the subject itself, and the crate's check makes
that the only way to use one: a token is good only while its version is still
the version of the stored subject. A token of an older subject, or of an
account with no subject, answers nothing. The moment the mapping moves a
person's access, every token the person holds is stale.

That makes the version the revocation mechanism. There is no list of issued
tokens and no token id: moving a subject's version retires all of the person's
tokens at once, and nothing retires one. This is the trade chapter 07 made for
service tokens with the row read on every use.

The key decides the algorithm, never the token, as chapter 07 stated for
service tokens. In 1.1.0 the key is a shared secret and the token is HS256, so
the side that checks holds the bytes that sign. In 1.2.0, a key given as an EC
P-256 private key in PKCS#8 PEM signs ES256, and the checking side holds only
the public half: it can verify a token and cannot make one. 1.2.0 is published
on crates.io, so the ES256 case is **shipped**.

The token page is opened to a signed-in person by the crate's configuration:
with a key set, it answers a page with the token and a copy button, or, asked
for JSON, the token, its expiry and the version. A token lasts 8 hours unless
the configuration says otherwise. Without a key there is no page.

**Shipped** in 1.1.0, with tests in the crate, none of them in a run read: a
token carries the account and the version and fails under another key or after
its expiry; a token minted with levels carries them and one without has none;
the page refuses an account with no subject and answers the version it signed.

*Examples: `ex/p3/10-two-mappings/`, `ex/p3/10-the-crates-mapping-tests/`.*

## A level asked lives in the session, never in the shared ids

Chapter 09 gave the rule: a person may work below their own level and never
above it. The mapping decides where each part of that is held.

- **The token's top.** The token page takes a level in its query, the unnamed
  one for the security access level or a named one by its name, and mints a
  token whose asked level is that token's top. Asking above the person's own is
  refused, and so is any level of a name the person has none of, since their
  own of it is 0.
- **The session's level.** Through `ytproxy`, a session may lower its level
  further with a SET statement and reset it again, never above the token's top
  and never above the person's own. `ytproxy` answers these statements itself
  and does not send them to a node.

Where they live is the design's point. `ytproxy` keeps one set of reachable ids
per subject, shared by every session of that person. The token's top and the
session's ask are applied to a copy for that one session, and only when they
lower something. So a person who opens one session at level 2 and another at
full level gets both, and neither leaks into the other.

The token reaches `ytproxy` in one of two ways its documentation states: a SET
statement in a session, for an application's pooled connection, or as the
password of a database login, for `psql` and similar clients, over TLS only
because a password travels in the clear. Either way it is a bearer token, like
chapter 07's, with the version check and a bounded life standing in for any
binding to its holder.

The crate's side is **shipped**, its tests of the query, the token's top and
the refusals not in a run read. On the proxy's side, `ytproxy`'s own tests in
the nightly's run check the lowest of the person's own level, the token's top
and the session's ask, the subject's ids shared until a session lowers
something and copied for that session alone, the level statements read as the
proxy's own, and a token taken as a login password over TLS and refused over a
plain connection: **tested**. That the proxy answers the level statements
without a node is **shipped** in `ytproxy` 0.2.0 by its release notes. The
public fixture is written to check the asked top and both refusals end to end,
**asserted** with no run recorded. What the rewrite then does with the levels
is chapter 11's.

*Examples: `ex/p3/10-the-proxys-levels/`, `ex/p3/10-the-crates-mapping-tests/`,
`ex/p3/10-two-mappings/`, `ex/p3/10-the-regroup/`.*

## Groups change at the provider: three changes, two modes, the old token refused

The public fixture, which chapter 09 introduced and chapter 19 owns, ends with
the mapping under change. Its rules are four: a department read from a group
path by a regular expression into an ABAC group and the staff's PostgreSQL
role, the reviewers by name into theirs, and two level trees, clearance and
review, each read by a capture into a named level. Three people change groups
at the provider through its admin API.

| change | the next sign-in gives | then |
|---|---|---|
| alice is moved from clearance 2 to clearance 3 | sales, security level 3, review 1 | the new token reaches the project above her old level |
| dave leaves HR | sales alone, security level 1 | HR's rows are not his |
| carol leaves every group | no subject: refused | nothing |

The script checks three things in every row, in both of `ytproxy`'s modes.

- **Nothing moves until the next sign-in.** Until alice signs in again, her
  token gives exactly the access she signed in with. The provider changed;
  `signon` has not been told.
- **The new token is the new access.** The sign-in remaps her claims, the
  version moves, and the token minted then reads what the new level reaches.
- **The token from before is refused** as being of an older subject, with
  nothing read.

**Asserted**: these are what the fixture's scripts check for, run by hand,
and no run of them is recorded. A model with its own names runs the same
sequence. What the environment verifies as a whole is chapter 19's.

*Examples: `ex/p3/10-the-regroup/`, `ex/p3/10-two-mappings/`.*

<figure>
<img src="/cap/img/p3-10-stale-by-version.svg" alt="what a token carries - an account, a version, the times, the levels asked - and what it does not, beside the enforcing side reading the stored subject, over five steps of a group change at the provider ending in the old token refused">
<figcaption><b>Figure 3.10.4.</b>
The token is a pointer: an account, a version and the levels asked, good only
while its version is the stored subject's. A group moved at the provider
reaches `signon` at the next sign-in; the version moves, and once the proxy
re-reads, the token from before is refused.
</figcaption>
</figure>

## Three consumers, three staleness windows

"How fast does a mapping change land" has a different answer for each reader of
it, and one lag in front of all of them.

**Before any consumer: the subject itself.** A group changed at the provider
reaches `signon` only at the person's next sign-in or the next SCIM change for
them. Until then the subject, and every token of it, says what it said. The
fixture's first check is exactly this. A person's own level row, by contrast,
moves the subject at once.

| consumer | reads | a change lands |
|---|---|---|
| `signon` itself | roles and key-range grants per request; a token's version against the stored subject per check | on the next request |
| an etcd server | a token's account and permissions, cached 5 seconds per node | within those seconds; a management call changes the database, not another node's cache |
| `ytproxy` | `signon`'s subjects, entries and accounts, on its refresh interval | at its next read of `signon`'s tables |

The etcd window is the documented one: a revoked role or session stops working
within the cache's 5 seconds on a node that checked it just before. Inside YT
that consumer is not on yet; adopting the Auth API means `signon`'s tables in
the cluster's database, synced like any other table, so that a token signed in
on one node is known on every node. That is **design**.

The `ytproxy` window is its refresh interval. Its documentation's sample sets
30 seconds; the public fixture sets 2 and waits 5 before it asserts that the
token from before is refused.

`signon` tells its embedder of a new version through the hook of section 7;
the consumers in the table each read on their own schedule, and their windows
are the ones above. A deployment that needs a changed access to land sooner
shortens the reading interval: the token's life does not matter, because a
remapped person's token is stale by version, not by age. **Shipped** for
`signon` and `ytproxy`; the etcd window is **asserted** from `etcds`'
documentation; the fixture's setting of the `ytproxy` window is **shipped** in
its files, and the refusal it checks after it is **asserted**, with no run
recorded.

*Example: `ex/p3/10-the-regroup/`.*

## Where the argument fails

**The title's mapping does not exist.** No source maps a `signon` role onto an
ABAC group, label or level. The two halves share an account and touch in two
places; anything more would be invented.

**The key-range half has no running consumer here.** The decision on a range
has tests in the crate, without a database. `etcds` consumes it, and inside YT
its Auth API is not adopted, so no public run drives a key-range grant end to
end.

**No run read of either mapping's own tests.** The nightly builds `signon`
with its default features, which include neither key ranges nor LABAC, so
every crate test this chapter names is a test written, not a result read; and
the public fixture has no recorded run. What ran is the consumers' side:
`etcds`' reading of a range and `ytproxy`'s levels for a session.

**Nothing is measured.** No source times a mapping at sign-in, sizes the
subjects table, runs the range decision over many grants, or costs the
per-request read of roles and grants against a replicated database. The only
timings in this chapter are a test script's own.

**Two inputs are documented and not exercised.** The mapping accepts SCIM
changes and SAML attributes, and no source shows a provisioning run or a SAML
assertion mapped end to end. The public fixture drives OIDC sign-ins and group
changes through the provider's admin API.

**No guidance for writing rules.** Rules apply in id order and every matched
rule contributes. No source says how to review a rule set, test one before it is
live, or move an existing role-based deployment onto rules.

**Levels from elsewhere.** Where an OPA server is configured for named levels,
chapter 09's, its answer replaces what the rules give for those names. The
mapping's answer is then only partly `signon`'s.

**Part of it is new.** The ES256 key is only in 1.2.0, published on crates.io
on 2026-11-29; a deployment still on 1.1.0 signs with a shared secret.

## What follows

This chapter ends at a subject and a token. Chapter 11 takes the decision to the
three places it can be enforced - in the application, in SQL beside row-level
security, or as a rewrite in `ytproxy` - and what each gives up, including how
`ytproxy` enters a connection for the person this token names. Chapter 12 makes
a row's level a schema artifact. Chapter 16 takes the approval scale, and the
one feature that reads both roles and a subject, into a flow. Chapter 19 owns
the fixture whose last checks this chapter borrowed.

## Examples

Two are **verified**: the consumers' own unit tests, as the nightly's run of
them logged them, trimmed where marked. One is **simulated**: a program run on
the machine this book was written on, and its real output. Two are
**illustrative**: the crate's tests of both mappings and the public fixture's
group changes, described with no output, because no run of either was read.
`ex/README.md` defines the classes.

- `ex/p3/10-etcds-ranges/` - `etcds`' tests of the range convention, an empty
  end, a zero byte, a prefix and a half-open interval, and of the list of
  ranges a transaction touches, each with read or write. It marks that the
  feature that checks the list against `signon`'s grants is not in the run.
- `ex/p3/10-the-proxys-levels/` - `ytproxy`'s tests of the levels a session
  works at: the lowest of the person's own, the token's top and the ask; the
  subject's ids shared, and copied only for a session that lowers something;
  the level and token statements read as the proxy's own; and a token as a
  login password over TLS only. It marks that the token in them is a
  stand-in's, not one `signon` minted.
- `ex/p3/10-two-mappings/` - a model with its own names: a decision on a range
  from a role's grants, with adjacent grants, a gap and a grant of the other
  permission; seven rules turning a person's claims into a subject with a
  version that moves only when the access does; a token of an account and a
  version, with levels asked and refused; and a group change at the provider
  making the token before stale. It marks that it models the chapter and does
  not run the crate.
- `ex/p3/10-the-crates-mapping-tests/` - `signon`'s key-range and LABAC
  tests, what each checks and what each needs: the range decision, the table
  and the TOML file; the match kinds, the subject and its version, named
  levels, the token and the token page. It marks that the nightly builds the
  crate without the features they sit behind, which is why the claims they
  cover stay **shipped**.
- `ex/p3/10-the-regroup/` - the public environment's rules, the sign-in
  script's refusals, and the three group changes at the provider with what
  each next sign-in and each old token is expected to give, in both modes. It
  marks that no run of it is recorded, so what its checks show is
  **asserted**.

## Sources

Public, quotable with attribution:

- the public suite for the leveled access path in `yt-cluster-lite/tests` (PolyForm
  Noncommercial): its README (the path, the rules, the checks), its rules and
  entries file, and its sign-in and regroup scripts, which assert each person's
  groups, roles, levels and tops, the asked-level refusals, the refusal of an
  unmapped person, and the old token refused after a change, in both modes. Run
  by hand, not in the nightly.
- `etcd/agent.md` (the `etcds` repository, MIT), sections Auth, Approvals and
  "Auth - not adopted yet": the range check with adjacent grants together, the
  per-range transaction check, the 5-second cache, the approval feature reading
  roles and a subject, and what adopting Auth in YT means.
- `ytproxy/README.md` (MIT), the security section's Subjects and Levels
  paragraphs, and `ytproxy/src/security.rs` for the ids a subject's sessions
  share and the per-session copy; `ytproxy/release-notes/0.2.0.md` for persons
  and levels in the proxy.

Release notes: `signon/release-notes/1.1.0.md` (2026-11-22: sign-in without a
browser, key-range permissions and the TOML file, mapping rules and the
subject's version, the token and the token page for a lower level, 197 tests)
and `signon/release-notes/1.2.0.md` (published on crates.io 2026-11-29, though
the note still says "Not published yet": ES256 tokens).

Internal, read for mechanism and not reproduced: `signon/README.md` on the
architecture, sign-in without a browser and key-range permissions, the file
fallback, and LABAC's rules, levels, token and one mapping at a time; the
crate's key-range and LABAC schema files, for every column's description; the
crate's key-range source and tests, for the range decision and the fallback;
the crate's LABAC source and tests, for claims, matching, the subject and its
version, the lock, per-person levels, the token and the asked level;
`yt-cluster/arch1_22.md` on the `signon` feature, for the subject table and the
token's place in the cluster; the nightly's `deps` log of the run
`20261204-050027`, for which of these tests a run executed and for `etcds`' and
`ytproxy`'s tests that it ran.

<!-- nav -->
*[&larr; 3.09 LABAC defined](09-labac-defined.md) &middot; [up: Part 3](00-part.md) &middot; [3.11 RLS against LABAC &rarr;](11-rls-against-labac.md)*
<!-- /nav -->
