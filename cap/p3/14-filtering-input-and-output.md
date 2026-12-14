---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "14"
order: 314
title: "Filtering input and output"
permalink: /cap/3/14-filtering-input-and-output/
---

# 14. Filtering input and output

> Chapters 11 and 13 used `ytproxy` as a filter and left its mechanism for here.
> This chapter is that mechanism: what the proxy changes in a statement on the
> way in, what it changes in a result on the way out, what it answers itself,
> and what it refuses. The way in is a rewrite of the statement's parse tree -
> the row conditions of chapter 11 and the sealing of chapter 13. The way out is
> forwarded unchanged with one exception: a value of an encrypted column, which
> leaves the node in a pack only the asking statement can open. There is no
> masking and no partial value; "redact" in this chapter means a value left
> closed, or a name left out of the proxy's own reports. The rewrite of rows
> ships in `ytproxy` 0.2.0, the sealing and opening in 0.3.0, carried by the
> published 0.3.1. The groups that name an encrypted column are `signon`
> 1.2.0's, published on crates.io on 2026-11-29. Nothing in it is
> measured. Because the filter works on any statement, it takes an ad-hoc query
> and, by design, one a language model writes. The reader should finish able to
> say where a plain value exists, what the proxy changes in each direction,
> which categories of statement it refuses and why refusal is the design, and
> what a refusal tells each of its readers.

## Why the plain value may exist only in the proxy

Chapter 11 listed the seven places a value sent to PostgreSQL can show:
statement logging with its parameters, the error-statement log, statement
statistics, the activity view, explain and audit extensions, a custom setting
the session can read back, and an error message's detail. Each of them is a
copy the operator does not control row by row, and the cluster adds two more:
every node holds the row, and the cluster WAL carries it between them.

So a value that must not be held in the clear cannot be made plain inside
PostgreSQL, not even for a moment inside a function of the cluster's
extension. It has to be sealed before the first byte reaches a node and opened
after the last byte leaves one. The only component on that path is the proxy
every client already connects through. With the filter there:

- **the node stores and replicates ciphertext**, and every log, statistic and
  WAL record of the cluster sees only that;
- **the node holds no key**, because the keys are opened in the proxy's
  memory, chapter 13's;
- **an error from the node** can carry only what the node holds, the envelope
  and not the value (**derived**).

The same placement serves the row filter for a different reason. A condition
written into the statement is enforced by every node the statement reaches,
without a policy installed on any of them; chapter 11 weighed that against
row-level security. The placement is the design's own argument, **asserted**;
the encryption it serves is **shipped** in `ytproxy` 0.3.x.

## The rewrite happens on the parse tree, never on the text

`ytproxy` changes a statement on its SQL parser's tree and prints the tree
again; it never edits the text. Three properties follow, and the proxy's
documentation states each.

- **A name inside a string or a comment stays as it is.** Only an identifier
  the grammar reads as a table, a column or a function is a candidate.
- **A simple query and a Parse are rewritten alike.** The extended protocol is
  not a way around the filter: the rewrite is applied to the Parse's text
  before the node prepares it.
- **A statement prepared again on another node is the rewritten one.** The
  pool may move a prepared statement to another backend; what is prepared
  there is the text after the rewrite.

The parser is the `sqlparser` crate, version 0.52, built with its visitor.
The same tree serves three rewrites: a file of function renames that maps
PostgreSQL's sequence and advisory-lock calls to the cluster's own, the row
conditions of chapter 11, and the sealing of chapter 13. So the filter reads
exactly what that grammar reads, and section 5 says what it does with a
statement the grammar does not read. **Shipped** in `ytproxy` 0.2.0 for the
rewrite and 0.3.0 for the sealing; the parser and its version are in the
crate's manifest. That a simple query and a Parse reach the node rewritten
alike is **tested** for the function renames in the proxy's unit tests, in
the nightly run of 2026-12-04.

*Examples: `ex/p3/14-a-tree-not-a-text/`,
`ex/p3/14-the-pool-and-the-admin-rows/`.*

## The way in is rewritten; the way out is forwarded, but for one case

The two directions are not symmetric, and the asymmetry is deliberate.

Row filtering needs no output path. The rewritten statement selects only the
rows the subject may reach, so whatever the node returns is already the
answer; the proxy forwards it. A row the condition excluded never leaves the
node, and there is nothing to strip from a result afterwards.

Column encryption needs one. The node returns what it holds, and what it
holds is an envelope; a member of the column's group must receive the plain
value. So the proxy reads the result of a statement it planned, and changes
two kinds of message in it:

- **the description of the result's columns**, in which an encrypted column
  is given the type the client sees instead of `bytea`;
- **each data row**, in which a value packed for this statement is opened.

Every other message, and every result of a statement that names no encrypted
column, goes through unread. That is the whole of the output filter. There is
no masking of a plain column, no per-level projection of a column and no
partial value: a column a person may not read in the clear is either refused
before the statement is sent or returned closed. **Shipped** in `ytproxy`
0.3.x; the absence of masking is **shipped** in the sense that no source
offers it.

<figure>
<img src="/cap/img/p3-14-two-directions.svg" alt="a client, ytproxy and a node; on the way in the proxy parses the statement into a tree and prints it again, renaming functions, adding the row conditions and sealing a value of an encrypted column, and refuses a statement in a refused category before any node; on the way out it forwards the result unread except for a statement naming an encrypted column, whose description it gives the client's type and whose packed values it opens; the node stores, replicates and logs only envelopes and holds no key">
<figcaption><b>Figure 3.14.1.</b>
Two directions. The way in is a rewrite of the parse tree; the way out is
forwarded unread but for one case, an encrypted column's packs, so the plain
value and its key exist only in the proxy.
</figcaption>
</figure>

## The filter reaches what the statement names, and nothing else

A rewrite of the tree reaches every place in the tree where a covered table is
named. For row access chapter 11 listed them: a join, a subquery, a CTE, a
union, and a path that becomes an `EXISTS`. Column encryption reads the same
tree with two rules of its own.

- **An unqualified name is resolved along the session's search path**, as the
  node would resolve it, so the proxy decides which table a bare name means
  before it decides whether the table has an encrypted column.
- **`*` is expanded** from the columns the schema map records for the table,
  so a star that includes an encrypted column is a read of it. Where the map
  has no columns for the table, a star is refused rather than guessed.

What the tree does not name, the filter does not see: a view or a function
that reads a covered table. Chapter 11 gave the three answers for row access -
cover the view, keep the grants off the subject's role, or use row-level
security - and they are the documentation's own.

For an encrypted column the design makes a miss fail safe in both directions.
A name the proxy resolves to a plain table where the node has an encrypted one
cannot write a plain value, because the column's CHECK refuses anything that
is not an envelope (section 9), and cannot read one, because what comes back
is the envelope, closed. The search path and the star are **shipped**, as the
planner's own documentation states them, and so is the two-way fail-safe; the
planner's unit tests were not in a run read for this book.

*Example: `ex/p3/13-the-proxys-own-tests/`.*

## Failing closed is a list of refusals, and the list is the design

A rewrite of a statement into a safe one is possible only for shapes the
rewrite understands. The proxy does not try to prove an arbitrary statement
safe. It rewrites the shapes it knows, and refuses the categories it cannot
make safe. The list of categories is the security property, and it is stated
as categories, as the design states it.

For row access, under the enforcement setting, a statement is refused when
it:

- **could hide a read from the proxy**: a `DO` block, or a `CREATE` of a
  function, procedure, view, rule or trigger;
- **cannot be read**: a statement the parser does not parse that names a
  covered table, except one whose first word reads no table, such as `SHOW`,
  `SET`, `BEGIN` or `COMMIT`;
- **reads a covered table in a form the rewrite does not condition**: `TABLE
  t`, an `INSERT` from a query, a `COPY` of a covered table (a `COPY` of a
  `SELECT` is rewritten instead);
- **writes past the conditions**: an `INSERT` that updates on a conflict, an
  `UPDATE` that moves a row along its path, an `UPDATE` that sets the covered
  column to an id the subject may not update, an `INSERT` into a table whose
  value is read through a join, and an `INSERT` that does not name the covered
  column and every level column with values the subject may write;
- **has nobody to filter for**: a session with no subject, or one whose ids
  were dropped because `signon` could not be read, chapter 11's.

For an encrypted column, whatever the enforcement setting, a statement is
refused when it:

- **would compute on ciphertext**: a comparison other than `IS [NOT] NULL`, an
  `ORDER BY`, a `GROUP BY`, a function's argument, a subquery's or a CTE's
  select list;
- **moves values the proxy cannot see one by one**: `COPY`, a cursor, an
  SQL-level `PREPARE`, an `INSERT ... SELECT` into an encrypted column, an `ON
  CONFLICT DO UPDATE` of one;
- **would break a value's binding**: an `UPDATE` of the key of a table that has
  an encrypted column, or a write of the column's version column, which the
  proxy alone sets;
- **would change what its own names mean**: a search path set in the same
  statement text, or a `*` the schema map cannot expand;
- **names a column the map refused**, chapter 13's.

Each refusal of a category is the insufficient-privilege error, sent before
the statement reaches a node. Without the enforcement setting, the row-access
refusals do not apply: such a statement goes on as written, with whatever
conditions could be added. That is the setting's documented meaning, and it is
why a deployment that relies on the rewrite runs with it on. **Shipped** in
`ytproxy` 0.2.0 for row access and 0.3.x for the encrypted column. The
row-access refusals are **tested** in the proxy's unit tests, which the
nightly ran on 2026-12-04, all but the procedure and the rule, chapter 11's;
the exception for a first word that reads no table, and the ids dropped when
`signon` cannot be read, stay **shipped**. The encrypted column's refusals
are **shipped**: their unit tests are compiled only with the proxy's column
encryption feature, and no run of them was read.

*Examples: `ex/p3/11-the-proxys-rewrite/`, `ex/p3/14-a-tree-not-a-text/`,
`ex/p3/13-the-proxys-own-tests/`.*

<figure>
<img src="/cap/img/p3-14-refusal-categories.svg" alt="a statement has three outcomes - rewritten, passed because it reads nothing covered, or refused before any node with the insufficient-privilege error - beside two lists of refusal categories: five for row access under the enforcement setting and five for an encrypted column whatever the setting, over a band: the proxy does not prove a statement safe, it rewrites the shapes it knows and the list is the security property">
<figcaption><b>Figure 3.14.2.</b>
Failing closed. A statement on a covered table or an encrypted column is
rewritten, or refused for a category the rewrite cannot make safe; the
categories, not a proof of each statement, are the security property.
</figcaption>
</figure>

## The statements ytproxy answers itself and never passes on

Part of the input filter is not a rewrite: some statements are answered by
the proxy and never sent to a node, because sending them would put something
on the node that belongs to the proxy.

- **The session's level.** A `SET` of the level the session works at, by the
  security access level or by another named level, and its `RESET`, are
  answered by the proxy, as chapter 10 said. They are taken alone, as a simple
  query, between transactions; a level above the subject's own or above the
  token's top is refused.
- **The token.** The statement that enters a person's token, and the one that
  leaves it, are answered by the proxy too. The token never reaches a node.
- **Either one sent any other way** - in the extended protocol, or inside a
  batch with other statements - is refused and not sent. Sent on, a token
  would reach the node's log unentered, and a level would reach a node the
  session does not work at.
- **A change of role.** `SET ROLE`, `SET SESSION AUTHORIZATION` and a
  `set_config` of the role are refused for a person, for a token login and for
  every session in the row-level security mode: a role the session chose is
  not a role LABAC chose. In that mode the database's own lock refuses them as
  well, chapter 11's.
- **A held `BEGIN`.** A person's bare `BEGIN` and the `SET`s after it are held
  and answered by the proxy until a statement names a table, chapter 11's.
- **The column-encryption jobs.** A person's request for an apply, revert or
  rotate job is a `SELECT` of a function the proxy answers itself, and so is
  each batch the leader runs, chapter 13's. A batch sent by anyone but the
  job's login is refused.

**Shipped** in `ytproxy` 0.2.0 for the level and the token and 0.3.x for the
role and the jobs. **Tested** in the proxy's unit tests, in the nightly run of
2026-12-04: the level and token statements read as the proxy's own, alone;
in the row-level security mode, the level answered by the proxy and one above
the person's own refused; a token sent in the extended protocol refused and
sent to no node; and a change of role refused for a person in that mode. The
refusal of a level sent another way in the lsr mode, of a change of role for
a token login, and the jobs stay **shipped**, stated in the proxy's session
code.

*Examples: `ex/p3/14-a-role-the-session-keeps/`,
`ex/p3/10-the-proxys-levels/`, `ex/p3/11-the-proxys-entry/`.*

## Sealing on the way in: a literal, a Bind, and a key taken first

What is sealed is a value of `INSERT ... VALUES`, or of `SET col = ...` in an
`UPDATE` that names its row by its key. How it is sealed depends on how it
arrives.

- **A literal in a simple query** is sealed at once, and the envelope is
  written into the statement in its place.
- **A literal in a Parse** is turned into a parameter the proxy adds, so the
  prepared statement holds no value; the sealed value is put in at each Bind.
- **A client's parameter** is sealed at each Bind, for the row its key names.
  In the Parse its type is made `bytea`, the envelope's type. In the
  description of the parameters sent back to the client, the client sees the
  type it writes - `text`, `jsonb` - and none of the parameters the proxy
  added. The client sends a plain value in that type's form, and the node
  receives an envelope.

The row's key has to be known before the value is sealed, because it is part
of the envelope's binding (section 9). An `INSERT` that leaves its key to the
table has the key taken first: a uuid made by the proxy, or an integer from
the column's sequence, taken on a connection of the proxy's own as the
session's node user, who needs USAGE on the sequence. The key is written into
the statement, so the row is stored under the key its value was sealed for.

On the same write the proxy sets the row's version column to the key's name.
What may be sealed, and in which wire format, is chapter 13's: the text form
of every type but `bytea`, and binary only where a type's binary form is its
text's bytes. **Shipped** in `ytproxy` 0.3.x. Its unit tests - literals
sealed per row, a Parse sealed at its Bind, a Bind's parameters sealed for the
row its key parameter names, a key left to the table taken first - are
compiled only with the column encryption feature and were not in a run read.

*Example: `ex/p3/13-the-proxys-own-tests/`.*

## Opening on the way out: a pack that carries the statement's own tag

A read is rewritten too. A bare encrypted column of the outer select list, or
of `RETURNING`, is replaced by an expression the node evaluates into a pack,
named as the column. The pack holds, in order:

- a fixed marker that makes it a pack;
- the statement's tag, 16 bytes;
- the column's index in the statement;
- the length of the row's key and the key as PostgreSQL prints it;
- the stored envelope.

The tag is a random value made for this statement, its first byte zero. The
proxy keeps the plans of the statements a session has in flight - prepared
statements and portals by name, and the last simple queries sent - and on the
way out opens a pack only when its tag is one of them, at the column the plan
named. A field whose bytes look like a pack and are not one of this session's,
and a pack made for another statement, are not opened; they go out as they
came. A pack is found whether the node sends the field as hex text, as escaped
text or in binary.

The pack carries the row's key because the proxy does not hold the row. The
envelope's binding needs it, and the node already has it, so the node puts it
beside the envelope and the proxy checks the two together.

The result's description is changed with it: each encrypted field keeps its
table and column numbers and is given the type the client sees, so a client
that reads a `jsonb` column receives a `jsonb` field, in text or in its binary
form. The types a client sees always come from the node's own description,
changed field by field, never made up by the proxy.

A pack that is the session's and does not open - a changed byte, an envelope
moved from another row - is not passed on as noise: it is audited, alerted
and the session ends. **Shipped** in `ytproxy` 0.3.x. Its unit tests - a live
statement's packs opened in text and binary, a pack of no live statement left
as it is, a plain field left as it is, a moved envelope refused, a pack found
in each form and a look-alike not found, the description given the client's
type - were not in a run read, for the same reason.

*Example: `ex/p3/13-the-proxys-own-tests/`.*

## The envelope's AAD, and what the CHECK cannot prove

Chapter 13 gave the envelope's layout and what its AAD holds: a fixed domain
label, the column's full name, the key's name and the row's primary key as
PostgreSQL prints it, the parts of a composite key joined by a zero byte. For
the filter the binding has two consequences.

- **On the way in**, the proxy must know the column, the key and the row
  before it seals, which is why a key left to the table is taken first and why
  an `UPDATE` of a key is refused.
- **On the way out**, the pack hands the proxy the row's key and the column's
  index, and the plan names the column; an envelope opens only if all three
  are the ones it was sealed for. So a value moved to another row or column
  inside the database, by anyone, does not open there.

The key's name in the envelope says which of the column's keys opens it, the
current one or the previous one while a rotation runs; it is a store secret's
name, never the key.

The database's own guard is weaker by design. Schema Guard puts a CHECK on an
encrypted column that refuses anything but `NULL` or an envelope's shape: the
marker, a key name of at least one byte, and room for the name, the nonce and
the tag. It proves a shape, not authenticity, and the code that makes it says
so: authenticity is the AEAD's, in the proxy. What the CHECK gives is that a
miss fails closed: a plain value written past the proxy, by another client, a
function or a node's own session, is refused by the database. An envelope
copied from another row passes the CHECK and fails at the proxy when it is
read. **Shipped** in Schema Guard 2.6.1 for the CHECK, whose SQL is **tested**
in the crate's unit tests, in the nightly run of 2026-12-04; the AAD
**shipped** in the proxy, chapter 13's, its unit tests not in a run read; the
division of labour between the two is **derived** from both.

*Examples: `ex/p3/13-the-column-in-the-schema/`,
`ex/p3/13-the-proxys-own-tests/`.*

## What the column can no longer do - in the database, and in the cluster

Chapter 13 listed what an encrypted column gives up. Each loss has a refusal
of section 5 behind it, and the pairing is the point: the proxy refuses
exactly what PostgreSQL could no longer answer correctly on ciphertext.

| what PostgreSQL loses | what the proxy refuses |
|---|---|
| comparison, `LIKE`, equality | a comparison other than `IS [NOT] NULL` |
| sort and grouping | `ORDER BY`, `GROUP BY` |
| an index, a B-tree or GIN, and JSON operators | the column as a function's argument |
| a value computed in SQL | a subquery's or a CTE's select list |
| a set of values moved in bulk | `COPY`, a cursor, `INSERT ... SELECT` into the column |
| an upsert that writes the column | `ON CONFLICT DO UPDATE` of the column |

A refused statement fails loudly. The alternative - letting the node compare
envelopes - would return an answer, and a wrong one: two seals of one value
differ, so an equality would find nothing and a sort would order noise.

The cluster loses two things beyond PostgreSQL's list, both stated in the
design. A document table's merge of a JSON value path by path cannot reach
inside an envelope, so an encrypted JSON value merges whole. And the same
value written on two nodes is two ciphertexts under two random nonces, so the
cluster sees a difference where the plain copies would have agreed. Neither
is refused: both are the cost of the column, paid in Part 4's merge.
**Asserted** by the design and **derived** from a random-nonce cipher; the
refusals **shipped** in `ytproxy` 0.3.x, their unit tests not in a run read.

## A refusal is three texts: the client's, the log's and the audit's

A filter that refuses also decides what the refusal tells, and to whom. Each
reader gets a different text.

- **The client** gets an error with the insufficient-privilege code and a
  reason it can act on: for an encrypted column, the column, the groups that
  open it and the level it needed, chapter 13's; for a level or a token, that
  the statement must be sent alone, as a simple query, between transactions.
  A token that does not hold is refused as the authorisation failure it is.
- **The log** gets the record: who, which column, which rows, and why. A
  column the map refused is said there once, when the map is built.
- **The audit** gets who, which column and which rows, never a value. Each
  decrypt, encrypt, label update, job request and refusal is written to the
  cluster's append-only, synced audit table of the statement's database, and a
  refusal and a value that does not open to the cluster's alert table as well.

What a refusal must not tell is part of the same design. A person's token is
taken as a login's password only under one configured login name, so asking
the question reveals nothing about which other names are users; an unknown
user is asked what a known one is asked, and fails the way a wrong password
does. And the proxy's admin endpoint, which answers PgBouncer's `SHOW`
commands as data from the proxy's own state, leaves the names of users,
databases and applications and the clients' addresses out of its rows unless
a setting asks for them. **Shipped** in `ytproxy` 0.3.x for the audit and the
alert, and in the proxy's login and admin code for the rest. **Tested** in the
proxy's unit tests, in the nightly run of 2026-12-04: a token that does not
hold refused, a token under another name refused as a wrong password, an
unknown user asked the question a known one is asked, and the admin rows
without the names and the clients' addresses. Reading the audit table back is
chapter 18's; the alerts are chapter 17's.

*Examples: `ex/p3/14-a-role-the-session-keeps/`,
`ex/p3/10-the-proxys-levels/`, `ex/p3/14-the-pool-and-the-admin-rows/`.*

<figure>
<img src="/cap/img/p3-14-three-texts.svg" alt="one refusal told three ways - the client gets the insufficient-privilege error with a reason it can act on, the log gets who, which column, which rows and why, the audit gets who, which column and which rows and never a value, with the alert table for a refusal and a value that will not open - over what a refusal must not tell: a token taken as a password under one login name only, an unknown user asked as a known one is, and the admin rows without names and addresses">
<figcaption><b>Figure 3.14.3.</b>
Three texts. The client is told what it can act on, the log why, and the
audit who and where but never a value; and nothing in a refusal or a login
tells which names are users.
</figcaption>
</figure>

## Keys live in the session, not in the pool

A pooling proxy shares backends between client sessions; that is its job.
A filter that holds keys must not let a key follow a backend from one person
to another, so the keys and the backends are kept apart.

- **A backend never holds a key.** Sealing and opening happen in the proxy,
  so no key, and no plain value of an encrypted column, is ever on a pooled
  connection.
- **A key belongs to the client session** that opened it, for a configured
  time and no longer than to the session's next idle point - the moment it
  holds no backend and owes nothing - and is zeroed when it goes. Keeping it
  out of swap and core dumps is the service unit's, chapter 13's.
- **Each seal reserves its use.** A key's encryptions are counted across the
  cluster in blocks, with a warning past 2^31 and no sealing near 2^32,
  chapter 13's; what is done at that point is chapter 15's.

The pool's own rules close what remains. A statement that leaves state on its
backend - a `DO`, a `CALL`, a function not on the proxy's list of pure ones, a
`set_config` with a computed argument - marks the backend, and another session
that takes it gets it reset with `DISCARD ALL` first. A statement planned under
one map of the encrypted columns is checked again at its Bind when the map has
changed: it stands while its columns are the same, and is refused otherwise,
to be prepared again under the map of now. The same holds for row access: a
statement prepared before the subject's ids, level or token changed is
rewritten again at its next Bind. **Shipped** in `ytproxy` 0.2.0 for the
pool's rules and 0.3.x for the keys and the re-plan, as the proxy's
documentation and session code state. The pool's rules are **tested** in the
proxy's unit tests, in the nightly run of 2026-12-04: a `DO`, a `CALL`, a
function that leaves a setting and a session-wide `set_config` reach no other
client, and a function listed as pure marks nothing. The keys and the
re-plan have no test in a run read.

*Example: `ex/p3/14-the-pool-and-the-admin-rows/`.*

## Status: built, tested in part, absent from the end-to-end check

The status, by part:

- **Shipped and tested in the proxy.** The row rewrite and its refusals, the
  row-level security entry, the statements the session answers itself and
  the pool's rules, in the proxy's unit tests, which the nightly ran on
  2026-12-04 with its default features, chapter 11's.
- **Asserted end to end.** The public LABAC environment of chapters 09 to 12
  runs every person against every table in both modes and expects the same
  rows; no run of it is recorded, chapter 11's.
- **Shipped, its tests not in a run read.** The input and output paths of
  column encryption, in `ytproxy` 0.3.0, carried by the published 0.3.1: the
  plan of reads, writes and refusals, the sealing at a Bind, the pack and its
  opening, the envelope and the map. The proxy's unit tests of them are
  compiled only with its column encryption feature; the nightly builds its
  default features, and no other run of them was read.
- **Shipped and tested in Schema Guard.** The envelope CHECK, in 2.6.1,
  chapter 12's.
- **Not in the end-to-end check.** The public LABAC environment builds on
  `signon` 1.1 and Schema Guard 2.5, and no script in it seals a column or
  reads one back. The cluster's side of the column encryption is covered as
  chapter 13 said.
- **Shipped in `signon` 1.2.0.** The groups that name an encrypted column and
  the encryption level, in the release published on crates.io on 2026-11-29;
  the proxy's paths run on the published 1.2.0.

## A statement a language model writes is filtered like a person's

Because the filter works on the parse tree of whatever arrives, it does not care
who typed the statement. A query a person writes by hand in `psql`, one a report
tool builds, and an application's prepared statement are rewritten by the same
rule with the same predicate, and refused by the same list. Nothing about the
filter assumes a known set of queries, which is what lets it take an ad-hoc
query at all.

The cluster's LLM paths - a model writing statements over the cluster's tables
for ClickHouse and DataFusion - are designed to rely on exactly that. The
model's statement runs as the subject who asked: the same LABAC predicate is
added to what it reads, and its tables are limited to the ones the subject
reaches. A model is then one more client of the rewrite, not a new trust
boundary, and what it can read is what the person could have typed. That
guardrail is **design**, described in `signon`'s architecture and not built; the
rewrite it rests on is the shipped one this chapter describes.

<figure>
<img src="/cap/img/p3-14-any-statement.svg" alt="a person in psql, a report tool, an application's prepared statement and, dashed and marked design, a language model writing over ClickHouse and DataFusion, all going into the same rewrite of the parse tree - the same rule, the same LABAC predicate for the asking subject, the same refusal list - and getting back only what the subject may read, over a band: a model is one more client of the rewrite, not a new trust boundary">
<figcaption><b>Figure 3.14.4.</b>
Any statement. The rewrite does not ask who typed a statement, so an ad-hoc
query, a tool's and an application's go through one rule; a model's
statement is designed to be one more of them, and that path is not built.
</figcaption>
</figure>

## Where the argument fails

**Nothing is measured.** The proxy parses every statement and prints it
again, plans every statement on an encrypted column, and seals and opens per
value. No source gives what any of that costs, per statement, per row or per
column, and the suite's benchmarks do not measure the proxy. The chapter
makes no performance claim.

**No compatibility survey.** The refusals of section 5 include shapes an
ORM emits by default: `ORDER BY`, cursors, `COPY`. No source says how much
of a real application's SQL passes the filter on an encrypted column, so the
chapter can state the categories but cannot price adoption.

**No protocol trace.** The paths are described message by message, but no
source shows one statement's messages before and after the rewrite.

**What the node logs after a rewrite is not shown.** The chapter can say the
node never receives a plain value; no source shows what a rewritten statement
looks like in the node's statement log or statistics.

**The parts are tested apart.** Row access is tested in the proxy's unit tests
and only asserted end to end; the column's paths have unit tests no run read
compiled; and the groups they read are `signon` 1.2.0's, whose LABAC tests no
run read compiled.

## What follows

Chapter 15 takes the key name an envelope carries and the use count this
chapter stops at, and turns them into rotation, revocation and the recovery
key. Chapter 17 has the alerts a refusal raises. Chapter 18 reads back the
audit rows this chapter writes. Chapter 19 is the LABAC environment in full,
and says which of this chapter's mechanisms it does not exercise.

## Examples

Two are **verified**: the proxy's unit tests of a change of role, a token sent
the wrong way and an unknown user, and of the rewrite by a query and a Parse,
the pool's resets and the admin rows, as the nightly's `deps` run of
2026-12-04 logged them, trimmed where marked. One is **simulated**: a program
run on the machine this book was written on, and its real output. `ex/README.md`
defines the classes.

- `ex/p3/14-a-role-the-session-keeps/` - the proxy's tests that a change of
  role is told in each of its forms and refused for a person in the
  row-level security mode, that a token's statement sent in the extended
  protocol is refused and reaches no node, and that an unknown user is asked
  the question a known one is asked. It marks that the token login's case
  and a level sent another way in the lsr mode are not in the run.
- `ex/p3/14-the-pool-and-the-admin-rows/` - the proxy's tests that a simple
  query and a Parse reach the node with the function renames applied, that a
  `DO`, a `CALL`, a function that leaves a setting and a session-wide
  `set_config` mark the backend and reach no other client, that a function
  listed as pure marks nothing, and that the admin rows lose the names and
  the clients' addresses. It marks that no key and no row condition is in
  these tests.
- `ex/p3/14-a-tree-not-a-text/` - a model with its own names and a grammar of
  its own: a row condition added to the tree keeps the statement's `OR`
  whole where appended text does not, a table's name inside a string is a
  value, and sample statements sorted into the refusal categories, as
  categories. It marks that it does not run the proxy or its parser.

The rest of this chapter's evidence is in the examples of chapters 10, 11 and
13, which it does not repeat: the rewrite of rows and its refusals in
`ex/p3/11-the-proxys-rewrite/`, the level and token statements in
`ex/p3/10-the-proxys-levels/`, the row-level security entry in
`ex/p3/11-the-proxys-entry/`, the fixture's both-modes queries, with no
recorded run, in `ex/p3/11-both-modes/`, the column's storage in
`ex/p3/13-the-column-in-the-schema/`, and the proxy's column encryption tests,
not in a run read, in `ex/p3/13-the-proxys-own-tests/`. The section on a
statement a language model writes is **design**, and has no example.

## Sources

Public, quotable with attribution:

- `ytproxy/README.md` (MIT), sections Session state, Rewriting the SQL (its
  security part and the lsr rewrite) and Column encryption.
- `ytproxy`'s source documentation (MIT): the module notes of the rewrite and
  of the column encryption's plan, wire, envelope and plain-form modules; the
  session's handling of the level, the token and a change of role; the login's
  handling of a token; the admin endpoint's rows.
- `ytproxy`'s unit tests (MIT) for the plan, the wire, the envelope and the
  plain forms.
- `ytproxy/Cargo.toml`: the parser and its version.
- `schema_guard`'s table code (MIT): the encrypted column's CHECK.
- the public LABAC environment in `yt-cluster-lite/tests` (PolyForm
  Noncommercial), its README: both modes give the same rows.

Release notes: `ytproxy/release-notes/0.3.0.md` (not published) and
`0.3.1.md` (0.3.0's proxy); `schema_guard/release-notes/2.6.0.md` and
`2.6.1.md`.

Internal design documents, read for mechanism and not reproduced:
`yt-cluster/secrets.md`, sections on encryption in `ytproxy` and the
transparent column encryption subproject; the leader's side of the jobs in
`ytserv`.

<!-- nav -->
*[&larr; 3.13 Column encryption](13-column-encryption.md) &middot; [up: Part 3](00-part.md) &middot; [3.15 Key rotation, revocation, recovery &rarr;](15-key-rotation-revocation-recovery.md)*
<!-- /nav -->
