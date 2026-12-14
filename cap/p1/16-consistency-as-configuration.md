---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "16"
order: 116
title: "Consistency as configuration"
permalink: /cap/1/16-consistency-as-configuration/
---

# 16. Consistency as configuration

> This is the chapter the rest of the part exists to make readable. Consistency
> here is not a mode the cluster is in; it is a row per table, and the row
> decides who must commit before the client is answered, what recovery will
> later treat as valid data, and which conflicts are refused rather than
> merged. This chapter is the field list, the refusals by SQL state, the three
> runs a wrong combination cost, and the one field that was configurable for a
> year and did nothing.

## What a level is, and where it lives

A table's settings are one row. The module is `A`, the name is the table's
`schema.table`, and the value is an encoded `CfgTabl` - a protocol-buffer
message, base64 in a text column, which is why the examples in the test
documents look like `CggSAhACGgIQAQ==` rather than like SQL. Three things write
it: `yt_setup` when a table is registered, with the replication trigger
suppressed, on every node; the operator's terminal interface; and a move job,
inside a cluster transaction, when a reshape flips a table's placement.

Two properties of that row matter more than any individual field.

**It lives in the table's own database.** Cluster-wide configuration - the
roster, the keys, the cluster knobs - lives in one catalog database, because a
term, a leader and a WAL are per node and per-database copies could only
disagree. Table configuration cannot be centralised even in principle: the
function that writes it is a PostgreSQL function, and a PostgreSQL function
cannot write across databases. So `yt_setup` in database B writes B's own rows,
and the key says *who am I* while a separate field says *where is my data*.

**It is sparse, and resolution happens at read time.** A field that is not set
in the row is not "off". The effective value is the first of these that is
present: the table's own row, then the database's override, then the catalog
default, then the compiled-in default. Change `def_sql_timeout_sec` in the
catalog and every table that never set `timeout_sec` changes with it, with no
row rewritten anywhere.

That second property has a sharp edge worth stating before the field list. A
table whose stored `timeout_sec` reads `0` is not a table without a timeout; it
is a table timing out at whatever the default resolves to today. Reading the
stored row tells you what was *written*. Only `yt_info('a:<table>')` tells you
what is *in effect*, and the difference between those two sentences has cost
real debugging time - including one setup whose settings never took effect on
one node at all, which a Jepsen build found and chapter 25 counts.

<figure>
<img src="/cap/img/p1-16-resolution-chain.svg" alt="the four places an effective value can come from, and the one query that shows which one it came from">
<figcaption><b>Figure 1.16.1.</b>
The four places an effective value can come from, and the one query that shows
which one it came from.
</figcaption>
</figure>

## The five commit levels

The commit level is one small message: a mode, and a node count that
parameterises it. The count includes the originating node itself, and a count
of zero means it was not configured rather than meaning zero nodes.

| level | who commits before the client is answered | what the other nodes get | what it refuses |
|---|---|---|---|
| **none** | nobody - synchronisation is skipped even though the trigger fired | nothing; the table is registered and not replicated | nothing |
| **nodes**, count 0 | the origin alone | the write by asynchronous apply | a write of a row another source also writes - see below |
| **nodes**, count *n* | *n* nodes in all, the origin among them | the rest by asynchronous apply | a commit that cannot reach *n*-1 others |
| **half** | a majority of the cluster's followers, Spares not counted | the rest by apply, and by pull after a restart | a commit that cannot reach a majority |
| **all** | every node that is online at that moment | - | a commit that cannot reach every online node, and any party below a majority of the node set |

Four details that are easy to get wrong and expensive to get wrong.

**The count is a parameter on every mode, not only on `nodes`.** `half` with a
count below half uses half; `all` with a count of zero uses the maximum.

**`all` means every node online now, not every node configured.** This is the
author's rule and it is deliberate: "safe node restart is normal, when node
went off, and cluster size shrinking, so all means all current online". A node
that is Down takes no slot, the cluster runs smaller while it is off, and the
node catches up before it takes a party write again. It is floored, though:
never below a majority of the node set, or a leader cut off with a minority
would happily commit to itself alone.

**`half` and `all` treat an absent node differently.** `half` is half of the
cluster - a Down member still counts in that denominator, which is what makes
`half` a durability statement rather than a liveness one - while Spares are
excluded from it, because a node still copying tables cannot usefully answer.
`all` is the online set. A reader who assumes both mean the same denominator
will mis-predict both latency and refusals.

**`nodes` with count 0 is not "no replication".** It is strong on write and
eventual on read, as chapter 15 described: the origin commits alone, the peers
receive the write asynchronously, and a peer serving a stale read still blocks
before writing those rows. The honest framing from the measurements is three
writable nodes at 388 tps against one writable node at 227, not "durability
traded for speed".

*Example: `ex/p1/16-levels-side-by-side/`.*

<figure>
<img src="/cap/img/p1-16-five-levels.svg" alt="five rows of nodes, with who acknowledges and who applies later, drawn to the same scale as chapter 14's stages">
<figcaption><b>Figure 1.16.2.</b>
Five rows of nodes, with who acknowledges and who applies later, drawn to the
same scale as chapter 14's stages.
</figcaption>
</figure>

## The two questions a level answers, and the one it does not

A level answers **who must commit before the client is answered**. That is the
part everyone expects, and it is the part chapters 14 and 18 price.

It also answers a second question, which nothing in the field's name suggests:
**what recovery treats as valid data.** When a transaction's outcome is lost -
a gap, in the vocabulary of chapter 23 - the rule for deciding it comes from
the configuration of the tables it wrote. Under `all` or `half`, the data must
be on every node or on a majority, so a gap that a majority does not hold is
not valid data and is rolled back. Under a single node or one-more, that node
is the source of truth for the transaction and its copy decides. The level is
therefore a statement about truth as well as about waiting, and an operator who
sets `nodes=0` for speed has also said "this node's copy is authoritative for
rows it originates".

What a level does **not** answer is who may read. There is no read side to this
configuration at all, which is chapter 15's subject and chapter 15's measured
result.

## A transaction takes the strongest level of its tables

One transaction, two tables, two levels: the transaction runs at the stronger
of them. This is not a detail of the implementation; it is the rule a gap's
outcome follows, and it was written into the system after a Jepsen run
committed nothing at all for 300 seconds.

The consequence for schema design is immediate and often missed. Writing one
telemetry row inside a ledger transaction does not get telemetry's cheap level;
it gets the ledger's expensive one, for both rows, for that transaction. The
cheap table's configuration is not a discount that applies statement by
statement - it is a ceiling that the strongest table in the transaction raises.

So the rule for an application is the same one chapter 18 will give for
latency: keep the long cheap writes out of the short expensive transactions.
Not because the cluster forbids mixing them, but because mixing them prices
everything at the maximum.

*Example: `ex/p1/16-strongest-wins/`.*

<figure>
<img src="/cap/img/p1-16-strongest-wins.svg" alt="two tables, two levels, one transaction, one price">
<figcaption><b>Figure 1.16.3.</b>
Two tables, two levels, one transaction, one price.
</figcaption>
</figure>

## Sequential consistency is a different axis

The commit level says *how many*. Sequential consistency says *which*, and what
happens when two writers meet. It is a three-valued field, and it was a boolean
until a lease mechanism needed a third state.

| value | what it does |
|---|---|
| **off** | different rows may be applied in any order relative to each other. A write may take the merge path below |
| **on** | the same set of nodes is chosen for this table's writes - except under `nodes=0` or none, where there is no set to choose - and a conflicting commit is refused: `55409`, or `40001` where a retry would merge onto the other write |
| **on, with leases** | sequential consistency, plus the heuristic pre-check-in leases of chapter 18 for this table |

The third value is where the ordering of the two axes stops being arbitrary.
A lease lets the holder mint subterms locally instead of asking the leader,
which is how chapter 18 turns 2500 µs of check-in into 650. The leader's
conflict scan therefore never sees those writes - and that is only sound where
conflicting concurrent writes are *rejected* rather than merged. Leases
consequently sit above sequential consistency rather than beside it: the
cheaper path is available only to tables that have already said they refuse
conflicts.

With sequential consistency off, there is a faster path for a narrow case: if
the set of changed fields matches the table's configured merge rule, the update
runs its two-phase commit on the non-intersecting nodes to go faster, and the
other nodes receive the patch after the target nodes have committed. The level
is not part of the condition: the merge runs under `half` and `all` as well,
and only its asynchronous variant, `merge_async`, needs `nodes` with a count of
one or more. Where the path does not apply, a conflict is `55409` - or `40001`,
when a retry would merge onto the other write. This is the one place in the
system where concurrent writes to one row are merged rather than refused, it is
opt-in per table through a separate merge field, and Part 4 is where the merge
itself is described.

The guarantee the merge rests on is exactly the one this path needs:
`Base + patch_A + patch_B` equals `Base + patch_B + patch_A` whenever the two
patches are **disjoint**, and the later patch is refused when they are not.
For a `jsonb` column the server computes the changed paths in its own code. The
published library `diff_doc` (`diff-doc-rs`), which states the same law as its
guarantee, does the work only for array changes by position, for BSON
documents and for the schema gate - so it is the piece of the machinery a
reader can go and run, not the whole of it. Either way, "the set of changed
fields matches the table's configured merge rule" is, underneath, *these two
patches do not touch the same path* - and `55409` is what the refusal looks
like from SQL.

Which is also why the merge is opt-in and narrow rather than a better default.
Whether a write commutes is a fact about the shape of the write and not about
the cluster, and only the schema's owner knows whether theirs does.
[Part 4's chapter on it](../p4/16-commuting-patches-the-row-change-that-blocks-nobody.md) is the theory: a row change
that is transactional and blocks nobody, which is a different idea from a lock
held for a shorter time.

## The field that was configurable and did nothing

The commit level has a twin on the same row: a `wal` level, with the same five
values, documented as "write a log on the nodes ahead of the commit, use when
`cluster_commit` is none". The design is coherent - a table that does not want
a synchronous commit can still want its writes in the peers' logs before the
commit, so a crash leaves the peers able to replay rather than empty.

It never worked. In the measured runs the internal push fired **zero times** in
every configuration, because the field was not wired to anything. Both of the
test configurations that read `wal=half` in their labels were in fact plain
`nodes=0` and `nodes=half` with the setting ignored.

This is recorded in chapter 01 as the part's one clean example of a status tag
earning its place, and it belongs in this chapter for a blunter reason. A
configuration field that is accepted, stored, displayed and ignored is worse
than a missing one: an operator who sets none plus `wal=half` believes they
have an ordered log on the peers, and they have nothing at all. Until the field
is wired, the only honest reading of `wal` is that it is not a setting.

*Example: `ex/p1/16-wal-is-inert/`.*

## What else is on the row

The rest of the fields, one line each, with the chapter that owns them.

| field | what it does |
|---|---|
| `timeout_sec`, `aggregate_timeout` | the SQL timeout for this table, falling back to the database default; whether a transaction's tables aggregate their timeouts or take the maximum |
| `merge` | the per-path merge rule for the non-sequential fast path above - Part 4, chapter 17 |
| `recon` | background row reconciliation, off unless a mode is set, so an existing cluster is untouched - chapter 23 |
| `ignore_col` | columns excluded from synchronisation. Marked experimental in the source: switching it at runtime can lose data |
| `filter` | a SQL boolean over the row deciding whether the row participates at all. It must travel with a comparison request, because a filtered-out row is absent by design and a comparison that does not know the filter reads that absence as divergence |
| `db_source` | the database this table's data actually lives in, when it is not the one holding the configuration |
| `az_routing` | which zones receive this table and which may originate writes to it - chapter 20 |
| `shard_cfg` and the placement choice: `reject_outer`, `consume_outer`, `ignore_sign`, `az_node_uuid` | how rows are placed and what a node does with a row it does not own - chapter 21 |
| `on_commit_python`, `on_commit_etcd`, `on_commit_queue`, `on_commit_clickhouse` | what else a commit triggers - chapter 28 |
| `parallel_apply` | lets a receiving node apply this table's subterms in parallel instead of in order |

Two of these have edges worth taking out of the table.

**The ClickHouse sink is insert-only.** An `INSERT` and an `UPDATE` both append
a row, so a table that should keep only its latest version needs the right
engine on the ClickHouse side; `DELETE` and `TRUNCATE` are not propagated at
all, because there is no row to append. A failed push is logged and never
fatal - by the time it runs, the cluster transaction has already committed.

**Parallel apply is narrower than it sounds.** A subterm runs in parallel only
if every table it touches has the flag, and every table one foreign key away
from those - in either direction - has it too. It is optimistic: a miss, an
update matching no row, an insert finding one already there, any SQL error at
all, rolls the subterm back and it is applied again in order. It buys
throughput on independent tables and nothing on a schema whose tables reference
each other, which is most schemas.

## The refusals, by SQL state

A configuration is only as clear as the errors it produces, and these are the
ones an application has to handle. Chapter 03's claim 12 is the frame: a
refusal with a message is a correct outcome, and the application's job is to
route it.

| state | what happened | what to do |
|---|---|---|
| `55409` | a conflict a retry would run over: the row changed underneath this write - a stale premise, not a stale read - or two writers met under sequential consistency, or a merge's two patches touch the same path | re-read and decide again; the refusal is the system declining to lose one of the two writes. It is a changed premise, which chapter 03 routes to the user rather than retrying silently |
| `40001` | a conflict a retry resolves: the retry merges onto the other write, the younger of two in-flight writes of one key gives way, a write arrives with a lower subterm after a higher one committed on that node, the node lacks a committed write it is catching up on, or a `55409` is rendered as a serialization failure because the delta setting is on | retry - the same code path the application already has for single-node PostgreSQL |
| `55000` | the row is under repair: a divergence was detected and the leader has blocked it cluster-wide so the difference cannot grow | wait; it is re-checked every minute and released when the copies agree. Chapter 23 |
| `0A000` | a savepoint or an `EXCEPTION` block tried to roll back part of a replicated write | restructure the transaction - chapter 11's boundary refuses to half-replicate |

*Example: `ex/p1/16-every-refusal/`.*

## Three runs a configuration cost

The configuration fields are not only commit rules; they are recovery rules,
and three Jepsen findings are what taught the project the difference. All three
are public, all three are fixed, and each one is a run that produced nothing.

**`half` with reconciliation off, and a row that drew further apart.** A node
outside the party held one row differently from the rest. Every later write to
that row was a miss on that node - the optimistic apply matched nothing,
PostgreSQL reported zero rows as success - and nothing stopped it or repaired
it. The difference grew for the length of the run. The fix severs the dependency
on the field: every detected divergence now puts the row under repair whatever
the table's `recon` says, the leader blocks the row cluster-wide with `55000` so
the difference cannot grow, and it is re-checked every minute, repaired from a
majority and released once the copies agree.

**A gap nobody held, and a run that committed nothing.** Two subterms issued at
check-in as the faults began were saved by no node. The leader may only roll
back a gap that no node holds once every member has answered without a record
of it - a member that has not answered might be the one holding it - and some
member was cut off, paused or killed for the whole run. The gaps never closed,
and the outdated-table gate held every write to every synced table, even while
a new leader stood with a majority. The fix is the rule stated above: a gap's
outcome follows the strongest configuration among the transaction's tables.

**A gap in flight that held every table.** On a later build, one write a member
held in flight gated every synced table for five seconds at a time. The fix
narrows the blast radius by exactly one step: a gap whose transaction a member
holds undecided gates the rows that transaction writes, not every synced table.
A gap that nobody holds a record of still gates everything, because nobody can
say what it wrote.

The lesson these three share is the one to carry into chapter 17. A per-table
field is not a local decision. It decides what the cluster does with that
table's rows when something fails, and the strongest field in a transaction
decides for all of them.

## Combinations the system now refuses

Two combinations are wrong often enough to be worth guarding, and the system
guards them to different degrees.

**Placement with `half` or `all`.** A table placed by zone or by shard does not
take `half` or `all`, and its holder count must not fall below the configured
minimum cluster size. The reason is that the party for such a table is sized
from the table's *holders*, not from the cluster: a ring-hash table with one
owner under `half` commits on that one owner and no other node acknowledges
anything, while the rest receive the row asynchronously - so the durability the
setting promises does not exist. This is now refused where the row is written,
in the server and in the operator's tooling alike, with the reason and the mode
to use instead. The holder-count rules are warnings rather than refusals, by a
deliberate decision: nothing already running breaks. Every node re-checks on
its reconcile pass, files one warning per offending table, re-files it every
five minutes while it stands, and resolves it when the table no longer breaks
the rule. A row written before the guardrail existed is kept, with an alert,
until an operator changes it.

**`nodes=0` with more than one writer.** The level is safe only where one node
writes the table. A row that two transactions write under it - a network split,
a retry that landed elsewhere - has no right copy to pick: the copy with the
higher subterm, from its own source, wins; the row is blocked on the cluster's
synchronisation until the copies agree, with no new transaction counted as
newer meanwhile; and two writes of the same term and subterm are resolved by
hand. Nothing refuses this configuration, because nothing can tell in advance
how many sources a table has. It is the operator's statement, and chapter 17 is
where it is made deliberately.

## Two nodes is the ordinary answer

Chapter 03 settled the principle and this chapter can now put numbers beside
it. Agreement is needed only inside the transaction's own boundary, which for
almost every table means the origin and one other node - two copies, so that
losing one machine loses nothing. Half the cluster is for the small number of
tables that every node reads and almost nobody writes: the dictionary, the
exchange rate, the feature flag. Every node online is for the case where
conflicting writes must be refused cluster-wide, which is the configuration
Jepsen runs and chapter 15 reports the verdict on.

The price list is chapter 14's and chapter 18's: 2.577 ms at `nodes=0`, 18.257
at `half` with the leader local, 23.6 with the leader remote, against 4.410 for
PostgreSQL's own synchronous replication to two standbys. A table set to `all`
when two nodes would do is not slightly over-configured; it is paying four
remote round trips per transaction for a guarantee it does not need.

## Where the argument fails

**A sparse row that resolves at read time can silently not apply.** The worst
failure this design admits is not a wrong value, it is a value that was never
found. The analysis of the configuration layout records exactly that: the
registration function wrote the row's name with a leading dot, the lookup used
the name without it, and nothing in the tree stripped it - so for every table
`yt_setup` registered, `cluster_commit`, `sequential_consistency`, the
`on_commit` flags, `ignore_col` and `recon` all silently fell back to defaults
while the operator read the row they had written. The class is closed by the
natural key the combined-configuration work introduced, which makes the written
name and the looked-up name the same string. The lesson outlives the bug: in a
system where a missing field means a default, a misfiled row and a correct row
are indistinguishable from the row.

**The configuration interface is a base64 blob.** The project's own
architecture note advertises statements like `SYNCHRONIZE TABLE accounts WITH
QUORUM = ALL`. No such statement exists. What exists is an encoded message in a
text column, written by a setup function, an operator interface or a job, and
read back through `yt_info`. The note describes an interface rather than the
mechanism, and chapter 29 is where the mechanism's real surface is set out.

**`ignore_col` is marked experimental by the source itself**, with the warning
that switching it at runtime may lose data. This book does not recommend it and
cannot price it: there is no measurement of what it costs or of what exactly is
lost.

**`wal` is a field in a published protocol that does nothing.** It is listed
here, it is displayed by the tooling, and a reader could reasonably configure
it. Nothing in the system warns that it is inert.

**No read level, by design and by measurement.** Chapter 15 established that
reads are not on the cluster's path; the corollary is that nothing in this
chapter can be used to make a read stronger. An application that needs a fresh
read has to choose its node or wait for a position, and this row cannot help it.

## What follows

Chapter 17 is the procedure: six table shapes from one schema, worked end to
end, with the level each one gets and the sentence that justifies it. Chapter
18 then takes the most expensive thing in this chapter's price list - the
check-in round trip - and removes it three different ways.

## Examples

Three of the four contain a **simulation** that ran, with its output in the
directory's `README.md`; everything needing a cluster is **illustrative** and
shows none. `ex/README.md` defines the classes.

- `ex/p1/16-levels-side-by-side/` - the five levels in turn, with every node
  asked whether it has the row at each one, and a `SETTLE` knob that is what
  tells `none` apart from `nodes=0`: lower it until `nodes=0` starts showing
  absent rows and you have measured the apply lag, while `none` shows absent
  rows at every value, because at that level there is no later. Then the file
  that matters more, on the chapter's sharpest sentence: the same configuration
  read as a stored row and as `yt_info`'s resolved view, where the second has
  *more fields than the first encodes*. It ends by filing the same encoded
  value under the historically wrong name, on purpose, and **both outcomes are
  results** - refused means the natural key is doing its job and the class is
  closed, accepted means there are now two rows for one table, one of which is
  stored, displayed and never read.
- `ex/p1/16-strongest-wins/` - the ceiling, priced in advance so the
  measurement has something to be wrong against, and one open question closed
  on the way. Writing the ledger row and the telemetry row in one transaction
  comes to 28.947 ms against 20.834 for the same two writes split, and the
  telemetry row - whose own level says 2.577 ms - costs 10.690 ms in there, a
  factor of 4.15. The penalty is `stmt - cheap`: the fixed part cancels, so it
  is 8.113 ms under either leader placement and under any intercept. And the
  intercept `ex/p1/14-statements-not-transactions` could not reproduce turns
  out not to be unstable but **condition-dependent** - solving each round for
  its own fixed part gives 7.567 ms with the leader local, near the stage
  table's 8.16, and 12.910 with it remote, near that example's two fits, and
  the 5.343 ms gap sits inside the 4.50 to 5.92 the book's own checkin
  difference and 9-15% round offset predict. The measurement then tests the
  part arithmetic cannot: changing the *cheap* table's level three times,
  including to `none`, and finding the mixed transaction unmoved.
- `ex/p1/16-every-refusal/` - the chapter's five-state table as code, run
  twice: once as written, once as a reader writes it after skimming - *retry on
  40xxx, 55xxx and 0A000*. That rule gets three of five right, and the result
  is the finding: **both handlers finish four operations and they are not the
  same four.** The naive one finishes a write whose premise had changed, and
  fails the one operation that was going to succeed, because a 5 ms backoff
  cannot outlast a repair that is re-checked once a minute. So the `55000` case
  is modelled by elapsed time rather than by a scripted attempt count, since a
  script would have hidden exactly that. Then the provoking side, where four of
  the five are automatic and `55000` is deliberately **not**: it needs a real
  divergence, and the file gives the procedure, states what it costs, and
  declines to run it.
- `ex/p1/16-wal-is-inert/` - the chapter's evidence is a counter reading zero;
  this adds an independent argument that needs no counter and no cluster.
  A log on the peers has to reach the peers, a hop was measured at 1.46 ms, so
  the configuration labelled `nodes=0, wal=half` costs at least 4.037 ms if the
  field does anything - and it measured **2.577**, one hop *below* the floor for
  the work its own label describes. PostgreSQL corroborates the floor from
  outside the project: its synchronous replication does the comparable work for
  4.410 ms, just above it, so the label as written claims to beat PostgreSQL by
  41.6% while also committing locally. The effect being looked for is 57% of the
  baseline, which makes the experiment easy and its null result worth something -
  and the companion file checks the chapter's four words one at a time, ending
  with `cluster_commit` and `wal` printed side by side: same five values, same
  row, same tooling, and one of them decides nothing.

## Sources

- `yt-cluster/ytcluster-types/protos/cluster.proto` - the per-table message
  with its fields and their documented meanings, the commit-level message with
  its four modes and the count, the three-valued consistency field with its
  note on why leases sit above it, and the reconciliation message's statement
  of why reconciliation is needed at all.
- `yt-cluster/combined-config.md` - the lettered modules, where each kind of
  row lives, the read-time resolution chain, the natural key, and the three
  kinds of row with what each survives.
- `yt-cluster/ytserv/config.md` - the analysis behind the split, the
  impossibility of centralising table configuration, the effective-versus-stored
  problem, and the misfiled-name fault. Dated, and superseded where it
  disagrees with the document above.
- `yt-cluster/az.md` - the placement guardrail: the rule, what the code did
  before it, what is refused and what is only warned, and how the warnings are
  re-checked.
- `yt-cluster-lite/tests/cluster-test3.md` - the inert `wal` field, the measured
  levels, and the single-source caveat on `nodes=0`.
- `yt-cluster-lite/tests/jepsen/findings.md` - findings 29, 37 and 41 with their
  fixes. Public, and fixed before publication.
- `yt-cluster/ytserv/serializable.md` - the author's rules for what `all` and
  `half` count, and the quorum guard every write passes.

<!-- nav -->
*[&larr; 1.15 The read path, and what 'eventual on read' costs](15-the-read-path-and-what-eventual-on-read-costs.md) &middot; [up: Part 1](00-part.md) &middot; [1.17 Choosing a level per table &rarr;](17-choosing-a-level-per-table.md)*
<!-- /nav -->
