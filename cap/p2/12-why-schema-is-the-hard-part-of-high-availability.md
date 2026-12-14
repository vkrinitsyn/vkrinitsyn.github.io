---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "12"
order: 212
title: "Why schema is the hard part of high availability"
permalink: /cap/2/12-why-schema-is-the-hard-part-of-high-availability/
---

# 12. Why schema is the hard part of high availability

> A single database has one schema before a migration and one after it. A
> cluster has a third state, and it lasts as long as the roll: some nodes on the
> new shape, some on the old, application traffic served by both. The window
> cannot be removed, and shortening it does not make an incompatible change
> safe. This chapter publishes the contract the shipped system offers - DDL off
> the replication path, a roll as a row plus one deploy per node, the
> classification every migration must fall into, and the gate that holds a
> disagreeing table out of comparison. It also refuses two claims made for the
> system elsewhere. Ordering a migration against ordinary writes is **not
> built**: the design that would do it says so in its own first line, while
> pillar 19 of the product page says it is shipped. And a table whose nodes
> disagree does not lose its writes - it loses its consistency *check*, where
> this part's own opening page says there is no consistency left to defend. No
> published figure gives the length of a roll, so the window is left unmeasured
> here.

## Two schemas at once, for as long as the roll takes

The subsystem's operating instructions open with one rule, and it is Part 2 in
three lines. While node 3 of 6 is migrating, three nodes have the new schema and
three have the old one, and application traffic is being served by both. There
is no window in which this is untrue, and shortening the window does not make it
safe. Every migration rolled this way must be backward compatible, or the
application must already handle both shapes. This is **shipped** behaviour, and
the subsystem states it as its one rule.

On a single primary the interesting engineering is about the lock. On a cluster
the lock is still there, once per node, and it is no longer the hard part: the
hard part is the window itself, during which the cluster is a correct
implementation of two schemas at once.

How long that window lasts is published nowhere. One bound is documented: a roll
has no deadline, since a migration can take hours and a script that never ends
keeps the roll `rolling`. The lower bound follows from the mechanism rather than
from a measurement: a roll is serial, so the window is at least the sum of the
per-node runs. Each node that is away adds another 30 s, the interval the worker
waits for a quick restart before taking the next node, and a node that stalls
mid-transfer for 30 s is dropped and asked again later - so an unattended
cluster lengthens the window and a healthy one does not.
The window is bounded from above by the migration, not by the cluster.

<figure>
<img src="/cap/img/p2-12-third-state.svg" alt="a single database's two schema states beside a cluster's three, the middle one serving traffic from both halves">
<figcaption><b>Figure 2.12.1.</b>
A single database has one schema before a migration and one after it. A cluster
has a third state between them, and it lasts as long as the roll: some nodes on
the new shape, some on the old, application traffic served by both. The window
cannot be removed, and shortening it does not make an incompatible change safe.
</figcaption>
</figure>

## DDL does not travel on the replication path, and must not

Part 1's write path cannot be borrowed, and the reason is structural.
Replication carries row changes between nodes that
already agree on a schema. A DDL statement pushed down that path would arrive as
data rather than as structure - there is no row in `CREATE INDEX`. A migration
is therefore not a cluster write but a second distributed protocol beside the
first, over gRPC rather than through the WAL, and the integration's own
documentation states it as what the integration is *not*.

Because DDL is not replicated, one `ALTER TABLE` on one node *is* a divergence,
which is how the schema-gate test stages one. And `sge migrate` run by hand
stays one node, one database, no roll.

## A roll is a row, one deploy per node, and the leader last

The mechanism is chapter 13's; its shape is what the rest of this chapter
argues from. An operator inserts a `yt:roll` row into
`sge_history` on any node - the leader is not required - and that node is the
roll's origin. Each node then applies the version with an ordinary `sge` deploy
against its own database, keeping its own history rows; no node reads another's
rows or needs another's credentials. The order is the origin first, then the
followers, the leader last, because a leader taking DDL locks is the node whose
stall costs most, and by the time it is reached the change has been proven on
every follower. And the roll is serial rather than parallel on purpose: every
node not migrating is up and serving, and a failure halts with a *known* number
of nodes migrated rather than an arbitrary one.

That much is **shipped**, and **tested** end to end by the nightly's
`38_sge_worker.sh`.

Each node's deploy is the tool's ordinary one, with the tool's ordinary
dependencies: `sge` executes scripts through the `psql` client, and a git source
through `git`, so both must be on every node, and the local worker runs on its
own thread because that call blocks. The worker refuses to start a roll while
another is in progress or abandoned.

Telling every node together - all at once - is a setting rather than a way
around the compatibility rule: the schema is still mixed, for a shorter time,
and what it shortens is the interval during which writes fail. What it gives up
is the serial roll's known number of nodes migrated at a failure: a bad
migration reaches all of them, and a failure stops nothing.

Nothing undoes an applied version. The tool offers transactional rollback inside
a script; there is no down migration, so after a roll that succeeded and was
wrong the only move is a new forward version. That is also why a roll halts
rather than carrying on: a schema present on half the cluster is strictly worse
than a migration that failed cleanly.

*Example: `ex/p2/12-roll/`.*

<figure>
<img src="/cap/img/p2-12-roll-order-and-halt.svg" alt="a serial roll from an operator's row, origin first and leader last, halting with a known number of nodes migrated">
<figcaption><b>Figure 2.12.2.</b>
A roll is a row plus one ordinary deploy per node: the origin first, the
followers next, the leader last, one node at a time. The order is why a halt is
recoverable - the leader is untouched, and the operator knows exactly how many
nodes carry the new schema.
</figcaption>
</figure>

## Replication is stricter than reading, and that is the cluster's difference

Backward compatible, in the ordinary sense, is a statement about *reading*: old
code runs unchanged against the new schema. On a cluster replication is
stricter. A row carries every column of the node it was written on, and **a
member never drops a column it does not have** (decided 2026-10-12, strict). So
once a node has the new column - even a nullable one the application never sets -
a write there reaches members without it as a statement naming a column they
lack, they refuse it, and the write fails with `party short` or `no response
from any nodes`. A write originating on a node that has not migrated names only
columns every member has: it commits, and replicates to the migrated nodes too.
That asymmetry is the whole of the mixed window's behaviour, and chapter 12 is
backward compatibility at the length it deserves.

Two things hold, and they are what make the window survivable: a failed write
leaves nothing behind on any node, and nothing fails once every node has the
change. Both are **tested**. `32_schema_change.sh` records the id of every write
that failed during a roll, then asserts that no node holds a row for any of
them, and that none failed more than thirty seconds - one write's timeout of
slack - after the roll ended.

What no source publishes is the magnitude: how many writes fail across a real
mixed window, as a share of the offered load. And one obligation is left with
the operator - for the length of a roll, either pause writes to the changing
table or let the application retry. No cluster-side quiesce of a single table
exists today. A forced roll with writes to the changed tables paused is
**design**, decided 2026-12-01 and nothing of it built, in the same change
request that would relax the strictness rule itself: a member that has not
migrated would drop a column the roll's diff names as new, while the row holds
that column's default or NULL. Both belong to the reserved rollout chapters.

*Example: `ex/p2/12-mixed-window/`.*

<figure>
<img src="/cap/img/p2-12-write-asymmetry.svg" alt="a roll's four steps against which origins commit and which are refused, the failures all on the migrated side">
<figcaption><b>Figure 2.12.3.</b>
Backward compatible is a statement about reading; replication is stricter. Once
a node has the new column, a write there names it and the members without it
refuse, so the write fails - while a write from a node that has not migrated
names only columns every member has, commits, and reaches the migrated nodes
too.
</figcaption>
</figure>

## Two categories are safe, and the third breaks both halves at once

Every migration rolled across a cluster has to fall into one of two categories.
Either the change is backward compatible, so old code runs unchanged against the
new schema, or the application is schema-adaptive, handling both shapes - and
then that code is deployed **before** the migration, never with it. Anything
else is not a roll, and chapter 12 carries both lists.

The third case is the cluster-specific part. On a single database an
incompatible migration breaks the old code, and the mitigation is to deploy the
new code straight after. On a cluster the same change breaks the nodes that have
not migrated *and equally* the ones that have - the unmigrated because the
structure they are asked about no longer exists, the migrated because their
writes now name something their peers refuse. Both halves are wrong at once, so
no deployment order rescues it, and the classification gates the start of the
roll rather than appearing in a release ticket.

`sge` cannot make that classification, and the documentation says so in those
words: whether a column is still read is a fact about application code, not
about the database. So the obligation sits outside the tool, and the subsystem
states it as an invariant for an agent working unattended: never assume a
migration is backward compatible, and if you cannot show it falls in category
(1), say so and stop.

Nothing on the plan-review-apply path carries that verdict today, which is a
recorded gap: a reviewer sees a contract step that reads like any other
statement, and no history row, plan digest or config field records the category a
change was declared to be. A verdict taken from the schema rather than from the
script is **design**, decided 2026-12-01 - the schema a migration leaves diffed
against the schema before it, the diff carried on the roll's row, an incompatible
roll refused unless forced - with `sge diff` and its rule set shipped in `sge`
2.6.0, published 2026-12-02. The half no diff answers stays where it was: whether
a column is still read is about code.

## Expand and contract is three rolls, and a rename is never a rename

The standard way out is three rolls, each individually safe: add the new column
alongside the old, deploy code that writes both and reads new with a fallback to
old and backfills, then drop the old column once nothing reads it, which is
backward compatible by then because the column is genuinely unused. A rename is
expand and contract with a copy in the middle. It is never a rename.

The contract step is always an explicit versioned script (`V...sql`), never a
declarative YAML schema, and both reasons are properties of the shipped system:
SchemaGuard's YAML only adds and amends, so a declaration cannot express a drop,
and the schema gate holds a column that one node still has out of comparison
until the drop has rolled everywhere, which is the next section working as
intended. Chapter 12 has the walkthrough, and the replication defect that a
contract step once exposed on every node at once.

*Example: `ex/p2/12-expand-contract/`.*

<figure>
<img src="/cap/img/p2-12-expand-contract.svg" alt="three rolls on one column with a code deploy in the middle, the contract step the only one that can drop">
<figcaption><b>Figure 2.12.4.</b>
Expand and contract is three rolls, each individually safe, and only two of them
are migrations. The middle one is the code deploy, and it comes before the
change it adapts to. A rename is this, with a copy in the middle; it is never a
rename.
</figcaption>
</figure>

## A table whose nodes disagree is held out of comparison

Before any row checksum, the cluster's reconciliation runs a schema gate -
**shipped**, `ytserv/src/state/schema.rs`, listed as S0 in the topology status
summary. It establishes that both sides describe the same columns and the same
primary key before anything else, so a column skew reports as one schema
difference rather than as every row of the table; Part 1 chapter 23 has that
argument from the detector's side.

What it compares is narrow, and cheap on purpose: the cross-node snapshot keeps
column names, types and the primary key. `NOT NULL`, foreign keys, unique and
check constraints, indexes, triggers, functions, views, sequences, grants and
policies are not in it, and that is where a hand-made change on one node hides.
A whole-schema compare by `pg_dump` is tested, so the gap has an answer on
demand; the live gate watches columns and the key only.

The verdict has five values, and only one of them stops anything. `Clear` is the
shapes matching, or the gate being off for that table. `Covered` is a difference
whose every column is already named in `ignore_col`. `Amendable` is a difference
SchemaGuard would amend under the cluster's `sg_migration`. `Unknown` is the
leader not answering, and it is explicitly not a block, because a gate that
failed closed would stop reconciliation cluster-wide every time the leader
restarted. `Differs` is the one verdict that stops the compare - a single match
on it, in `permits_compare`, is the whole of the block. The operator reads the
verdict through `yt_info('W')`, which names the table, the differing column and
a usable `ignore_col` suggestion.

While the gate holds a table, three things are true, and the third narrows the
thesis:

- reconciliation neither compares nor repairs that table's rows; a node of the
  other shape answers that its shape differs and is left out of the round;
- converging the schema clears the gate unaided, within seconds;
- writes to the table are **not** refused by it. `32_schema_change.sh` asserts
  that across a roll under writes: rounds did leave a node of the other shape
  out, no table was left held out afterwards, and the per-node counters show no
  row blocked for writes at any point.

So the consistency a cluster loses while its nodes disagree about a column is
the *check*, not the data path. Rows keep being written and replicated under the
rules Part 1 described; what stops is the machinery that would notice if they
stopped matching. This part's opening page puts it more strongly - that such a
cluster has no consistency left to defend - and that form goes further than any
source here supports, so this chapter makes the narrow claim.

*Example: `ex/p2/12-gate/`.*

<figure>
<img src="/cap/img/p2-12-gate-verdicts.svg" alt="five schema verdicts with only one stopping the comparison, and the write path running straight past all five">
<figcaption><b>Figure 2.12.5.</b>
The gate's verdict has five values and only one of them stops anything. What a
cluster loses while its nodes disagree about a column is the consistency check,
not the data path: reconciliation leaves the table out of the round, and writes
to it keep committing.
</figcaption>
</figure>

## Ordering against ordinary writes, and the claim that it is done

Everything so far has been about shape: which columns exist where. The harder
problem is about order, and it is **not built**.

The design analysis states it in one sentence: ordering against DML is the whole
correctness problem, and it is the one thing a cluster has that a single
database does not. A migration that lands on the wrong side of a subterm does
not corrupt rows - it corrupts their *meaning*, on some nodes and not others. A
column that becomes `NOT NULL` with a default divides the statements that ran
before it from those that ran after, and that division has to fall in the same
place on every node. The cluster already has exactly one total order, and a
schema change belongs in it rather than in a side channel.

The worker does not put it there. Its documentation is explicit that the current
integration does not address ordering against in-flight DML, and it gives the
operating instruction that follows: do not roll a schema change through a
cluster under heavy write load on the tables the migration touches. What a
deeper integration would look like - one WAL subterm per applied migration, the
strongest commit mode, a wait for the applied high-water mark - is **design**,
dated 2026-09-19 in a file headed "Analysis only - nothing here is implemented".
None of it exists, and chapter 17 carries the rest of that status.

Pillar 19 of the product page - *Cluster-ready migrations* - states that each
migration is ordered against ordinary writes on every node of the cluster,
"otherwise the nodes stop agreeing about what their data means", and that it
ships in the package and is configured in the same table. The reason it gives is
the right diagnosis, and the section above is built on it. The pillar makes
two claims, and they do not stand or fall together. The second is accurate: the
roll does ship
in the package and is configured in the same table, which carries the module
`M` row that turns the worker on at all, `sge_history`, `sge_all_at_once`,
`sge_notify_queue` and `sge_role`, with the cluster's `C sg_migration` row
giving the gate its rules. The first is not there. Nothing in the material
supports ordering a migration against ordinary writes, and the subsystem's own
documentation denies it. Where a product claim and a subsystem's status
disagree, this book follows the status: the requirement is real and unmet, and
being configurable is not the same as being ordered.

## Starting a roll takes a database connection, and the history is the record

There is no HTTP way in: starting a roll takes a database connection and an
insert, and the subsystem lists that among what it has **not built**. The
`yt:roll` row is the whole interface, and the same table carries the roll's
progress and its outcome. The live view from SQL is `yt_info('E')`, whose `sge`
row says `off`, `idle`, `rolling` with the node count, or `halted`; any node
will also answer about a roll over gRPC, and `sge info` returns one node's
deployment status as JSON. Reading all of it, and acting on it, is chapter 14's.

Each node's `sge_history` holds that node's part only: the local worker writes
its row with `target` naming the node, and a node reads just the rows naming
itself, so the rows a physical copy brings from the node it was cloned from are
not its own. Scoping a history by checksum per environment is chapter 03's.

The history is also the only record of which nodes carry which schema, and the
rule an operator or an agent must not break follows from that: never mark a
node's row done without having applied to it, because a false entry is worse
than the failure it hides.

## What the nightly proves, and what it does not run

Three scripts in the public topology suite carry this chapter's evidence, and
not in the same way.

`38_sge_worker.sh` is the end-to-end case: twenty-seven assertion groups, in the
nightly, about twelve minutes on the container fixture. It rolls with nodes
killed, paused and cut off beside live writes, and ends with every node on one
schema and every acknowledged write on all of them. That is **tested** in the
strong sense this book uses: shipped, and covered by a public check that runs
unattended. Chapter 17 reads it assertion by assertion.

`86_schema_block.sh` is the gate's own case - five numbered assertions, ten
checks in the run record, in the nightly - and its fifth keeps the other four
honest: an undrifted table beside the drifted one is *not* held, so it cannot
pass against a gate that blocks everything.

`32_schema_change.sh` is the mixed-window case, and its status needs stating
plainly. It rolls a change by hand under a writer cycling through every voting
node, compares every node's schema before and after, and asserts the gate
reporting the window and clearing. And it is **held out of the nightly group
run**, on the owner's call, since 2026-10-12, until a TCP-attached spare node
stops missing rows committed during a roll - its own row-comparison assertions,
on that node - and is run by hand meanwhile. So the rule for writes across the
mixed window is asserted by a script that does not gate a build today. The node
that failure concerns is in the roster and a full member, outside the quorum,
and can never be the PostgreSQL main, so the missing rows threaten no
promotion; they are still missing rows on a copy, which is what this chapter's
thesis is about.

## What follows

Chapters 02 and 03 take the industry standard this subsystem keeps - versioned,
immutable and repeatable scripts tracked by checksum per environment - and the
three script types with their execution order. Chapter 05 is what the generator
refuses to do, and chapter 12 is this chapter's compatibility material at full
length, the breaking-change lists and the dropped-column defect with it. Chapter
13 is the roll mechanism in full; 14 is checking state across every node and
recovering a roll that halted halfway; 15 is how `rppd` server functions declare
the schema version they need. Chapter 17 is what a public check verifies and what
is not wired. Beyond them, two chapters are reserved for restricting a rollout to
the cluster, for checking that nodes and versions are compatible, and for what to
do when they are not - all of it **design** as this is written, and `sge` 2.6.0,
published 2026-12-02, carries the first part of it.

## Examples

Two are **verified**, read off the cluster's own fixtures: the gate's four
readings of a column added to one follower out of band, and a roll started by
one insert and read back node by node, the origin first and the leader last.
One is **simulated** and ran here - the mixed window, one nullable column added
to one member of a party at a time with a write offered from every origin in
between, so the asymmetry is visible. The fourth, expand and contract across
three rolls, is **illustrative**. `ex/README.md` defines the classes.

- `ex/p2/12-mixed-window/` - the write asymmetry at its smallest: one nullable
  column added on one member of a party, a write from each side of the window,
  and the check that the failed one left no row anywhere. From
  `32_schema_change.sh`.
- `ex/p2/12-gate/` - the drift, the report and the clearing: a column added on a
  follower, `yt_info('W')` read there, the table beside it not named, then the
  column dropped and the gate clearing. From `86_schema_block.sh`.
- `ex/p2/12-roll/` - a roll from a row: the insert, each node's history rows as
  it goes, then a deliberate failure and the operator's set-back. From
  `38_sge_worker.sh`.
- `ex/p2/12-expand-contract/` - the three rolls on one column end to end, the
  contract step as a versioned script, and every node's schema compared after
  the drop. From `32_schema_change.sh`.

## Sources

Project material:

- `yt-cluster/sge_worker.md`, 52 K, status header 2026-11-04 at `sge` 2.3.0 and
  `ytserv` 1.20 - this chapter's whole contract, read entire. Its header also
  records the `yt_migrate()` planner and `sge` as a driver over `psql` as
  dropped for the worker, so older text about either is stale.
- `yt-cluster/rdbm.md`, 8.9 K, 2026-09-19, headed "Analysis only - nothing here
  is implemented" - the history row's load-bearing columns, the rule against
  shelling out to a client binary, and the ordering-against-DML argument. The
  cross-environment promotion it reasons from is an idea in that file, not a
  feature.
- `yt-cluster/topology-todo.md` section 1.4 and its summary row - the schema
  gate as shipped, in `ytserv/src/state/schema.rs`, which is also where the
  verdict's five values and `permits_compare` are read from, with
  `only_a_differs_verdict_stops_the_compare` in `schema_test.rs` naming all
  five.
- `yt-cluster-lite/tests/topology/32_schema_change.sh`, whose header states the
  mixed-window write rule in full, with assertions S1 to S9; `38_sge_worker.sh`,
  twenty-seven assertion groups on the roll; `86_schema_block.sh`, five numbered
  assertions, and a header that still calls the verdict three-valued where
  `ytserv/src/state/schema.rs` carries five; `run_a.sh` for the nightly
  membership and the hold of 2026-10-12; `env.sh` for the TCP-attached spare's
  membership; and `PLAN.md` for the ten checks of `86`.
- `sge/README.md` - the tool, the rollback limit and the `psql` dependency.
  `sge/rollout.md`, the rollout change request of 2026-12-01. Its cluster half is
  design; its closing section, *Built in sge (2.6.0, 2026-12-01, published
  2026-12-02)*, is shipped in the tool: the compatibility verdict from a schema
  diff, the forced all-at-once roll with writes paused, and the relaxation of the
  strictness rule. `sge/version.md` line 1 is `sge` 2.6.0, published 2026-12-02.
  `yt/pillars.md` pillars 18 to 20 are the claim side.
- Part 1 chapter 07 (*The schema is not a suggestion*), whose argument this
  chapter moves to a cluster, and Part 1 chapter 23, where the gate first
  appears from the reconciliation side.

To verify before publication: the length of a roll, and so of the mixed window,
on a cluster of a stated size, which no document gives; and the rate and count of
failing writes across it, which the mixed-window script asserts the behaviour of
without publishing numbers. Whether that script is back in the nightly group run,
and whether the TCP-attached spare's missing rows have been resolved or
reclassified. The version skew, which is two: `sge/README.md` documents 2.4.0
features beside 2.3.0 image tags, and `sge/version.md` is three minor releases
ahead of the integration document at 2.6.0. Whether the author stands by the
stronger form of this chapter's thesis, which this part's opening page states and
this chapter narrows, and whether pillar 19 and that page are corrected or
restated. And the industry comparison a working engineer expects at the part's
opening - Flyway and Liquibase's documented behaviour, PostgreSQL's `ALTER TABLE`
lock levels, gh-ost and pt-online-schema-change - which this part's sources do
not carry.

<!-- nav -->
*[&larr; 2.11 Backward compatibility: the rule that matters](11-backward-compatibility-the-rule-that-matters.md) &middot; [up: Part 2](00-part.md) &middot; [2.13 Rolling across the cluster &rarr;](13-rolling-across-the-cluster.md)*
<!-- /nav -->
