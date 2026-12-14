---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "18"
order: 318
title: "Audit, and being audit-ready"
permalink: /cap/3/18-audit-and-being-audit-ready/
---

# 18. Audit, and being audit-ready

> Chapters 13 to 17 each wrote something down and left the reading of it
> here. This chapter is that reading, in two senses. The first is the record:
> YT Cluster keeps no single audit trail but several tables with different
> contracts. The audit table of encrypted columns is replicated, append-only
> by a trigger, and never holds a value: **shipped** in YT Cluster 1.21.7. The
> job table is a working table with a history. The alert table is node-local
> and not a record at all. `signon`'s authentication events are a table of
> their own, written on a best-effort rule: **shipped** in `signon`. The
> audit of label and grant changes is **shipped** in `signon` 1.2.0; the
> sign-off record of an approval is **design**. The second sense is the code:
> which of it a reviewer reads with no agreement, under which licence, and
> which review path is still a plan. Nothing in the chapter is measured. The
> reader should finish able to say, for any action in this part, which table
> records it, whose name the row carries, what the row can never contain, and
> which source a reviewer can open today.

## What an audit record has to answer, and to whom

An audit record answers four questions about an action: who did it, what it
touched, when, and through what. It must not answer a fifth: what the value
was. The extension's own description of its audit table states exactly that
contract - who, what (the column, the rows), when, never a value - and the
rest of this chapter holds the sources to it.

Three readers ask those questions, and they want different things.

- **An auditor** reads the record after the fact, with SQL, on whatever node
  is at hand, and needs the record to be complete and unchanged.
- **The operator** reads it to answer a question about one person, one
  column or one job.
- **The cluster itself** reads one kind of row to decide whether a job is
  done, section 6's case.

The sources answer with several tables, not one, and each makes a different
promise. The chapter takes them one at a time and then sets them side by side
in section 7. It claims no compliance with any regulation or framework: what
a deployment's auditor selects, and for which obligation, is the deployment's
to say, and no source read works it through.

## The audit table: one table, eight columns, and no value in any of them

The extension creates the audit table in its own schema, beside the
configuration table and the job table. A row has eight columns.

| column | what it holds |
|---|---|
| an id | a random uuid, made by the database |
| a time | the time of the insert, by default the node's clock |
| who | `signon`'s account id, or a job's requester |
| through what | the component that wrote the row |
| the action | one word: decrypt, encrypt, refuse, label, apply, revert, rotate, and compact |
| the subject | the column, by its full name: database, schema, table and column |
| the rows | a row's key, a count, or a range |
| a detail | free text: a reason, a job's id |

None of the eight holds a value of the column. The subject is a name, the
rows are keys or a count, and the detail is the engine's own words. A row
records that a person read a column of a row, never what the column said.

The id is a random uuid rather than a sequence for the same reason the job
table's id is a time in microseconds: rows are written on many nodes and
replicated to all of them, and no shared sequence numbers them. The table is
registered as extension configuration data, so `pg_dump` carries its rows,
not an empty table.

**Shipped** in the extension's SQL version 1.21, as YT Cluster 1.21.7 and YT
Cluster lite 1.21.7 carry it; both release notes name the table as an
append-only audit of encrypted columns.

*Example: `ex/p3/18-an-append-only-record-model/`.*

<figure>
<img src="/cap/img/p3-18-eight-columns.svg" alt="the audit table's eight columns - an id, a time, who, through what, the action, the subject, the rows and a detail - each with what it holds, and beside them the value, in no column; a random uuid because rows are written on many nodes; registered so that pg_dump carries its rows; shipped in the extension's SQL version 1.21">
<figcaption><b>Figure 3.18.1.</b>
One table, eight columns. Each answers who, what, when or through what;
none answers what the value was.
</figcaption>
</figure>

## Append-only is a trigger in the database, and ytctl checks it is there

A record that its writer can edit is a log, not an audit. The audit table is
append-only by a trigger, not by convention.

- **One trigger per row** refuses an update and a delete.
- **One trigger per statement** refuses a truncate, which no row trigger
  sees.
- **Both call one function**, which raises the insufficient-privilege error
  and names the operation it refused.

The trigger is what makes the property independent of grants. The extension
grants no privilege on the table at all: the operator grants INSERT to the
proxy's audit login and SELECT to the table's readers. A role later granted
UPDATE, DELETE and TRUNCATE as well is refused all three, because the trigger
refuses the statement whatever the grant says. The public topology suite
checks exactly that: a probe role given all three privileges is refused each,
and the row it tried to change is still there.

`ytctl` makes the table on a node where the extension did not, with the same
columns, the same function and the same two triggers, each statement making
only what is missing. When it registers the table for replication, it counts
the table's two append-only triggers and says so, in every run and not only a
verbose one, when either is not there. **Shipped** in YT Cluster 1.21.7; the
topology script is listed, with no run result read for this chapter.

*Example: `ex/p3/18-an-append-only-record-model/`.*

<figure>
<img src="/cap/img/p3-18-append-only.svg" alt="four statements on the audit table passing the operator's grants - INSERT to the proxy's audit login, SELECT to readers, none from the extension - and two triggers calling one function that refuse an update, a delete and a truncate whatever the grant says, with ytctl making the table where it is missing and counting the two triggers; shipped in YT Cluster 1.21.7, the topology script listed with no run result read">
<figcaption><b>Figure 3.18.2.</b>
Append-only is a trigger, not a grant. A grant decides who may try a
statement; the triggers refuse an update, a delete and a truncate to
anyone, and ytctl counts them.
</figcaption>
</figure>

## Why the record never holds the value

Chapter 14 listed the seven places a value sent to PostgreSQL can show:
statement logging, the error-statement log, statement statistics, the
activity view, explain and audit extensions, a setting the session reads
back, and an error's detail. An audit extension such as pgaudit is on that
list for a reason: it records statements, and a statement carries its
values.

A trail that records values is therefore a second copy of the plaintext,
kept on every node, replicated, and dumped with the extension's data. For an
encrypted column that copy would undo the column. So the audit table records
the action and its place, and the value stays where chapter 13 put it: sealed
in the table, and open only in the proxy's memory for the statement that
asked. The rule that a record carries no value is the same rule chapter 14
applied to a refusal and chapter 17 applied to a message: an output carries
nothing of a row unless something asked for it. **Shipped** for the table's
columns; the argument is **derived** from chapter 14's list.

*Example: `ex/p3/18-an-append-only-record-model/`.*

## Who writes a row: ytproxy on the path, ytserv on the job

Two components write rows, and they write different actions.

**`ytproxy` writes what passes through it.** Each decrypt, encrypt, label
update, job request and refusal on an encrypted column is a record. The
proxy writes every record to its log first. With a connection setting in its
column-encryption section, it writes the same record as a row of the audit
table of the statement's own database, naming itself as the writer. The
documented connection signs in over the node's local socket by peer
authentication, so no password is configured for it. A row that cannot be
written leaves a warning that the log has the record. A refusal, and a value
that does not open, go to the alert table as well, chapter 17's.

A job's batches take the same path. Each batch the leader runs through the
proxy is recorded under the job's kind - apply, revert or rotate - with the
requester as who, the column as the subject, the rows as a count and a range,
and the job's id in the detail. The job's own login never appears as who;
chapter 13 said why.

**`ytserv` writes one action.** At the end of an apply, every node compacts
its copy of the table and writes a row with the action compact, naming
itself as the writer and the node as who, with the job's id as the rows and
the outcome - compacted, or not compacted and why - as the detail.

**Shipped**: the proxy's audit in `ytproxy` 0.3.x, stated in its README; the
compaction row in YT Cluster 1.21.7.

*Example: `ex/p3/18-an-append-only-record-model/`.*

## The one place the audit table decides something

Most audit trails are written and never read by the system that writes them.
This one is read by the leader, and a job's outcome depends on it.

An apply is done only when every live node has compacted, because the plain
values left in dead tuples are on every node, chapter 13's. The leader does
not take its own compaction as the cluster's. It reads the compaction rows
for the job from the replicated audit table, one per node that has spoken,
and compares them with the members it knows.

- **A live member that has not spoken** keeps the job running; the leader
  asks again later.
- **A member that is down** is named in the job's report rather than waited
  for or assumed.
- **A node that could not compact** says so in its row, after retrying, and
  the report names it with its reason.

So the record is load-bearing. A missing compaction row is a job not done,
not a gap in a log. It also means the audit table must replicate for column
encryption to finish an apply, which is why it is synced as the job table
is. **Shipped** in YT Cluster 1.21.7.

*Example: `ex/p3/18-three-tables-and-a-job-model/`.*

## Three tables, three contracts: audit, job, alert

The extension creates three tables an operator reads for what happened, and
their contracts differ on the two questions that matter for a record: is it
on every node, and can a row change.

| | the audit table | the job table | the alert table |
|---|---|---|---|
| what a row is | one action on an encrypted column | one job | one operational problem seen by one node |
| replicated | yes | yes | no: node-local |
| a row changes | never: refused by trigger | yes: its state moves | once: a resolved time is set |
| who is named | the account or requester | the requester's login, the approving leader's id | nobody: a source subsystem |

**The job table** is a working table. A person asks for a job by inserting a
row and may cancel it; every other state is the leader's to write, from
requested through approved or refused, running, and done or failed. The row
records who asked, by their login, and which leader approved, by its uuid,
and keeps a history of one line per transition. It is the account of a job,
not an append-only record: its rows are updated as the job moves.

**The alert table** is an operator's to-do list. It is node-local by design:
the same divergence seen from three nodes is three rows, which is what an
operator wants when deciding which node is wrong. A cleared problem gets a
resolved time rather than a delete, so history is kept. Chapter 17 owns what
an alert then does.

The difference is the point. An alert says that something needs attention on
one node; an audit row says that someone did something, and says it on every
node. **Shipped** in the extension's SQL version 1.21; the comparison is
**derived** from the three tables' definitions.

*Example: `ex/p3/18-three-tables-and-a-job-model/`.*

<figure>
<img src="/cap/img/p3-18-three-tables.svg" alt="a grid of the audit, job and alert tables - what a row is, whether it is replicated, whether a row changes, who is named and what the table is for - with the audit table read by the leader and the alert table node-local; shipped in the extension's SQL version 1.21, the comparison derived">
<figcaption><b>Figure 3.18.3.</b>
Three tables, three contracts. Only the audit table is both on every node
and never changed, and only it decides that a job is done.
</figcaption>
</figure>

## Whose name is in the row: identity has to survive the proxy

PostgreSQL's own view of who is connected is not the person.

- **In the `security=lsr` mode**, the proxy logs in to a node as one of the
  PostgreSQL group roles `signon`'s rules gave the person, chapter 10's.
- **In the `security=rls` mode**, every connection is the proxy's own login,
  entered for the person by the extension's session lock with the person's
  role and claims, chapter 11's.

Either way the database's native logs, its activity view and its statement
statistics name a group role or the proxy, shared by many people. The person
is the proxy's knowledge: the account behind the session's token, or the
service account named as the session's user.

So the audit table's who is not a database role. It is `signon`'s account id,
carried across the proxy and written by it. For a job it is the requester,
read from the job's signed parameters, not the job's login. A trigger in the
database would see the role, and the role is a group; the proxy, which knows
the account, is the writer. **Shipped** in `ytproxy` 0.3.x
for the record; the reasoning is **derived** from the two modes.

*Example: `ex/p3/18-an-append-only-record-model/`.*

## The authentication trail is a different table, with its own promise

`signon` keeps its own trail, in its own schema, of authentication rather
than of data. Chapter 06 listed the table; this is what it holds.

- **The kind of event**: register, verify, a sign-in that succeeded or
  failed, sign-out, a reset requested and confirmed, a password change, a
  provider linked, a provider sign-in.
- **The account**, or none: an attempt that resolved to no account is
  recorded with no account, which the schema calls itself worth recording.
- **The address** the request was made against, lowercased.
- **The client's address and user agent**, and for a sign-in the route in -
  a provider or a customer connection - so that an administrator can count
  sign-ins per route.
- **The time**, by the database.

The schema describes the table as append-only and as never carrying a
password or a token. Which client address is recorded depends on how the
service is deployed: behind a site's Worker that forwards to another zone,
the Worker vouches for the address with a shared key, chapter 06's, and the
audit rows take that address.

The promise differs from the audit table's in one stated way: the insert is
best effort. A failure to record an event is logged and never reaches the
caller's response. The code gives the reason in two sentences: losing an
audit line is bad; failing a sign-in because the audit insert failed is
worse. The audit table of encrypted columns makes the opposite choice for an
apply, where a missing row holds the job. Both are stated choices, for
different stakes. **Shipped** in `signon`.

## What the record covers, and the records still designed

The audit table is the column-encryption engine's record, so its actions are
that engine's actions: the reads and writes of an encrypted column, the
changes of a row's labels on a table that has one, the jobs, and the
refusals. Authentication is `signon`'s table. An operator's job is the job
table's history. That is the shipped coverage, and it is **derived** from the
writers named in sections 5 and 9.

Two more records are named, one shipped and one not built.

- **The audit of label and grant changes in `signon`** is announced in the
  release notes of `signon` 1.2.0, which crates.io lists as published on
  2026-11-29; the note is the only source read for it. **Shipped**.
- **The sign-off record of an approval** - the account, the time and a hash
  of what was signed, per approval or veto, in a synced table - is in the
  no-code design chapter 16 described. The shipped gate keeps a message's
  state only while it waits. **Design**.

The second is not written here as if it existed.

## Audit-ready in the other sense: the code, under either license

The project's pillar 24 calls YT Cluster audit-ready: the source of `ytctl`,
`ytserv` and the PostgreSQL extension open to audit at any time, under either
licence, so that a review gets the code and not a promise. The licences are
what decide how much of that a reviewer has without asking.

- **The extension**, `yt_cluster`, is built from the public `yt-cluster-lite`
  repository under the MIT licence. The packages' licence file says so in its
  own words. Its DDL, the audit table's included, is readable by anyone.
- **`ytctl` and `ytserv`**, the `yt-cluster` packages, are dual-licensed:
  PolyForm Noncommercial 1.0.0, free for any noncommercial purpose, or a
  DBinvent commercial licence, with evaluation free of charge and without a
  cap on nodes or features.
- **The components around them are MIT and public**: `ytproxy`, `signon`,
  `etcds`, `rppd`, `sge` and `diff-doc-rs`, each with its own licence file.
- **The test estate**, `yt-cluster-lite/tests`, is dual-licensed as the package it
  tests, PolyForm Noncommercial or commercial, and its scripts are public.

So every piece this part has described a mechanism of - the proxy that seals
and audits, the account service, the queue gate, the schema tool, the
extension and its tables - can be read in full by a reviewer who signs
nothing. **Shipped**, from the licence files.

## What a reviewer gets today, and what is still a plan

For the two server binaries, `ytctl` and `ytserv`, the licence grants use,
not a public source tree. Their review path is a design for review under
agreement.

- **A private, read-only copy per customer**, which reviewers may read and
  clone and not change, holding the server's source and pinning the public
  repositories by commit rather than copying them.
- **An open comparison tool**, so a reviewer can compare a copy's code with
  another copy's without trusting the vendor's word.
- **A rebuild that proves the copy**: the customer builds the copy with its
  recipe and compares the server binaries and the extension's library with
  those in the package, byte for byte.

The design states its own status. The project's goal is open source; until
then the path is source-available under an agreement, which is not open
source in the OSI's sense. And the byte-for-byte rebuild depends on build
work the design lists as still to do. All three parts are **design**.

<figure>
<img src="/cap/img/p3-18-reviewer-today.svg" alt="what a reviewer reads today with no agreement - the MIT extension, the MIT components around it, the dual-licensed test estate and the published disclosure policies - beside ytctl and ytserv, dual-licensed for use, whose review path is a design: a read-only copy per customer, an open comparison tool and a byte-for-byte rebuild">
<figcaption><b>Figure 3.18.4.</b>
Audit-ready, by component. The public half is readable in full today; for
the two server binaries, review is a design under agreement.
</figcaption>
</figure>

What a reviewer can verify today without asking anyone is the public half:
the MIT repositories in full, the dual-licensed test suites, and the
coordinated-disclosure policy and supported-version table that
`yt-cluster-lite` and `sge` publish. What the release process scans and
publishes about the dependencies is chapter 19's.

## Where the argument fails

**Nothing is measured.** No source gives what an audit insert costs on a
decrypt, how many rows an apply writes, or how fast the table grows. The
chapter carries no figure.

**No worked read-back.** No source contains a query an auditor runs, a
report built from the table, or what a reviewer under a named framework
selects from it. The chapter can say what each row answers and cannot show a
reading.

**Retention is the deployment's.** The table is append-only, replicated and
carried by every dump of the extension's data. No source sets how long rows
are kept or how they are archived, so that policy is the operator's.

**The cluster-side test is listed, not read.** The topology script checks
the table on every node and its refusals; this book read no run of it. The
proxy's writing of rows rests on its README and source, and the public LABAC
environment of chapter 19 does not seal a column, so it writes no audit row.

**One record is design.** The sign-off record of an approval is described,
not built. The label and grant audit of `signon` 1.2.0 is shipped, and only
its release note was read for it.

**Pillar 24, by component.** The extension and the components around the
cluster are open now. For `ytctl` and `ytserv`, the review the pillar
promises is a design under agreement.

## What follows

Chapter 19 is the end-to-end LABAC check and the supply chain: the software
bill of materials, the dependency and licence scans, and what a release must
pass. Part 2's chapter 13 is the other operator trail, Schema Guard's history
per node. Part 5's chapter 13 reads this record back in the interface.

## Examples

Both are **simulated**: programs run on the machine this book was written
on, with their real output, each modelling a mechanism with names of its
own. `ex/README.md` defines the classes.

- `ex/p3/18-an-append-only-record-model/` - one table of eight columns
  written by a proxy that knows the person's account. One person comes in
  the `security=lsr` mode and the node sees a group role; another comes in
  the `security=rls` mode and the node sees the proxy's login; every row
  names the account. A decrypt, an encrypt, a refusal and a batch of an
  apply are recorded, the batch under the requester and not the job's own
  login. Every value read or written is looked for in every column and found
  in none, while the same write as a statement carries it. A reader is
  refused an update by its grants; a role granted update, delete and
  truncate is refused all three by the triggers, and every row is still
  there. The proxy's log holds each record before its row.
- `ex/p3/18-three-tables-and-a-job-model/` - four nodes, each with an audit
  table and a job table that are replicated and an alert table that is not.
  A job row moves from requested to running and keeps one history line per
  move; each batch is an audit row on every node; one divergence seen from
  three nodes is three alert rows, and a clear keeps the row. The leader
  reads the compaction rows: a live node not yet heard from keeps the job
  running, a node that is down is named and not waited for, and a node that
  could not compact is named with its reason.

The cluster's own check that the audit table refuses a role granted all
three privileges is the topology script's, and a nightly run of it is
quoted in chapter 13's example, `ex/p3/13-the-audit-and-the-approval/`; it
is not repeated here. The sections on `signon`'s authentication trail, on
what the record covers and on the code a reviewer can read have no example:
what they describe is a table of another service, a list of writers, or
licences and a design.

## Sources

Public, quotable with attribution:

- `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql` (MIT): the audit table, its
  comment, its append-only function and two triggers; the job table; the
  alert table; the dump registration.
- YT Cluster release notes 1.21.7 (published 2026-11-28) and YT Cluster lite
  release notes 1.21.7: the append-only audit of encrypted columns, synced by
  `ytctl` with the job table.
- `ytproxy/README.md` (MIT), sections Rewriting the SQL (the two modes and a
  person's node user) and Column encryption (the audit, the jobs, the
  example configuration); `ytproxy`'s audit writer in its source.
- `signon/schema.yaml` (MIT): the authentication events table and its column
  descriptions; `signon/README.md`, Environment (the forwarded client
  address); `signon`'s audit insert and its comment.
- `signon/release-notes/1.2.0.md` (published on crates.io 2026-11-29, though
  the note says it is not): the audit of label and grant changes.
- `yt-cluster-lite/tests` (PolyForm Noncommercial), the topology script for the
  column encryption's audit table and job approval. Listed; no run cited.
- Licence files: `yt-cluster/ytctl/LICENSE`, `yt-cluster-lite/tests/LICENSE`, and
  the MIT licences of `yt-cluster-lite`, `ytproxy`, `signon`, `etcd`, `rppd`,
  `sge` and `diff-doc-rs`.
- `yt-cluster-lite/SECURITY.md` and `sge/SECURITY.md`: reporting a
  vulnerability and the supported versions.
- `yt/pillars.md`, pillar 24.

Internal, read for mechanism and not reproduced: `ytctl`'s creation of the
audit table and its trigger check; `ytserv`'s compaction rows and the
leader's read-back; `signon/DESIGN.md` on the authentication events; the
design for source review under agreement.

<!-- nav -->
*[&larr; 3.17 Notifications](17-notifications.md) &middot; [up: Part 3](00-part.md) &middot; [3.19 Verified &rarr;](19-verified.md)*
<!-- /nav -->
