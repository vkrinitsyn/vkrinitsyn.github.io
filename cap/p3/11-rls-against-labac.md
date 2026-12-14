---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "11"
order: 311
title: "RLS against LABAC"
permalink: /cap/3/11-rls-against-labac/
---

# 11. RLS against LABAC

> Chapters 09 and 10 end at a decision: a subject, a level on a resource, the
> ids a person may act on. This chapter is where that decision is enforced, and
> it can be enforced in three places: in the application that asks `signon`, in
> PostgreSQL by row-level security policies that Schema Guard generates, or in
> `ytproxy` by a rewrite of the statement before a node sees it. The title reads
> as a contest, and it is not one: row-level security here is one of LABAC's own
> deploy modes, generated from the same declarations and fed from the same
> evaluator as the rewrite. What differs between the three places is who calls
> the evaluator, who has to be trusted, and what each one cannot see. The
> rewrite and the policies ship, and each is tested in its own unit tests; a
> public fixture runs both end to end and has no recorded run, so what it
> shows is **asserted**; the cluster extension's session lock that enters a
> connection for a person
> ships in YT Cluster 1.21.7 and is tested in the cluster's integration suite;
> the `signon` release that goes with it, 1.2.0, is published on crates.io, and
> what is only in it is **shipped**. Nothing in it is measured. Row-level
> security is PostgreSQL's own mechanism, kept and fed from one declaration; the
> rewrite extends it to the ad-hoc query, which a fixed set of application
> queries never covers. The reader should finish able to say, for a deployment,
> which place enforces a row, what a login that does not come through that place
> sees, and what each place refuses rather than passes.

## Enforcement is a deploy-time choice, not a property of LABAC

Nothing in the model of chapter 09 says where a row is filtered. A table
declares where its department and its levels are - chapter 12's subject - and
the declaration is the same whichever place enforces it. The choice is made
when the schema is deployed and when the proxy is configured.

- **Schema Guard's deploy** takes one mode for every table of the deploy. Off
  is the default, and ignores the declarations: nothing is installed,
  registered or changed. The rewrite mode registers the tables for `ytproxy`
  and makes no policy. The row-level security mode enables and forces
  row-level security on every declared table and makes a policy per action. A
  mode read from text that is neither of the two words is off.
- **`ytproxy`** has two modes for its row-access section: the rewrite, the
  default when the section is there, and row-level security. Without the
  section, the proxy filters nothing.

So a declared table enforces nothing until a deploy says so, and a table does
not say its own mode. A deploy under the rewrite mode also takes off the
policies an earlier deploy made, so the two SQL-side places are not stacked
on one table. The third place, the application, needs no deploy at all: it is
a library call. **Shipped** in Schema Guard 2.5.0 and `ytproxy` 0.2.0; how the
mode sits beside the declaration is chapter 12's. Schema Guard's side - off by
default, any other text off, the rewrite mode with no policy, the policies of
an earlier deploy taken off - is **tested** in its unit tests in the nightly.

*Example: `ex/p3/11-the-policies-text/`.*

## The decision is one Rust function; the three places differ in who calls it

Chapter 09 took the evaluator apart: the highest matching entry on a resource
or shared down from a parent, 0 denies, the ceiling caps, and an answer that
names the entry it came from. Three answers are built on it, and the three
places are three consumers of them.

| answer | what it is | who uses it |
|---|---|---|
| may this subject do this action on this resource | a yes or no, with the reason | the application |
| the ids of a kind the subject may act on | a list | the proxy's rewrite, and the claims a row-level security connection is entered with |
| a SQL condition over those ids | a fragment with its parameters | made for the proxy |

That is why the modes can agree. The ids a policy compares a row's column with
and the ids the rewrite writes into a statement come from the same function in
the same crate, built from the same subject at the same version. Neither the
policies nor the proxy decide anything of their own about a department or a
level: they compare a row with what `signon` said.

The level half needs no list. The comparison of chapter 09 - the person's
level of a name at least 1, and the row's level, an empty one read as 0, no
higher - is written the same way by the policies and by the rewrite. The
evaluator is **shipped** in `signon` 1.1.0, and its crate tests are not in a
run read, as chapter 09 has it. The level comparison as the policies and the
rewrite write it is **tested** in their own unit tests in the nightly.

*Examples: `ex/p3/11-three-places/`, `ex/p3/11-the-policies-text/`,
`ex/p3/11-the-proxys-rewrite/`.*

<figure>
<img src="/cap/img/p3-11-three-places.svg" alt="signon's evaluator above three columns - the application, row-level security, the rewrite - each with who calls the evaluator, who enforces, what is deployed and what a login that does not come through it sees, over a band saying both SQL-side places compare a row with what signon said">
<figcaption><b>Figure 3.11.1.</b>
One decision, three places. The application asks per question and filters no
row; under row-level security the proxy enters the claims and PostgreSQL's
policies filter; under the rewrite the proxy writes the ids into the
statement. What a login that does not come through the place sees is a
property of where the place sits.
</figcaption>
</figure>

## Place one: the application asks, and nothing in the database changes

The first place is the one that needs nothing deployed: a program that embeds
`signon` loads the access-control entries and asks the evaluator before it
acts. The documented consumer is an etcd server, which counts the approvals of
a queue's messages by asking whether each approver may approve on chapter 09's
second scale. The key-range decision of chapter 10 has the same shape - a pure
function over grants, asked per request - though it is the role half and not
LABAC.

What this place gives is precision about objects. A question is about one
resource and one action, the answer carries its reason, and nothing about the
database's schema, roles or plans changes. It is the right place for a
decision that is not a row: whether a person may approve, request a job, or
see a page.

What it gives up is everything below the call.

- **It filters no rows.** The evaluator answers a question; it does not stand
  between a statement and a table. An application that reads rows and wants
  them filtered has to ask for the ids and write the condition itself.
- **Every call site must ask.** A path through the application that forgets
  to ask is not refused by anything.
- **A login that reaches the database another way** sees what its grants
  allow. The decision lives in the application's process.

The sources show no application filtering its own rows this way; every row
filter in them is one of the two places that follow. So the first place, as
built, enforces decisions about objects, and the row-level claim of the
chapter's contract belongs to the other two. The approval feature of `etcds`
inside YT is **design**, as chapter 10 said.

*Example: `ex/p3/11-three-places/`.*

## Place two: policies in SQL, and what Schema Guard installs to make them work

The second place is PostgreSQL's own row-level security, and its policies are
a deployed artifact, not hand-written. Under the row-level security mode,
Schema Guard installs a small SQL part once and then makes the policies of
every declared table.

- **The SQL part** is a schema of functions a policy calls: the ids a
  connection may use for an attribute and an action, the connection's level
  of a name, and whether it holds an action on every resource of an attribute
  (chapter 09's entry on `*`). Beside them is a registry of the declared
  tables, their paths and their attributes, which the rest of the cluster
  reads.
- **The policies.** Row-level security is enabled and forced on the table,
  and one policy is made per action. A row is
  reached when the value at the end of its path is one of the connection's
  ids for that attribute and action. A path through other tables is an
  `EXISTS` over its joins, whose keys come from the catalog at deploy time;
  nothing of them is stored.
- **Levels** are ANDed into the same policies: the level comparison on the
  row's own column, or inside the `EXISTS` of the join that reaches it.
- **Every resource.** A connection that holds the action on every resource of
  the attribute is not asked the department at all, and only the levels are
  compared.

The functions read only what the connection was entered with, and nothing else
in the session. How a connection is entered is section 6. Schema Guard 2.6
makes the SQL part read the claims the cluster extension's session lock holds,
with no key in it, and the published 2.6.1 carries that.

**Shipped** in Schema Guard 2.5.0, and in 2.6.1 for the SQL part that reads
the locked claims. The 2.5.0 release notes record 219 tests passing, 15 of
them on a real PostgreSQL server and 9 of those on the row-level security
policies. The policies' text - enabled and forced, a policy per action, a path
as an `EXISTS` with its keys from the catalog and nothing stored, the levels,
the every-resource entry - and the SQL part reading the locked claims with no
key are **tested** in Schema Guard's unit tests in the nightly, which build
the SQL and apply nothing.

*Example: `ex/p3/11-the-policies-text/`.*

## Place three: ytproxy rewrites the parse tree, never the text

The third place is the proxy every client already connects through. Under the
rewrite mode the database holds no policy, and `ytproxy` changes each
statement before any node sees it. It works on its SQL parser's tree, so a
table name inside a string or a comment is left alone, and a simple query and
a prepared one are rewritten alike. Chapter 14 takes the rewrite as a
mechanism; here is what it adds for row access.

- **A covered read** - in a join, a subquery, a CTE or a union - gets a
  condition that the row's column is one of the subject's values of the
  table's attribute for the statement's action. An `UPDATE` and a `DELETE`
  get theirs.
- **A path** becomes an `EXISTS` over its joins, the join keys taken from the
  schema map `ytserv` keeps in etcd. A hop whose key the map does not have
  reaches no row, and is said once in the log; nothing is guessed.
- **A level** adds a comparison of the row's level, an empty one read as 0,
  against the session's level, on every statement on the table; through a
  join, inside the `EXISTS`, so a row whose path reaches nothing is reached by
  nobody.
- **A soft delete** is an `UPDATE` of the table's declared column, and needs
  the soft-delete ids; so does an update of a row the column already marks.
- **Writes.** With enforcement on, an `INSERT` must name the covered column
  with values the subject may insert, and every level column with a whole
  number no higher than the subject's level.

The values come from `signon`'s entries and the person's own, read again on a
refresh interval. A statement prepared under one token, one level or one set
of ids is rewritten again when it runs under another. And the rewrite fails
closed on its own inputs: when `signon` cannot be read for three rounds,
every subject's ids are dropped, and with enforcement on nothing on a covered
table passes until they are read again.

**Shipped** in `ytproxy` 0.2.0, whose release notes record 492 unit tests
passing with the feature. The conditions, the paths, the levels, the soft
delete and the checks on writes are **tested** in the proxy's unit tests in
the nightly, on the rewriter with stand-in ids and keys; the re-read from
`signon` and the three rounds are not in them, and stay **shipped**.

*Example: `ex/p3/11-the-proxys-rewrite/`.*

## What rls means here: ytproxy switches the role, the extension locks it

The row-level security mode is not PostgreSQL alone. The policies of section 4
read what a connection was entered with, and something has to enter it for
the right person on a pooled connection. That is the proxy's job, and the
cluster extension's.

Every connection the proxy holds in this mode is its own login. When a session
takes one, the proxy enters it for that session's person or service account
with one call to the YT extension's session lock. The call takes two things:
the PostgreSQL role the person runs as, which it sets as `SET ROLE` would; and
the person's claims - the ids per attribute and action, the every-resource
flags and the levels - which the policies read. Both stay locked until the
proxy leaves with the one-time code the entering call returned to it, before
the connection is reset for someone else.

Four properties follow from the shape.

- **Pooling survives.** The connection is the proxy's, so it is reused across
  people; what changes per checkout is the role and the claims, entered again
  each time, at the session's level.
- **The code is one-time.** It is returned to the proxy alone, and a code seen
  afterwards in a log is already spent.
- **The login must be able to enter.** It is a member, with `SET`, of every
  role it enters, and it is granted the entering function, which is revoked
  from `PUBLIC`.
- **The role is the person's.** The role comes from the mapping rules of
  chapter 10: for each transaction, the first of the person's group roles that
  is granted what the transaction's first statement touches. It is fixed for
  the transaction, and section 11 has what that costs.

**Shipped**: the lock is in YT Cluster 1.21.7, published 2026-11-28, and the
proxy's entry in `ytproxy` 0.3.0, carried by the published 0.3.1. What makes
the claims on `signon`'s side is in `signon` 1.2.0, published on crates.io on
2026-11-29. The proxy's side - its own login, the entering
call before the person's statement, at the session's level at every checkout,
for the role the tables chose - is **tested** in its unit tests against
stand-in nodes.

*Examples: `ex/p3/11-the-session-lock/`, `ex/p3/11-the-proxys-entry/`.*

## Why the switch is locked, and what the lock refuses

A role set by `SET ROLE` belongs to the session that set it, and the session
can reset it. The lock is what turns the switch into a boundary: the database
itself holds the entered session to its role and its claims until the proxy
leaves, and the statements it refuses are exactly the ones that would reset
them.

The 1.21.7 release notes state what holds while a connection is entered.

- `SET ROLE`, `RESET ROLE`, `SET SESSION AUTHORIZATION`, `RESET ALL` and
  `DISCARD` are refused.
- A role changed any other way ends the session at its next statement.
- The claims the policies read are written by the entering function only.

The cluster's integration suite tests the lock on a node: entered, the role is
the person's and the claims are set; `SET ROLE`, `RESET ROLE`, `RESET ALL` and
`DISCARD` are refused and a write of the claims is refused, the role
unchanged; a role changed any other way ends the session, and nothing runs
after it; left with the right code, the connection is the proxy's login again
with no claims; a wrong code ends the session; unentered, nobody writes the
claims; a role not granted the function cannot call it; and the entering call
is refused inside a transaction block. **Shipped** in 1.21.7 and **tested** in
the cluster's integration suite. The refusal of `SET SESSION AUTHORIZATION` is
stated in the release notes and not tried by the suite, and is **shipped**.

*Example: `ex/p3/11-the-session-lock/`.*

<figure>
<img src="/cap/img/p3-11-session-lock.svg" alt="four stages of one pooled connection - a checkout as the proxy's login, the entering call with a person's role and claims returning a one-time code, the entered session with what holds and what is refused, and the leave with the code - each with the integration suite's cases">
<figcaption><b>Figure 3.11.2.</b>
The session lock, from checkout to leave: the proxy's own login is entered
for one person's role and claims, the statements that would reset them are
refused until the proxy leaves with its one-time code, and a wrong code ends
the session.
</figcaption>
</figure>

## No key in the database: nothing on the rls path is signed

Because the database is told who the session is by a lock only the proxy's
login can take, nothing on the row-level security path needs a signature.
There is no token in the database and no key there to check one with.

- **The database holds no key.** The SQL part reads the locked claims, and
  YT Cluster 1.21.7 keeps no LABAC key in any database.
- **The token stays at the proxy.** A person's token of chapter 10 reaches
  the proxy, which checks it and enters its claims. The token never reaches a
  node.
- **The proxy checks, it does not sign.** `ytproxy` 0.3.0 reads no key from a
  database, and its token setting holds `signon`'s public key once `signon`
  signs tokens with ES256. That signing is in `signon` 1.2.0, and is
  **shipped**, as chapter 10 said.

The principle is the one the cluster's 1.21.7 release states for all its
secrets: no secret stored in a database unencrypted. Here the stronger form
holds: no secret on this path is in a database at all. The claims are entered
as a SQL value, and they are not a secret: they are what a person may reach,
not something that lets anyone become that person. **Shipped** on the cluster's
side in 1.21.7, Schema Guard 2.6.1 and `ytproxy` 0.3.x, and on `signon`'s in
1.2.0.

## Where a value shows in PostgreSQL

The reason the token and any key stay out of SQL is that a value sent to
PostgreSQL can show in more places than the statement's text. The design's
own list has seven.

| place | what it keeps |
|---|---|
| statement logging | the text, and bind parameters unless their logged length is set to 0 |
| the error-statement log | the whole text of a statement that fails |
| statement statistics | a utility statement such as `SET` with its text |
| the activity view | the running statement's text |
| explain and audit extensions | the text, and parameters when set to |
| a custom setting | the value, read back by the session itself with `SHOW` or `current_setting` |
| an error message | a value used in SQL, in a failed cast or a unique key's detail |

So a `SET` with a secret value fails the rule, a bind parameter holds only
while every log setting is pinned for the session, and a custom setting is
readable by the client it was set for. The row-level security path meets the
rule by putting no secret in SQL: the claims it enters are not one, and the
one-time code that leaves is spent by the time a log could show it. The list
is the
design's reading of PostgreSQL, **asserted**; this book did not check each
row against PostgreSQL's documentation for this chapter.

## What the lsr rewrite cannot see

The rewrite reads the statement. What the statement does not name, the
rewrite does not see: a view, or a function, that reads a covered table. The
documentation gives three answers.

1. **Cover the view itself**, with an entry of its own; a pattern covers a
   table's partitions and children.
2. **Keep grants off the subject's role**: existing functions and direct
   grants on children kept from it.
3. **Use the row-level security mode**, where the policies are on the table
   and apply whatever reads it.

With enforcement on, the proxy also refuses what would hide a read from it or
what it cannot make safe: a `DO` block, a `CREATE` of a function, procedure,
view, rule or trigger, a statement it cannot parse that names a covered table,
`TABLE t`, an `INSERT` that updates on a conflict, a `COPY` of a covered table,
an `INSERT` from a query, and a session with no subject. Each is a permission
error. Without enforcement, such a statement goes on as written, with whatever
conditions could be added. The list as a whole, and why refusal is the design,
is chapter 14's.

Under this mode the database holds no policy, so the proxy is the only filter.
A login that reaches PostgreSQL without passing the proxy reads what its
grants allow. That is the property of the place, not a defect of the rewrite,
and it is why the grants of section 11's roles matter in this mode too.
**Shipped** in `ytproxy` 0.2.0, which names the view and the function as its
known gap; the direct-login consequence is **derived**. The refusals are
**tested** in the proxy's unit tests in the nightly, all but those of a
procedure and a rule.

*Examples: `ex/p3/11-the-proxys-rewrite/`, `ex/p3/11-three-places/`.*

## What rls cannot do: a path back to its own table, and a role for every group

The row-level security mode has limits of its own, mirror images of the
rewrite's.

**A path that comes back to its own table.** A tree - a table whose path runs
through its own parent rows - or two tables whose paths read each other would
make a policy that reads its own table, and the policy would recurse. Schema
Guard refuses such a path under the row-level security mode at deploy, and
such a schema deploys under the rewrite mode, which takes it: the rewrite
conditions a tree's own path once and stops. What the deploy refuses, and
why, is chapter 12's.

**A real role for every group.** The policies compare a row with claims, and
the claims are entered for a role. A person's statements run on a node as one
of the PostgreSQL group roles `signon`'s rules gave them, so each IdP group
that should reach rows maps, through a rule, to a group role that exists in
the database. Four consequences follow, stated in the proxy's documentation.

- **One role per transaction.** The role is chosen by the tables the
  transaction's first statement touches: the first of the person's roles, in
  rule order, that is granted them. A statement that names no table the schema
  map knows runs as the first role.
- **Fixed until the end.** A later statement that role may not use is refused
  with a permission error, and the transaction with it.
- **A bare `BEGIN` is held.** A person with more than one role who opens a
  transaction with `BEGIN` and some `SET`s is answered by the proxy until the
  first statement that names a table; the held statements go to the node first,
  under the role it chose.
- **Every role is configured.** Each role needs its own login entry in the
  proxy's configuration, and in this mode the proxy's own login must be a
  member of every role it enters.

The role per transaction is the proxy's in both modes; what this mode adds is
that the database enforces with it. **Shipped** in Schema Guard 2.5.0 and
`ytproxy` 0.2.0. Schema Guard's finding of a path back to its own table,
directly or through another table, the rewrite's single condition on a tree,
and the proxy's choice of the role - the first granted every table, fixed, a
bare `BEGIN` held - are **tested** in their unit tests in the nightly; the
refusal at deploy itself is **shipped**.

*Examples: `ex/p3/11-the-policies-text/`, `ex/p3/11-the-proxys-rewrite/`,
`ex/p3/11-the-proxys-entry/`, `ex/p3/11-three-places/`.*

<figure>
<img src="/cap/img/p3-11-mirror-limits.svg" alt="the rewrite and row-level security side by side, row by row - what each reads, a view over a covered table, a path back to its own table, roles, a refusal inside a transaction, a login that does not come through the proxy - each limit of one taken by the other">
<figcaption><b>Figure 3.11.3.</b>
Mirror images. The rewrite cannot see a view the statement does not name, and
takes a tree; row-level security filters the view, and refuses the tree. A
login that does not come through the proxy reads its grants under the
rewrite, and nothing under forced policies with no claims entered.
</figcaption>
</figure>

## A hidden parent denies in both modes, and both return the same rows

The two SQL-side places are built differently, and one case shows it best. A
task belongs to a project, and the project carries a level the task does not
declare. A task of a project above the person's level must stay hidden, though
the task's own table says nothing about levels.

- **Under row-level security**, PostgreSQL does it: a table's policies apply to
  a policy that reads that table, so the task's policy, reading the project,
  sees only the projects the person may read.
- **Under the rewrite**, the proxy does it: each covered table on a path adds
  its own select conditions and levels inside the path's `EXISTS`, and so do
  the tables its own paths go through.

In both, a subject with the action on every resource of the attribute is
asked no department along the path, but the path is still read: a task of a
project above that subject's level stays hidden. Chapter 12 owns the
declaration side of this rule.

The public fixture of chapters 09 and 10 runs every person against every
table in both modes and expects the same rows. They answer differently in one
place only: a statement refused inside an open transaction is an error from
the database under row-level security, and the session goes on; under the
rewrite it is the proxy's own refusal, which ends the session. The error code
is the same insufficient-privilege code in both. An application that retries
inside a transaction sees that difference, and nothing else.

The fixture builds on `signon` 1.1 and Schema Guard 2.5. The session lock of
section 6 is exercised by the cluster's integration suite, not by the fixture.
The fixture is run by hand and no run of it is recorded, so the same rows and
the one divergence are **asserted**; the divergence is also stated in
`ytproxy` 0.2.0's release notes, **shipped**. The rewrite's half of the hidden
parent, and the path still read for a subject of every department, are
**tested** in the proxy's unit tests, and the policies' path in Schema
Guard's.

*Examples: `ex/p3/11-both-modes/`, `ex/p3/11-the-proxys-rewrite/`,
`ex/p3/11-the-policies-text/`, `ex/p3/11-three-places/`.*

## Columns: one check in front of both modes

Row-level security filters rows. PostgreSQL's own answer for columns is a grant
per role, and neither mode here has a role per person: the rewrite keeps the
login's role, and the row-level mode enters a role per group. So `ytproxy` 0.4
checks columns itself, for the tables chapter 09's database tree governs (its
section 14), in both modes, on the statement as the client sent it and before
either mode touches it. The columns come from the schema map; a governed table
the map does not list passes nothing.

- **A `*` is narrowed.** `SELECT *`, `t.*` and a `RETURNING *` become the
  columns the person may read, the other relations' kept as they were. A join
  by `USING` or `NATURAL` merges columns the narrowing cannot qualify, and is
  refused instead: name the columns.
- **A name is a read.** A column named anywhere - the select list, `WHERE`,
  `ORDER BY`, a join's condition, a function's argument, a subquery - must be
  readable. A bare name is checked against every governed table of the
  statement that has it, a qualifier against every relation it can mean, and a
  whole row - `t` alone, `to_jsonb(t.*)`, `public.docs`, `TABLE t` - needs
  every column.
- **A write is per column.** An `INSERT` needs insert on each column it fills,
  an `UPDATE` and an `ON CONFLICT` update on each it sets; `DELETE` and
  `TRUNCATE` need the table's delete level; `COPY` the read or the insert of
  each column it moves. A `MERGE` into a governed table is refused.
- **What the proxy would not read is refused.** A function, procedure or
  trigger made by such a person, `query_to_xml` and the other functions that
  run a text or read a whole table by name, `dblink`, and a `set_config` of the
  search path. A `SET search_path` is followed, in the same text too, and an
  unqualified name is the first table on the path the schema map has, as
  PostgreSQL resolves it. A statement that does not parse and names a governed
  table is refused.
- **No person, no governed table.** A session with no person and no service
  account reaches none of these tables, in either mode.

A refusal names the column, with the permission error's code. A statement
prepared before someone's columns changed is checked again at its next bind.
What the check cannot see is what the rewrite cannot see: a function made
before that reads a governed table, and a login that reaches PostgreSQL without
the proxy, which reads what its grants allow.

The check is built in `ytproxy` 0.4.0 and is not released, so it is not
**shipped**. Its unit tests passed in a run on the machine this book was
written on, 546 on 2026-12-09, after an independent review of the change found
a dozen ways round it and each was closed with a test of its own. An
end-to-end run of yui's suite the same day drove a person from `signon` through
the proxy: the private column named was refused, `*` came back without it, a
column the person may update was written.

## Choosing: the table

The chapter's contract is the trade each place makes. No source prices any of
them, so the table compares mechanisms, trust and refusals; every row
restates a section above.

| | the application | row-level security | the rewrite |
|---|---|---|---|
| who decides | `signon`'s evaluator | the same, entered as claims | the same, written into the statement |
| who enforces | each call site | PostgreSQL's policies | `ytproxy` |
| what has to be trusted | the application's code | PostgreSQL, the extension's lock, and the proxy to enter the right person | the proxy, and that every way to the database passes it |
| a login that does not come through it | sees what its grants allow | no claims entered, so no id matches and a forced policy denies (**derived**) | sees what its grants allow (**derived**) |
| a view or a function over a covered table | not applicable | filtered: the policy is on the table | not seen; cover the view, keep grants off, or use row-level security |
| a path back to its own table | not applicable | refused at deploy | taken |
| what is deployed | the crate in the program | the SQL part, a policy per action, a role per group, the lock | the registry, the schema map, the proxy's section |
| a refusal inside a transaction | the caller's | a database error; the session goes on | the proxy's; the session ends |
| what it gives up | rows | trees; a role per group | what the statement does not name |
| columns a person may not read | the application's | the proxy's column check, before the role is entered (built, not released) | the same check, before the rewrite (built, not released) |
| measured cost | none | none | none |

A reading of the table, for a deployment choosing:

- **Decisions about objects** - an approval, a job, a page - belong to the
  application; it is the only place that answers about one resource with a
  reason.
- **Rows read by clients that may reach PostgreSQL without the proxy** need
  the policies, because only they are on the table itself.
- **Trees and mutually reading tables**, or a deployment that cannot give
  every group a database role, need the rewrite.

The two SQL-side places can serve one cluster, not one table: a deploy has
one mode for every table it makes.

*Example: `ex/p3/11-three-places/`.*

## Where the argument fails

**Nothing is measured.** No source gives a latency, a throughput, a plan
shape or a row count for the rewrite's added conditions and `EXISTS`, for the
policies, or for the lock, which the database checks on every statement. The
trade is qualitative; Part 1 would have priced it.

**No scaling statement.** No source says how many covered tables, how deep a
path, or how much nesting of `EXISTS` through hop tables is workable, or what
a path of three hops does to a plan.

**The first place is the thinnest.** The application place is documented by an
etcd server's approvals and by the key-range decision of chapter 10. No
source shows an application filtering its own rows with the list of ids, so
the claim that enforcement can live in Rust holds for decisions, not rows.

**The direct login is derived.** What each SQL-side mode does for a login
that connects to PostgreSQL without the proxy is stated in no source. The
table's two cells follow from forced policies with no claims entered, and from
a rewrite mode that leaves no policy; they are the book's reading.

**No move between modes is described.** The sources say a rewrite-mode deploy
takes the policies off. Nothing says how to move a live deployment from one
mode to the other, or what happens to open sessions while it moves.

**Two test estates, and the end-to-end one unrun.** The fixture that would
show both modes give the same rows builds on `signon` 1.1 and Schema Guard
2.5, and has no recorded run. The session lock is tested on a node by the
cluster's integration suite, and each SQL-side place's text in its own unit
tests. No recorded run drives a person from the identity provider through the
lock to the rows.

**One identity provider.** The fixture uses FerrisKey alone, so no source
shows a second provider's groups reaching either mode.

**Part of it is new.** The claims maker and the ES256 token are only in
`signon` 1.2.0, published on crates.io on 2026-11-29.

**The column check is not released.** It is in `ytproxy` 0.4.0 and `signon`
1.3.0, neither published; its end-to-end run is yui's suite, which is not
public.

## What follows

Chapter 12 takes the declaration both SQL-side places read: which column
carries a row's department and levels, the path of joins to it, the mode a
deploy runs under, and what the deploy refuses. Chapter 13 is the column
encryption that rides the same proxy and the same groups. Chapter 14 is what
the proxy may rewrite on the way in and open on the way out, and the list of
refusals this chapter only summarised. Chapter 19 owns the end-to-end fixture
whose expected result this chapter borrowed.

## Examples

Four are **verified**: the cluster's session-lock script, as the nightly's
topology suite logged it, and the unit tests of Schema Guard and of the proxy,
as the nightly's run of them logged them, trimmed where marked. One is
**simulated**: a program run on the machine this book was written on, and its
real output. One is **illustrative**: the public fixture's both-modes queries,
described with no output, because no run of it is recorded. `ex/README.md`
defines the classes.

- `ex/p3/11-the-session-lock/` - the integration suite's script for the lock
  on a node: entered for a person's role and claims with a one-time code; the
  resets and a write of the claims refused; a role changed another way ending
  the session; leaving with the right code, and a wrong one ending it; no
  claims unentered; the function not callable without its grant, and refused
  in a transaction block. It marks that the suite does not try the refusal of
  `SET SESSION AUTHORIZATION`, so that refusal stays **shipped**.
- `ex/p3/11-the-policies-text/` - Schema Guard's tests of the deploy's mode,
  the policies' text, a rewrite deploy taking them off, the path as an
  `EXISTS`, the loops a policy would make, and the SQL part with no key. It
  marks that they build the SQL and apply nothing.
- `ex/p3/11-the-proxys-rewrite/` - the proxy's tests of the rewrite: the
  condition on reads, updates and deletes, the paths and their keys, the
  levels, the soft delete, the checks on writes, the refusals with
  enforcement, the tree and the hidden parent. It marks that the ids and the
  keys are stand-ins and that the re-read from `signon` is not in them.
- `ex/p3/11-the-proxys-entry/` - the proxy's tests of the row-level security
  entry: its own login entered before the person's statement, at the
  session's level at every checkout, as the first role granted the tables,
  with a bare `BEGIN` held. It marks that the nodes are stand-ins that
  enforce nothing.
- `ex/p3/11-three-places/` - a model with its own names: one condition from
  one declaration, enforced by an application that asks, by a policy and by
  a rewrite; the same rows in both SQL-side places, the hidden parent, a view,
  a tree, a login that does not come through the enforcing place, and a
  refusal in a transaction. It marks that it models the chapter and does not
  run the products.
- `ex/p3/11-both-modes/` - the public fixture's query script: every person
  against every table in both modes, with the rows it expects, and the one
  place the two answer differently. It marks that no run of it is recorded,
  so what its checks show is **asserted**.

## Sources

Public, quotable with attribution:

- the public suite for the leveled access path in `yt-cluster-lite/tests`
  (PolyForm Noncommercial), its README: the two modes side by side, the hidden
  parent, the same rows in both, and the one divergence inside a transaction.
  Built on `signon` 1.1 and Schema Guard 2.5; run by hand, not in the nightly.
- the cluster's integration suite in `yt-cluster-lite/tests`, its session-lock
  script: what the lock sets, refuses and restores on a node.
- `ytproxy/README.md` (MIT), sections Rewriting the SQL and its security
  part: the two modes, the entry for a person, subjects, a person's node user,
  levels, the schema map, the rewrite and what it cannot see.
- `schema_guard/README.md` (MIT), section Row access: the deploy's mode, the
  SQL part, the policies, the hidden parent, the refused path.

Release notes: `ytproxy/release-notes/0.2.0.md` (row access in two modes, 492
unit tests, the known gaps), `0.3.0.md` and `0.3.1.md` (the row-level security
mode entered with the lock, no key read from a database);
`schema_guard/release-notes/2.5.0.md` (2026-11-22: declarations, the modes,
the policies, 219 tests), `2.6.0.md` and `2.6.1.md` (the SQL part with no key);
`yt-cluster/release-notes/1.21.7.md` (2026-11-28: the session lock and what it
refuses, no LABAC key in a database); `signon/release-notes/1.2.0.md`
(published on crates.io 2026-11-29, though the note still says "Not published
yet": the SQL part with no key, ES256 tokens).

Internal, read for mechanism and not reproduced: `signon/README.md` on LABAC,
the evaluator and the approval scale, and on the SQL half;
`yt-cluster/secrets.md` on the row-level security mode as a role switch and
on where a value shows in PostgreSQL; `yt-cluster/arch1_22.md` on the
`signon` feature and on the security modes, persons and the schema map.

<!-- nav -->
*[&larr; 3.10 Mapping roles to attributes](10-mapping-roles-to-attributes.md) &middot; [up: Part 3](00-part.md) &middot; [3.12 Declaring levels in the schema &rarr;](12-declaring-levels-in-the-schema.md)*
<!-- /nav -->
