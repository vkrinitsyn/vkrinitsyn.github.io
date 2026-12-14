---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "17"
order: 117
title: "Choosing a level per table"
permalink: /cap/1/17-choosing-a-level-per-table/
---

# 17. Choosing a level per table

> Chapter 16 listed the settings. This chapter is the procedure that turns a
> schema into a set of them: six questions, asked in an order that matters,
> worked end to end on one small schema until every table has a level and a
> sentence justifying it. The questions are chapter 08's rule and chapter 03's
> boundary made operational, and the last section is the part nobody budgets
> for - what to do when the answer changes.

## The schema this chapter uses

One product, six tables, chosen because between them they cover every shape the
decision has. It is the book's own schema, not a customer's: small enough to
hold in the head, and recognisable enough that a reader can map their own
tables onto it.

| table | what it holds | written by | read by |
|---|---|---|---|
| `accounts`, `postings` | a balance and the entries that move it, with a check that the balance never goes negative | the application, from any node | the owner, and reports |
| `sessions` | one row per signed-in client, rewritten on nearly every request | whichever node holds that client's connection | that node |
| `products` | the catalogue: price, description, availability flag | one back-office path | every node, constantly |
| `events` | an append-only record of what happened, for analysis | every node, at high volume | nobody online; a warehouse later |
| `patients` | records that must stay inside one jurisdiction | the nodes in that jurisdiction | the same nodes |
| `rates` | the exchange rates every transaction multiplies by | an operator, monthly | every node, on every write |

## Six questions, in this order

The order is the whole trick. Each question can only be answered honestly if the
previous one has been, and answering them out of order is how a schema ends up
uniformly configured at the strongest level "to be safe" - which is the
expensive mistake chapter 16 priced.

**1. Must a constraint on this table hold across rows that live on different
nodes?** If yes, the level has to make those nodes parties to one transaction,
and chapter 24 is the mechanism. This is the only question whose "yes" forces
two-phase commit, and it is rarer than it sounds: a check constraint over one
row, or a foreign key to a row on the same node, does not need it.

**2. Is a read of this table ever an input to a write of it?** Chapter 08's
rule. If a transaction reads a row and then writes a value derived from what it
read, two writers that both read the old value must not both succeed. That
makes the table one where conflicts are refused rather than merged -
sequential consistency on - and it rules out the levels where a second writer
can go unnoticed.

**3. How many sources write a given row?** One node, or more than one. This is
a question about the application's routing, not about the data, and it is the
one most schemas get wrong by not asking. The answer "one" unlocks the cheapest
level in the system; the answer "more than one" closes it permanently, because
a row written from two places under `nodes=0` has no right copy and ends up
blocked for an operator to resolve by hand.

**4. How many copies must survive the loss of one machine?** Usually one more
than the origin - two copies total - which is the ordinary answer chapter 16
arrived at from the other direction. A table where losing the last minute of
writes is an incident needs that second synchronous copy; a table that can be
rebuilt from somewhere else does not.

**5. Does every node need the rows, or only some?** This is a placement
question, not a level question, and keeping them apart is what chapters 20 and
21 are for. Note the guardrail chapter 16 described: a table placed by zone or
shard cannot take `half` or `all`, because its party is sized from its holders.
Placement decided first therefore *removes* options from question 4.

**6. Is it worth replicating at all?** The question nobody asks. A table that
no online reader queries on another node, and that something else consumes
afterwards, may be better off not replicated: registered, trigger firing,
synchronisation skipped, and a commit hook shipping it where it is actually
read.

<figure>
<img src="/cap/img/p1-17-six-questions.svg" alt="the questions as a decision flow, with the answers that remove options from the ones below them">
<figcaption><b>Figure 1.17.1.</b>
The questions as a decision flow, with the answers that remove options from
the ones below them.
</figcaption>
</figure>

## The schema, answered

| table | 1 cross-node constraint | 2 read feeds write | 3 sources per row | 4 copies | 5 placement | 6 replicate | level |
|---|---|---|---|---|---|---|---|
| `accounts`, `postings` | no - the check is within one account's rows | **yes** | more than one | 2 | everywhere | yes | `nodes` count 1, sequential consistency **on** |
| `sessions` | no | no | one, if routing holds | 1 is enough | everywhere | yes | `nodes` count 0, sequential consistency off |
| `products` | no | no | one | 2 | everywhere | yes | `nodes` count 1, sequential consistency off |
| `events` | no | no | one | 0 | - | **no** | `none`, with a commit hook to the warehouse |
| `patients` | no | yes | one jurisdiction | 2 | **by zone** | yes | `nodes` count 1 with zone routing; `half` and `all` refused |
| `rates` | no | no | one | a majority | everywhere | yes | `half`, sequential consistency on |

Six tables, five different answers, and the only one that reaches for a
cluster-wide guarantee is the one written twelve times a year.

*Example: `ex/p1/17-six-tables/`.*

<figure>
<img src="/cap/img/p1-17-schema-levels.svg" alt="the six tables with their levels, and the transactions drawn across them so the strongest-level rule is visible">
<figcaption><b>Figure 1.17.2.</b>
The six tables with their levels, and the transactions drawn across them so
the strongest-level rule is visible.
</figcaption>
</figure>

## Why each one, in a sentence

**`accounts` and `postings` - `nodes` count 1, sequential consistency on.** The
balance is read and then written, which is question 2's "yes", so two
transactions that both read the same balance must not both commit: the refusal
is the point, and `55409` is a correct outcome. One other synchronous copy means
losing a machine does not lose an acknowledged posting. Why not `all`: nothing
about a posting needs every node's agreement, and chapter 14's four round trips
per transaction would be bought for nothing. Why not `half`: the same, with the
added trap that half is a durability denominator including nodes that are down -
a larger cluster would make an account posting slower for no change in what it
guarantees. The one thing to get right beyond the level is chapter 03's claim:
the constraint on the balance has to be in the database, because the value the
transaction read is not a promise.

**`sessions` - `nodes` count 0, sequential consistency off.** Rewritten on
nearly every request, read by the node that wrote it, and worth almost nothing
if lost: if a session row vanishes, a client signs in again. This is the level's
designed case - one source per row - and the honest caveat is question 3's: it
holds only while the client's requests keep arriving at the same node. A
connection pool that spreads one client's requests across nodes turns every
session row into a two-source row, and two-source rows under this level end up
blocked rather than merged. If routing cannot be guaranteed, this table moves
to `nodes` count 1, and what that costs is not measured anywhere in this book:
the party becomes one peer instead of none, so it buys a fan-out, a prepare and
a commit with a single node. Chapter 14's stage table is what those three cost
at a majority; with one peer they are smaller, and how much smaller is an
inference rather than a number.

**`products` - `nodes` count 1, sequential consistency off.** Read by every
node constantly, written by one path, and nobody computes a new price from the
price they just read - a human does that, outside the transaction. So conflicts
cannot arise in the sense question 2 means, and the only requirement is that a
published price survive the loss of the machine that published it. One
synchronous copy does that. A stale read of a price on another node for a few
milliseconds is exactly the staleness chapter 15 says is allowed, and the
business consequence - a customer sees yesterday's price for 2 ms - is smaller
than the cost of making every node acknowledge a catalogue edit.

**`events` - `none`, with a commit hook.** Nobody reads this table online, on
any node. Replicating it would multiply the most voluminous write in the schema
across every machine to serve no reader, and chapter 16's time-mix arithmetic
says what that does to the write path. So it is registered and not replicated,
and a commit hook pushes each row to the warehouse where the analysis actually
happens - chapter 28. The caveat is blunt: the rows live on the node that wrote
them, and if that machine is lost before the warehouse has them, they are gone.
That is a deliberate choice for data whose value is statistical, and it is the
wrong choice the moment someone builds a report that has to balance against
`postings`.

**`patients` - zone routing, `nodes` count 1, and `half` refused.** The
requirement is not performance, it is that the rows must not leave a
jurisdiction. That is placement: a routing rule naming the zones that hold the
table and may originate writes to it, which chapter 20 sets out. Having decided
that, question 4's options are already narrower - the guardrail refuses `half`
and `all` on a placed table, and the refusal arrives when the configuration row
is written rather than at the first commit. One synchronous copy *inside the
zone* is what durability means here, and a two-node zone is therefore the
minimum deployment the requirement implies.

**`rates` - `half`, sequential consistency on.** The table every transaction
multiplies by, and the only one in the schema that earns a cluster-wide level.
The reasoning is not that rates are precious; it is that a rate read on a node
that has not received an update produces a *correct* transaction at the wrong
rate, and nobody will notice until a reconciliation. Half the cluster means a
majority of nodes hold the new rate before the update is acknowledged, so the
window in which two nodes multiply by different numbers is bounded by the apply
to the minority rather than by nothing. Written monthly, so the price is paid
twelve times a year. This is the dictionary case chapter 03 named, and the
reason it is rare is visible here: of six tables, one.

The sequential consistency on this row is the one answer in the table that the
six questions do not produce, and it is worth saying so rather than leaving a
reader to derive it and fail. Question 2 is no: nobody computes a new rate from
the rate they just read. What earns it is the sentence above about the window.
With sequential consistency off, a majority party is *a* majority each time,
not *the same* majority, so the node that lagged on the dollar rate need not be
the node that lagged on the euro rate - and the window stops being a property
of a node and becomes a property of each row. On, the same set of nodes is
chosen for this table's writes, so the minority that is behind is the same
minority for every rate, which is the difference between an operator who can
name the lagging node and one who has to check per row. That is a reason, and
it is not question 2's reason, and a procedure of six questions does not reach
it. `ex/p1/17-six-tables` is where the gap shows up as output.

## The rule the procedure cannot express, and must

A level belongs to a table, and a price belongs to a transaction. Chapter 16's
strongest-level rule means that the six decisions above describe what each
table costs *alone*, and a transaction that writes two of them costs the
stronger.

So the procedure has a seventh step that is not a question about a table at
all: **list the transactions.** For each one, the tables it writes, and
therefore the level it actually runs at.

| transaction | tables written | runs at |
|---|---|---|
| post a payment | `accounts`, `postings` | `nodes` 1, sequential consistency on |
| post a payment, and log it to `events` | `accounts`, `postings`, `events` | `nodes` 1 - `none` adds nothing, which is the one safe mixture |
| sign in | `sessions` | `nodes` 0 |
| sign in, and touch `accounts.last_seen` | `sessions`, `accounts` | **`nodes` 1, sequential consistency on** - the session row has just become an expensive write |
| publish a price change | `products` | `nodes` 1 |
| monthly rate update | `rates` | `half` |

The fourth row is the one to put on a wall. A single harmless-looking column
update - stamping a last-seen time on the account - takes a write that was
designed to cost nothing and prices it at the ledger's level, on every sign-in,
forever. The fix is not a configuration change; it is to stop writing the two
tables in one transaction.

*Example: `ex/p1/17-the-fourth-row/`.*

## What to do when the answer changes

Three of the six questions have answers that change without anyone revisiting
the configuration, and each one has a different failure mode.

**A second writer appears.** The most dangerous change in this chapter.
Question 3's "one source" is an application property, and nothing in the
database enforces it: a new feature that writes `sessions` from a background
job, or a connection pool reconfigured to balance across nodes, converts rows
to two-source silently. The symptom is not an error at the time of the change;
it is rows blocked for manual resolution later, under load, with no obvious
cause. If a table is at `nodes` count 0, the single-source assumption deserves
a comment in the schema and a line in the runbook.

**The volume changes.** A table that was worth replicating at a thousand rows a
day may not be at a million. The procedure does not have to be re-run from the
start: question 6 is the one that flips, and the migration is to `none` plus a
commit hook, which is a configuration write and a sink to stand up.

**A zone is added.** Placement changes narrow the level options, which means a
level that was legal can become refused - and chapter 16 explains what happens
then: the row already stored is kept, with an alert naming the table, until an
operator changes it. The alert is re-filed every five minutes while it stands,
which is the system's way of saying this is not a transient.

Changing a level itself is undramatic: it is a configuration write, it
replicates like any other row, and the next transaction uses the new value.
The two changes that are *not* undramatic are `ignore_col` and placement, both
of which the source marks as capable of losing data when switched at runtime -
placement has a protocol for it, which is chapter 22, and `ignore_col` has no
protocol at all.

## Where the argument fails

**The schema is the book's, and so are the answers.** Nothing in this chapter
is measured. The six shapes are chosen to cover the decision space and the
justifications are arguments, not test results; a reader whose ledger is read
by a hot analytical path, or whose sessions are genuinely written from two
nodes, will reach different answers from the same questions. The procedure is
the claim here, not the table of outcomes.

**Question 3 has no enforcement anywhere.** The system cannot tell how many
sources write a row until two of them have, and then what it tells you is a
blocked row. Every other question in the list is checked by something - a
constraint, a guardrail, a refusal - and this one is checked by nothing.

**The transaction list is a discipline, not a tool.** There is no report that
says "these transactions write tables at two different levels". Finding the
fourth row of that table in a real codebase means reading the code, and
nothing in the cluster will tell you that a sign-in just became a ledger write.

**Six tables is not a schema.** A real product has hundreds, most of them
boring, and the procedure as written does not scale to them one by one. In
practice tables fall into a handful of classes and the classes get the levels;
this chapter's contribution is the questions that define a class, not the
suggestion that each table be deliberated over.

*Example: `ex/p1/17-second-writer/`.*

## What follows

Chapter 18 takes the price every level above pays - the check-in round trip -
and removes it three ways, which changes the arithmetic of this chapter without
changing its questions. Chapters 19 to 21 are question 5 in full: how a boundary
is derived at runtime, how zones and tiers are declared, and how a shard set
places a row. Chapter 24 is question 1's mechanism, and the rule for when it is
due.

## Examples

Two contain a **simulation** that ran, with its output in the directory's
`README.md`; the third and everything needing a cluster is **illustrative**
and shows none. `ex/README.md` defines the classes. Two of this chapter's own
sentences changed because of what the first one found.

- `ex/p1/17-six-tables/` - the schema as a migration, with every constraint
  printed beside question 1, and then the six questions encoded as a function
  and run over **every combination of answers they admit** - 128 of them.
  Replaying the answer table is worth something; testing the procedure turned
  out to be worth more. `rates` **does not derive**: its answer row reads
  question 2 as no and its level carries sequential consistency on, and the
  difference is in that field alone. §Why each one now says why, because the
  reason is real and is not question 2's - with sequential consistency off a
  majority party is *a* majority each time rather than *the same* majority, so
  the node lagging on one rate need not be the node lagging on another.
  Question 1 is the one the worked schema never exercises, and of the 64
  combinations answering it yes the procedure decides only 16 - always `all`,
  because **a count does not name which nodes**, which is why question 1 points
  at chapter 24's mechanism rather than at a level. One pair of answers is
  contradictory rather than cheap: question 1 yes with question 6 no is 32 of
  the 128, and question 6's short circuit would have answered `none`, which is
  not a cheap answer but a wrong one. And the sensitivity pass sharpens what
  the order claim is about: question 6 moves every combination yet is asked
  last, because it cannot be answered honestly before the others - so "the
  order is the whole trick" is about how answers are *obtained* and not about
  how the level is *computed*.
- `ex/p1/17-the-fourth-row/` - the number this chapter declines to give, with
  its bounds. The party shrinks from a majority to one peer, so the fan-out,
  prepare and complete get smaller and nothing published says by how much; two
  models bracket it, and `nodes` count 1 lands between **12.922 and 18.257 ms**
  on the lab the stage table comes from. Which prices the fourth row: stamping
  one last-seen column makes a sign-in cost **14.7 to 21.5 ms instead of
  2.577** - a factor of 5.7 to 8.3, or 388 sign-ins per second per connection
  falling to 46 to 68. A free cross-check fell out of it, that 1000 / 2.577 is
  388.05 against a published 388.0, so chapter 01's latency and throughput
  columns came from one run. And an honest flag: the stage table is per
  statement *on the origin* and does not sum to the end-to-end figures, so the
  file works in differences from a measured point rather than in sums.
- `ex/p1/17-second-writer/` - the assumption nothing enforces, and the argument
  that something could. Three steps: **record** the writing node in two
  columns, which works only because the row image ships rather than the delta;
  **detect** a change of writer with one query, which is the obvious cause the
  chapter says is missing when the symptom arrives later as a blocked row; and
  **refuse** it with `check (first_by = last_by)`, which turns the silent
  change into `23514` at the origin at the moment it happens. Then what that
  costs, in four parts, because a row whose client legitimately moves becomes
  unwritable and the constraint cannot tell a misconfiguration from a failover.
  Beside it, the runbook line computed rather than remembered - every table at
  count 0, with whether a detector is present - and the failure itself in four
  phases, where phases 1 and 2 run the same statement at the same level and
  differ only in how many nodes ran it. Phase 2's most important output is the
  **absence of an error**.

## Sources

- `cap.md` §3.3 and §4 - the per-table classification argument and the
  behaviour table for each failure scenario, which this chapter turns into a
  procedure.
- `yt-cluster/combined-config.md` - where a table's row lives, how a level is
  written and what replicates it.
- `yt-cluster/az.md` - the placement guardrail that narrows the options, and
  the alert that stands until an operator acts.
- `yt-cluster-lite/tests/cluster-test3.md` - the prices quoted here, and the
  single-source caveat.
- Chapters 03, 08, 15 and 16 of this part for the rules the questions encode;
  this chapter adds no new mechanism.

<!-- nav -->
*[&larr; 1.16 Consistency as configuration](16-consistency-as-configuration.md) &middot; [up: Part 1](00-part.md) &middot; [1.18 Speedup: local leader, node 0, cluster WAL, HPC &rarr;](18-speedup-local-leader-node-0-cluster-wal-hpc.md)*
<!-- /nav -->
