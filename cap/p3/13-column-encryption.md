---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "13"
order: 313
title: "Column encryption"
permalink: /cap/3/13-column-encryption/
---

# 13. Column encryption

> Chapters 09 to 12 decide which rows a person reaches. This chapter takes one
> step further in: a column whose values the database never holds in the clear,
> sealed by `ytproxy` on the way in and opened on the way out for the members of
> the groups that name it. Encryption is declared by a LABAC group, not by a
> table; the declaration names a store secret, never a key; a second named level
> decides who may decrypt, write, convert or revert; each value is bound to its
> column, its key and its row; and an existing column is converted by a cluster
> job, not by a script. The proxy's engine ships in `ytproxy` 0.3.x, the jobs
> and the audit table in YT Cluster 1.21.7, and the column's storage in Schema
> Guard 2.6.1. The table of groups and the encryption level ship in `signon`
> 1.2.0, published on crates.io on 2026-11-29. Nothing in it is measured.
> An encrypted column is one declaration in a group, not a change to the
> application that reads it. The reader should finish able to say who opens an
> encrypted column, what a stored value is bound to, what the column can no
> longer be used for, and when a converted column may be called encrypted.

## Encryption is declared by a group, not by a table

A column is encrypted for someone. The unit that says so is a LABAC group,
chapter 09's: the seventh of the model's tables holds one row per group that
encrypts, with the group's name, a flag that says it encrypts, and a JSON
document naming its columns. `ytproxy` reads those rows on the same timer on
which it reads the subjects, as chapter 07 said of a service account's
groups.

So the question "is this column encrypted" has two halves, answered in two
places.

- **The schema says how the column is stored.** Chapter 12's last section
  has it: a column declared encrypted is `bytea` whatever its declared type,
  with a CHECK that it holds an envelope and a version column beside it.
- **The group says for whom, and under which key.** Its JSON names the
  column and the store secret that keys it, and its members are the people
  the proxy opens the column for.

The table's DDL never names a reader. A column two groups name alike is one
column, open to the members of both, so access to it grows by adding a group,
not by changing the schema. And the same LABAC rules still decide the row:
the proxy's rewrite of chapters 11 and 12 runs on a statement that reads an
encrypted column as on any other, so a member of the group sees the plain
value of the rows they reach, and no other rows.

The storage half is **shipped** in Schema Guard 2.6.1 and **tested** in the
crate, as chapter 12 said. The proxy's reading of the groups is **shipped**
in `ytproxy` 0.3.x. The table it reads them from is `signon` 1.2.0's, and is
**shipped** in that release.

*Examples: `ex/p3/13-the-column-in-the-schema/`,
`ex/p3/13-a-pdf-sealed-and-read-back/`.*

## What the group's JSON says about each column

The JSON holds one entry per column, keyed by the column's full name -
database, schema, table and column. That name is also part of every value's
binding, section 6's. Each entry has one field that is required and six that
are not.

| field | required | what it says |
|---|---|---|
| the secret | yes | the name of the store secret that keys the column now |
| the type | no | what a client sees the column as: `text`, `jsonb` and so on; `bytea` when not set |
| the previous secret | no | the key before, while a rotation runs |
| a source column | no | a plain column of the same table, by its name alone, with its type: what an apply reads from |
| a version column | no | a column holding, for each row, the name of the key that sealed it |
| in place | no | instead of a version column: the encrypted column itself holds plain values still to seal |
| recovery | no | whether the key has a copy under the store's recovery wrap |

`signon` reads and checks every group: each column named in full, a secret
named, a source that is a column name and nothing more, and a version column
and in-place not both. A group that does not read is left out, and said in
the log.

Two of the fields settle how a value reaches the database. What is sealed is
the value's text form, as the client writes it in SQL or sends it as a text
parameter, for every type but `bytea`, whose raw bytes are sealed. A binary
parameter or result is taken only where the type's binary form is its text's
bytes (`text`, `varchar`, `json`, `xml`), `jsonb`'s form of a version byte and
the text, or `bytea`'s; another type sent in binary is refused. And on every
write the proxy seals, it sets the row's version column to the key's name, so
the row says which key it is under. **Shipped** in `ytproxy` 0.3.x, where the
sealing of each type's text form has a unit test that no run read for this
book executed; the group's checks are `signon` 1.2.0's, **shipped** there.

*Example: `ex/p3/13-the-proxys-own-tests/`.*

## The declaration holds a secret's name, never a key

Chapter 01's one rule has three branches, and this chapter uses two of them.
A value needed back is encrypted, with its key held outside the database. The
name of a secret is not a secret. The group's JSON is the second kind of
thing: it lives in a database, it replicates, and it holds names only.

The key is a secret of the cluster's store, chapter 05's, sealed like any
other under the master key. `ytproxy` opens it itself, as a member of the
store: it has a key pair of its own, enrolled and approved by an operator as
a node is, and the master key is wrapped for it, as chapters 02 and 05 said.
It reads the sealed secret from etcd's `/secret/` mirror on its node, which is
answered to callers on the node's own host only, so the proxy runs on the
node's host. Nothing opened travels: a key exists in the clear only in the
proxy's memory.

There it is held per client session, for a configured time and no longer
than to the session's next idle point, and zeroed when it goes. Keeping it out
of swap and core dumps is the service unit's job, which turns both off. Why a
key belongs to the client's session rather than to a pooled backend is
chapter 14's. One more property of a key is counted rather than held: each
key's encryptions are counted across the cluster, with a warning past 2^31
and no sealing near 2^32, at which point the key is to be rotated - chapter
15's.

The consequence for the threat model of chapter 01 is direct. A database
backup, a node's PostgreSQL role and a reader of the cluster WAL hold the
column's envelopes and the secret's name, and no key. **Shipped** in
`ytproxy` 0.3.x, whose documentation states the key's lifetime, the counting
and the store membership.

*Example: `ex/p3/13-a-pdf-sealed-and-read-back/`.*

<figure>
<img src="/cap/img/p3-13-a-secrets-name.svg" alt="a group's row in signon's table of groups that encrypt, naming each column by its full name and the store secret that keys it, read by ytproxy on the node's host, which opens the key itself as an approved member of the store and holds it in the clear only in memory, beside the store sealing the key under the master key and the database holding the column as bytea with an envelope check, over a band: a backup, a node's role and a reader of the cluster WAL hold envelopes and a name, and no key">
<figcaption><b>Figure 3.13.1.</b>
The declaration names a secret. The group's JSON says which store secret
keys a column; the proxy opens that secret itself, as a member of the store,
and the key is clear only in its memory, so what the database and its copies
hold is envelopes and a name.
</figcaption>
</figure>

## The right to decrypt is a second named level, beside the clearance

A person opens an encrypted column through two gates, and both must pass.

- **A group.** The person is a member of a group whose JSON names the column.
- **A level.** The person's encryption level reaches what the statement
  does with the column.

The encryption level is a named level of chapter 09, by its own name. It is
set the way the security access level is: by `signon`'s mapping rules, or by
a level set for one person, which stands over the rules. So the right to
reach a row and the right to open a column in it are held apart. A person
cleared to read every row of a department, without the encryption level, is
refused a statement that reads the column; a person with the encryption level
and no clearance reaches no row to open.

The scale has six steps above zero.

| level | what it allows |
|---|---|
| 0 | nothing: the same as not set |
| 1 | rotate: the key changed under a column, by a job |
| 2 | decrypt |
| 3 | decrypt, and encrypt the values it writes |
| 4 | request the apply job: a column's existing plain values sealed |
| 5 | request the revert job: a column's values opened back to plain |
| 6 | admin: alone updates a row's labels |

A read of an encrypted column needs 2, a write needs 3. The level is the one
the session works at, so a session that lowered its level for its own
statements, as chapter 10 showed, has the lower one here too. A refusal names
the column, the groups that open it and the level it needed. The check in the
proxy is **shipped** in `ytproxy` 0.3.x; its unit test - the levels
cumulative, and a group of the column's needed at every level - was not in a
run read for this book. The level itself is `signon` 1.2.0's, and is
**shipped** in that release.

*Example: `ex/p3/13-the-proxys-own-tests/`.*

<figure>
<img src="/cap/img/p3-13-two-gates.svg" alt="one person with two named levels held apart, the security access level deciding the rows and the encryption level deciding what may be done with the column, through two gates - a group whose JSON names the column, and the encryption level reaching a read at 2 or a write at 3 - beside the cumulative scale from 0 to 6, over a band: cleared without the encryption level is refused, the encryption level without clearance reaches no row">
<figcaption><b>Figure 3.13.2.</b>
Two gates. A statement on an encrypted column needs a group that names the
column and an encryption level that reaches what it does; the clearance
decides the rows, separately, so either alone opens nothing.
</figcaption>
</figure>

## The scale is cumulative, and only its top touches a row's labels

Each level does its own action and every one below it, as the action scale
of chapter 09 does. A person at 5 may revert, apply, encrypt, decrypt and
rotate. Three steps of the scale carry more than their name.

- **Level 1 gets no plain value.** It is a service application's level. A
  rotation opens each value with the previous key and seals it with the new
  one inside the proxy, and the requester at 1 is never handed what was
  opened.
- **Level 5 is a declassification.** A revert puts the plain value back in
  the table, readable by every role with SELECT on it. The request is
  audited, with the requester named.
- **Level 6 alone updates a row's labels**: the columns a table's security
  paths start from, chapter 12's - its department and its levels.

The last is enforced in two places. In the proxy, a statement that sets a
label column of a table with an encrypted column - in a SET, in a tuple
assignment, or in an ON CONFLICT clause - is a label update, refused below 6
and audited at 6. In PostgreSQL it is a column privilege: Schema Guard grants
UPDATE on the label columns to the proxy's admin role only, and to every other
grantee UPDATE on the other columns. The table-level UPDATE is revoked on
every deploy, whatever the deploy's own revoke setting, because a grant left on
the table would keep the labels writable.

The reason is the one chapter 12 gave for a level on a write: a row's labels
decide its readers. A person who could lower a row's level, or move it to
another department, could hand its encrypted values to the readers of that
level or department. **Shipped**: the scale in `ytproxy` 0.3.x and stated in
`signon` 1.2.0's documentation (**shipped** there); the column privileges in
Schema Guard 2.6.1, **tested** in the crate; the proxy's marking of a label
in a tuple or an ON CONFLICT clause, whose unit tests were not in a run read.

*Examples: `ex/p3/13-the-column-in-the-schema/`,
`ex/p3/13-the-proxys-own-tests/`.*

## The envelope binds a value to its column, its key and its row

An encrypted column holds an envelope, never a value. Its layout is a short
fixed header that marks it as an envelope, the length and the name of the key
that sealed it, a 12-byte nonce, the ciphertext and a 16-byte tag. The cipher
is AES-256-GCM, the cipher of the store's own envelopes, with a fresh random
nonce for every seal, so two seals of the same value differ.

The key's name travels in clear. It is a store secret's name, never the key,
and it says which of the column's keys opens the value: the current one, or
the previous one while a rotation runs.

The AAD binds the value to its place. It holds a fixed domain label, the
column's full name, the key's name and the row's primary key as PostgreSQL
prints it, the columns of a composite key joined by a zero byte, each part
framed by its length. So:

- a value copied to **another row** of the same column does not open;
- a value copied to **another column** does not open;
- a value whose header is edited to **name another key** does not open;
- a value with **any changed byte** does not open.

Binding the row's key has a cost the proxy pays itself: the key must be
known before the value is sealed. An INSERT that leaves its key to the table
has the key taken first - a uuid made by the proxy, or an integer from the
table's sequence, for which the session's user needs USAGE on it - and
written into the statement.

The construction mirrors the store's envelope of chapter 05, with a row's
place where the store has a secret's place. **Shipped** in `ytproxy` 0.3.x.
The proxy's unit tests check that a value opens at its own column, row and key
only, that a changed byte or a renamed key does not open, that each seal takes
a fresh nonce, and that a key left to the table is taken first; no run read
for this book executed them.

*Examples: `ex/p3/13-the-proxys-own-tests/`, `ex/p3/05-envelope-binding/`.*

<figure>
<img src="/cap/img/p3-13-the-envelope.svg" alt="an envelope as a strip of bytes - a header, the key name's length, the key's name in clear, a 12-byte nonce, the ciphertext, a 16-byte tag - over the data its tag is made over and it does not carry: a domain label, the column's full name, the key's name and the row's primary key as PostgreSQL prints it; four values that do not open - copied to another row, to another column, with the key renamed, with a byte changed - and a band on what a random nonce costs the database">
<figcaption><b>Figure 3.13.3.</b>
The envelope. The key's name travels in clear; the column, the key and the
row are bound through the tag and carried by no byte, so a value opens only
where it was written. A fresh nonce for every seal is also why the database
can no longer compare the column.
</figcaption>
</figure>

## The column map refuses before a session starts

The proxy builds a map of the encrypted columns from the groups' JSON and the
cluster's schema map, chapter 12's: each table's primary key, its columns and
its label columns. Four things are refused while the map is built, before any
statement arrives, and each refusal is the design's consequence rather than a
gap in it.

- **A table with no known primary key.** The AAD holds the row's key; with no
  key there is nothing to bind a value to.
- **A key of a type the proxy cannot print as PostgreSQL does.** Integer
  types, `uuid` and text keys are bound; a `date`, `numeric` or `char(n)` key
  refuses the column, because its printed form could differ from what a
  client wrote.
- **Two groups that name one column unalike** - another secret, another
  previous secret, another type. The column is refused until they agree; the
  proxy never picks one of them by chance. Two groups that name it alike make
  one column, open to both.
- **A group whose JSON does not read.** Its columns are refused, not
  treated as plain: the table is mapped with an encrypted column on which
  every statement is refused.

A refused column is not hidden. Every statement that names it is refused with
the reason the map recorded, and the reasons are said once in the log when
the map is built. **Shipped** in `ytproxy` 0.3.x, with a unit test for the
groups that agree and disagree and a table with no key, one for keys of the
three refused types, and one for a group that does not read - none of them in
a run read for this book.

*Example: `ex/p3/13-the-proxys-own-tests/`.*

## What the database and the cluster give up on an encrypted column

Encryption with a random nonce has a price, and the price is paid in
features. A sealed value compares with nothing, so on an encrypted column the
database can no longer:

- compare, sort or group by it;
- match it with `LIKE`;
- index it, with a B-tree or with GIN;
- apply a JSON operator to it.

Equality is not available either. A deterministic mode would give equality
at the price of showing which rows hold equal values, and no such mode is
built: every seal is randomised.

The cluster gives up two things of its own, both stated in the design.

- **A JSON value merges whole.** The document tables of Part 4 merge a JSON
  value path by path. A sealed JSON value is an opaque byte string, so two
  writers' changes to it merge as two whole values.
- **Equal writes are not equal.** The same value written on two nodes is two
  different ciphertexts. In the clear the two copies would agree; sealed,
  they differ, and the cluster sees a difference the plain values would not
  have had.

The list of what the proxy refuses on such a column is section 11's, and
the detail of what the column loses in each place is chapter 14's. The
losses are **asserted** by the design and follow from the cipher
(**derived**); the absence of a deterministic mode is **shipped**, in the
sense that nothing in the proxy offers one.

## Apply, revert and rotate are cluster jobs, not a migration script

A table that already holds plain values needs them sealed, and sealing a
column is a change on every node. It is not done by a script an operator runs
against one database. It is a job of the cluster's job layer, a row of the
replicated job table, in three kinds:

- **apply** seals a column's existing plain values, read from its source
  column or, in place, from the column itself;
- **revert** opens them back to plain;
- **rotate** opens each value with the previous key and seals it with the
  new one - chapter 15's.

The path of a request has four steps.

1. **A person asks through the proxy**, with a SELECT of a function the proxy
   answers itself, naming the kind and the column. The proxy checks the
   column's group and the level the kind needs - 4 for apply, 5 for revert, 1
   for rotate - and writes the job's row, its parameters signed with the
   proxy's own store key: the column, the requester's account and level, the
   proxy's uuid and the time.
2. **The leader approves it** only when the signature verifies with the key
   the operator approved for that proxy, and only when the requester's level
   reaches the kind's. A row written past the proxy, unsigned or signed by
   anything that is not an approved store member, is refused. A request older
   than an hour is refused too, and one table has one active job at a time.
3. **The leader runs it** batch by batch, back through the node's `ytproxy`,
   signing in as the job's own login, whose password is a store secret: a
   password written in the setting itself is refused. Each batch is a
   statement the proxy answers itself, so the sealing, the opening, the
   checks and the audit take the one code path a person's statement takes.
4. **The requester is read again at every batch**: their level and their
   groups as `signon` gives them now, and the rows LABAC gives them. A
   requester who loses the level has the next batch refused, and every audit
   row names the requester, not the job's login.

The job survives what any job of the layer survives: it resumes after a
restart or a change of leader. In the design the job's login is a `signon`
service account at the top of the scale, chapter 07's. **Shipped**: the jobs
and their approval in YT Cluster 1.21.7, the request and the batches in
`ytproxy` 0.3.x. The approval's three refusals - no parameters, a level too
low, no verifiable signature - are **tested** by a topology script of the
public suite, which passed in the nightly run of 2026-12-04. The job's service
account is `signon` 1.2.0's, **shipped** there.

*Example: `ex/p3/13-the-audit-and-the-approval/`.*

## A column is not encrypted until the older plaintext is gone

Sealing every row of a table leaves the plain values where PostgreSQL and the
cluster already put them: in PostgreSQL's WAL, in the dead tuples the updates
left behind, in each replica, in every backup, and in the cluster WAL.

The apply job deals with the copies on the nodes. It ends with the table
compacted on every node: with pg_repack where that extension and its tool are
installed, with VACUUM FULL where they are not. Either holds a lock on the
table - pg_repack at its start and end, VACUUM FULL while it runs - so the job
says which one it will run as it starts. Each node records its compaction in
the cluster's audit table, and the leader marks the apply done only when
every live node has said so; a node that cannot compact says that too, and
the job's report names it.

Compaction does not reach a backup or a WAL file already written. The job's
report says so in its own words: a column counts as encrypted only once the
WAL, the backups and the cluster WAL older than the apply are gone. That is
the operator's retention schedule, not the job's. A column converted today
is, for a stolen backup of yesterday, a plain column.

The schema side lets an in-place apply begin at all. Schema Guard adds the
envelope CHECK as NOT VALID, so a column that still holds plain values to
seal in place can take it before its apply job runs; new writes must already
be envelopes. **Shipped**: compaction and its per-node confirmation in YT
Cluster 1.21.7, the CHECK in Schema Guard 2.6.1, whose making of it as NOT
VALID is **tested** in the crate. No public check runs an apply and its
compaction.

*Example: `ex/p3/13-the-column-in-the-schema/`.*

<figure>
<img src="/cap/img/p3-13-an-apply.svg" alt="four steps of an apply - a person asks through the proxy, which checks the group and the level and signs the job's row; the leader approves only a verifying signature and a level that reaches the kind's; batches run back through the proxy as the job's login with the requester read again; the table compacted on every node - over where the plain values were: the dead tuples removed by the compaction, the WAL, the backups and the cluster WAL reached only by retention">
<figcaption><b>Figure 3.13.4.</b>
An apply. The job is requested through the proxy, approved by the leader,
run back through the proxy and ended by a compaction on every node; what it
cannot reach, the WAL, the backups and the cluster WAL, decides when the
column may be called encrypted.
</figcaption>
</figure>

## Refusal is the default answer, and a value that will not open ends the session

The proxy rewrites what it can place and refuses the rest. What it places is
short.

- **A read**: a bare encrypted column in the outer select list or in
  RETURNING, and `*` expanded from the schema map's columns.
- **A write**: a value or a parameter of INSERT ... VALUES, or `SET col = ...`
  of an UPDATE that names its row by its key.

Everything else that names an encrypted column is refused: a comparison, an
ORDER BY, a GROUP BY, a function's argument, a subquery's or a CTE's select
list. `IS [NOT] NULL` is the one exception, because it tells nothing of a
value. Some statement kinds are refused whole while they name one: COPY, a
cursor, SQL-level PREPARE, INSERT ... SELECT into an encrypted column, ON
CONFLICT DO UPDATE of one, an UPDATE of the key of a table that has one. So is
a `*` the schema map cannot expand, and a search path set in the same
statement text, which would change what the statement's names resolve to.

Three rules complete the posture.

- **The keys open first.** Before a statement is sent, the keys it needs are
  opened; a statement whose current key will not open is refused there, not
  answered with ciphertext.
- **A value that will not open ends the session.** An envelope that fails
  its tag - a changed value, a value moved from another row - is not passed
  on as noise, and the session goes.
- **Every refusal is recorded.** It goes to the log, to the cluster's audit
  table with who, which column and why, never a value, and to the cluster's
  alerts.

The full list, what each refusal sounds like to a client, and why a name
resolved to a plain table fails safe in both directions, are chapter 14's.
**Shipped** in `ytproxy` 0.3.x, whose documentation states the list. The
proxy's unit tests of the refusals of a comparison and its kin, and of the
other statement kinds and a search path in the same text, were not in a run
read for this book.

*Example: `ex/p3/13-the-proxys-own-tests/`.*

## What is built, and what is covered

The status, said by part rather than implied:

- **Shipped.** The engine in `ytproxy` 0.3.0, carried by the published
  0.3.1: the column map, the envelope, the rewrite of reads and writes, the
  refusals, the keys per session, the cluster-wide use count, the audit and
  the jobs' proxy side. The jobs, their approval, the compaction and the
  append-only audit table in YT Cluster 1.21.7, published 2026-11-28. The
  encrypted column's storage and the label columns' privileges in Schema
  Guard 2.6.1.
- **Shipped in `signon` 1.2.0.** The table of groups that encrypt columns, the
  encryption level and the jobs' service account, in the release published on
  crates.io on 2026-11-29; its release note still says it is not. The shipped
  proxy reads its groups from that table, so the path from a person to an
  opened column needs 1.2.0 and runs on the published release.
- **In the proxy's tests, not in a run read.** Unit tests cover the
  envelope, the map, each type's plain form, the plan of reads, writes and
  refusals, the opening on the wire, the level check and the job's request.
  They are compiled only with the proxy's column encryption feature; the
  nightly builds its default features, and no other run of them was read.
  Two of them, a round trip of the rewrite and a job's batches, run against
  a local PostgreSQL server and are skipped where there is none.
- **Tested on the cluster.** A topology script of the public suite checks
  the audit table on every node and its append-only grants, and the leader's
  three refusals of a job row; it passed all nine of its checks in the
  nightly run of 2026-12-04. Its own header leaves the sealing, the opening
  and the batches to the proxy's unit tests.
- **Demonstrated.** The public suite's LABAC demonstration runs the whole
  path: an operator stores a PDF through the proxy, a second person reads it
  back and renders its text, and the node, queried directly, shows only the
  envelope. It is a scripted demonstration, with no assertions.
- **Recorded in yui, not released.** yui's recorded demo of 2026-12-08 runs
  a three-node cluster
  with the key in the cluster's secret store: a note typed into a no-code form
  is sealed by the proxy, `psql` on a node shows the envelope - its key's name
  and no plain text - the boss reads the note plain through the proxy, and
  another department's manager does not see the row. Its test asserts the
  envelope. The forms that read and write an encrypted column are in yui
  0.5.0, which is not released.

The public LABAC test environment of chapters 09 to 12 builds on the
published `signon` 1.1 and Schema Guard 2.5, and so exercises none of this
chapter.

Encryption is not the column level of chapter 09's section 14, and the two
compose. The column level keeps a column from a person - the proxy refuses a
statement that names it and narrows a `*` around it - and the column is stored
as it is, in the clear on every node, in every backup, to every direct login.
Encryption keeps it from the database: the nodes hold only the envelope, and
the proxy opens it for a member of a naming group with the encryption level.
A column that some may not see and that no node may hold in the clear needs
both; one that only some people may not see needs the column level alone, and
none of the limits encryption puts on what a statement may do with it.

## Where the argument fails

**Nothing is measured.** No source gives the cost of a sealed read or a
sealed write, of an apply over a table of known size, or of the cluster-wide
use count. The suite's benchmark record has no entry for column encryption.
Part 1 priced every commit level; this chapter prints no figure.

**Transparent for a narrow set of statements.** The design's own term is
transparent column encryption, and it holds for bare reads, RETURNING,
INSERT ... VALUES and an UPDATE by key. A query that filters, sorts, groups
or joins on the column is refused. No source works through what an
application does about its WHERE clause, so choosing which columns to encrypt
is a redesign the reader does alone.

**Erasure is not built.** The recovery field is read by `signon`, carried
into the proxy's map with the column, and acted on by nothing. Erasing a
column's values by deleting its key is **not built**.

**Root on the node is still out of scope.** The keys are opened in the
proxy's memory on the node's host. Chapter 01's boundary - nothing keeps a
node's secrets from its root - holds here unchanged.

**No comparison.** No source sets this design beside `pgcrypto`, a
transparent data encryption build of PostgreSQL, or another proxy that
encrypts columns, and this chapter does not supply one.

## What follows

Chapter 14 takes the proxy's way in and way out themselves: the rewrite on
the parse tree, sealing in a literal and in a Bind, opening a read on the way
out, the envelope CHECK as the guard that makes a miss fail closed, the full
list of refusals, and why the keys live in the session. Chapter 15 takes the
rotate job with the rest of rotation, revocation and the recovery key.
Chapter 17 has the alerts a refusal raises, and chapter 18 the audit table
as a record meant to be read. Chapter 19 says what the estate verifies end to
end.

## Examples

Two are **verified**: Schema Guard's unit tests of an encrypted column and
the label columns, as the nightly's `deps` run of 2026-12-04 logged them, and
the topology script of the audit table and the job's approval, as the
nightly's `topology-3` run of the same day logged it, each trimmed where
marked. Two are **illustrative**: the proxy's own unit tests, described with
no output because no run read compiled them, and the public suite's LABAC
demonstration, which asserts nothing and has no recorded run. `ex/README.md`
defines the classes.

- `ex/p3/13-the-column-in-the-schema/` - Schema Guard's tests of a column
  declared encrypted: `bytea` whatever its type, a version column beside it,
  a CHECK that it holds an envelope added NOT VALID, a CHECK already there
  left alone, and with a label admin role named, the table's UPDATE revoked
  and given back by column, the label column the admin role's alone. It marks
  that the tests build SQL and run none.
- `ex/p3/13-the-audit-and-the-approval/` - the topology script on a cluster
  in containers: the audit table on every node, append-only to a role
  granted the rest, and the leader refusing a job row with no proxy
  parameters, a level below the kind's, or a signer that is not an approved
  member of the store. It marks that no job is run and nothing is sealed.
- `ex/p3/13-the-proxys-own-tests/` - the proxy's unit tests of the envelope,
  the map, the plain forms, the plan, the wire, the level check and the job's
  request, test by test, and how to run them with the column encryption
  feature. It marks that the nightly compiles none of them.
- `ex/p3/13-a-pdf-sealed-and-read-back/` - the demonstration's setup and its
  scene of the column: a group naming the column and a store secret, the
  proxy enrolled in the store, a PDF stored by one person and read back by
  another, the node showing an envelope. It marks that it asserts nothing.

The envelope's binding is simulated for the store's own envelope in chapter
05's `ex/p3/05-envelope-binding/`, which this chapter does not repeat.

## Sources

Public, quotable with attribution:

- `ytproxy/README.md` (MIT), section Column encryption: the groups' JSON,
  the encryption level and its scale, reads, writes and refusals, the keys'
  lifetime and use count, the audit and the jobs; section on the store
  member.
- `ytproxy`'s unit tests (MIT): the envelope, the map, the plain forms, the
  plan, the wire and the level check.
- `signon/README.md` (MIT), section Groups that encrypt columns.
- `schema_guard`'s encrypted column and label admin (MIT): its schema of the
  format and its table SQL.
- `yt-cluster-lite/tests` (PolyForm Noncommercial): the topology script for the
  column encryption's audit table and job approval; the LABAC demonstration.

Release notes: `ytproxy/release-notes/0.3.0.md` (not published) and
`0.3.1.md` (0.3.0's proxy); `signon/release-notes/1.2.0.md` (published on
crates.io 2026-11-29, though the note says it is not);
`schema_guard/release-notes/2.6.0.md` (published on crates.io 2026-11-29 as
`schema_guard_tokio` 2.6.0, though the note says it is not) and `2.6.1.md`;
`yt-cluster/release-notes/1.21.7.md` (published 2026-11-28), section
Transparent column encryption.

Internal design documents, read for mechanism and not reproduced:
`yt-cluster/secrets.md`, sections on encryption in `ytproxy` and the
transparent column encryption subproject; the leader's side of the jobs in
`ytserv`.

<!-- nav -->
*[&larr; 3.12 Declaring levels in the schema](12-declaring-levels-in-the-schema.md) &middot; [up: Part 3](00-part.md) &middot; [3.14 Filtering input and output &rarr;](14-filtering-input-and-output.md)*
<!-- /nav -->
