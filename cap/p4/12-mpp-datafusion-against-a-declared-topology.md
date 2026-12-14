---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "12"
order: 412
title: "MPP: DataFusion against a declared topology"
permalink: /cap/4/12-mpp-datafusion-against-a-declared-topology/
---

# 12. MPP: DataFusion against a declared topology

> The cluster does not run a query engine. It publishes two things an engine
> needs - how to cut a table into ranges, and which nodes hold it - and it
> hands a server function the address of an engine someone else runs. This
> chapter publishes the contract of each piece: the fields a planner must read
> and the ones it must honour, the stability window that arrives as a number
> rather than a predicate, the strategy a planner must refuse to slice on, and
> the one end-to-end test with the workaround it needed, which is the real
> constraint on the design. The reader should finish able to say what a
> planner over this cluster has to do itself, and which parts of "planning
> against placement" exist today and which do not.

## ytserv supplies the link, not the engine

Chapter 03 introduced `DF`: a `ballista.BallistaSessionContext` that `rppd`
builds on `df_url`, so DataFusion's planning runs in the client, inside the
function. On the cluster side the whole integration is one setting.
`datafusion_url`, a Cluster-scope row, is handed to `rppd` as `df_url`, the
way `clickhouse_url` becomes `ch_url`. Its default is empty, and an empty
value means `rppd` is given no URL and never binds `DF`. A URL that carries a
password is not handed over at all. **Shipped**.

Nothing else is there. `ytserv`'s dependency lock has no `datafusion`,
`ballista` or `arrow` crate, and nothing in the product starts a Ballista
scheduler or executor. **Shipped**, as an absence in the build. `rppd`'s README
states the client side plainly: the `datafusion` cargo feature, the `ballista`
Python package installed with `pip`, and a scheduler address. So "MPP" in YT
Cluster means a published description of the data plus a link to an engine
that the operator stands up, and the parallelism is the engine's.

One exception sits in the language-model path. Its `df` target runs the
`datafusion` Python package in a subprocess on the node, over files the node
copies out, and it reads the same layout this chapter describes. It is local,
one node, and chapter 20's subject.

## Two surfaces, and the field a planner must actually check

Part 1 chapter 28 introduced the handoff: `yt_info('p:<table>[/<n>]')` says how
to cut a table, `yt_info('P')` says which nodes hold it. Chapter 19 of that
part described the layout's format and its tiling rules. What a planner needs
here is the placement row, field by field. One row per synced table, its value
a JSON object:

| field | what it says |
|---|---|
| `holds[]` | each holder: `node` (short uuid), `az`, `host` |
| `writable_az` | the zones the routing rule lets originate writes |
| `shard` | `column`, `strategy`, `outer`, `redundancy`, or `null` |
| `disjoint` | `true` when each row lives on its owner only |
| `filter`, `ignore` | the table's sync filter and ignored columns |
| `db_source` | the database the rows live in, when not the registered one |
| `stable` | `window_sec`, `ts_col`, `stable_before` |
| `complete` | whether this node's view of placement is authoritative |

**Shipped**, and each field's rendering is fixed by a unit test that ran in
the nightly unit suite of 2026-12-04 - **tested**.

`host` is there because a planner needs somewhere to connect, and an address
lives in the node rows, not in the zone map. `holds` answers by zone routing,
not by shard ownership. In `97_mpp.sh`'s run of 2026-12-04, a table sharded
`shard=owner; outer=pin` on seven nodes reports all seven as holders together
with `"disjoint":true`. The two fields have to be read together: `holds` names
who may have rows, `shard` and `disjoint` say that each of them has only its
own. **Tested** as output; the reading is **derived**.

`complete` is the field a planner must check. It goes false in two cases: a
peer that has no address, because it has never answered, and a routing rule
with no zone map behind it, which the cluster does not enforce either, so the
narrowed list would be wrong. With no zone map and no routing rule the cluster
is flat, every node holds everything, and `complete` stays true. **Shipped**.
The reason the flag exists is Part 1 chapter 28's: a scan of a node that does
not hold the table returns zero rows, and zero reads as "no matching rows"
rather than "not here".

## Three config fields a provider must honour, or it lies in one of two directions

A DataFusion `TableProvider` declares a schema and builds a scan from the
projection, filters and limit the engine hands it - DataFusion's own
library guide describes it so. A provider over a YT Cluster table cannot read
the table and stop there, because three fields of its configuration change
what the table means.

- **`filter`** excludes rows by design. A provider that ignores it
  over-reports: rows the cluster never replicates come back in the scan.
- **`ignore`** lists columns the cluster never compares. A provider that
  projects them returns values that may differ from node to node without that
  being a divergence.
- **`db_source`** means the rows may not live in the database the
  configuration row is registered under. The layout call resolves its
  connection against `db_source` when it is set, and reports the result as the
  header's `db`.

All three travel in both surfaces. The layout also folds `filter` into every
partition's `where`, so a planner that executes the predicates as given cannot
miss it; `ignore` it has to apply itself. **Tested**: the unit tests
`filter_and_ignore_travel_so_a_scan_matches_what_replicates` and
`a_table_filter_is_carried_into_every_partition_predicate` ran in the nightly
unit suite of 2026-12-04.

## Stabilised data only: the window is the repair's, not the planner's

Part 1 chapter 28 stated the constraint: the analytical path is for stabilised
data, and the window is published for that reason. What the window is, in
numbers, comes from the repair. Chapter 23 of Part 1 described the skip rule:
a row written within the window is still converging and is not compared. The
plan header's `stable_window_sec` and the placement row's `stable.window_sec`
are resolved by the same rule the repair uses, so a planner and the
consistency checker cannot disagree about what "settled" means:

1. the cluster's `recon_stabilize_sec`, a Cluster-scope setting, when it is
   above zero;
2. otherwise ten times the table's SQL timeout;
3. otherwise ten times its database's default timeout, and then the node's.

**Shipped**. The factor ten is a constant in the repair's code, and the rule
is stated in code comments and in no document read for this chapter.

The reason it matters to a query: rows inside the window may differ between
two holders at the same instant. Two executors scanning two copies at once can
disagree about the newest rows. That is not a wrong row on either side; it is
an inconsistent cut across the cluster, and an aggregate built on it differs
per node and per run. In `95_partition.sh`'s fixture the header reports
`"stable_window_sec":10`.

## The predicate the cluster will not claim

The placement row's `stable` object has room for more than a number. When a
table declares a last-update column, the renderer emits `ts_col` and a
ready predicate, `stable_before`, of the form `now() - interval 'N seconds'`.
Without one it emits the window and two nulls, because "before now minus N"
cannot be expressed without a column to compare. Both branches are fixed by
unit tests, `a_planner_is_told_where_stable_data_ends` and
`without_a_ts_column_the_cut_is_not_claimed`. **Tested**, as rendering.

The one call that renders placement rows on a running cluster passes no
column. So on every live cluster `ts_col` and `stable_before` are null, and
the window arrives as a number the caller has to apply. **Derived** from the
call site; `97_mpp.sh`'s output shows the nulls. The `stable_before` branch is
**not built** as behaviour: nothing configures a table's last-update column
for this surface. And nothing in the cluster applies the window to a scan.
The cluster can say how long rows take to settle; it cannot stop a caller
reading past that.

## `ring_hash` is named so a planner can refuse to slice on it

Part 1 chapter 21 published the two shard strategies and why only one can be
planned against. The surface's part in that is one field. The ring for
`ring_hash` is built from the live member set - the node itself and every
member answering as healthy or as leader - so the property that makes
rendezvous hashing good for storage, that a node leaving remaps only the keys
it owned, makes it unusable for a plan: the same query planned twice can slice
differently. With `az_node_uuid` the column value names the owner, an az, a
node or the cluster, and nothing moves when membership changes. **Shipped**;
the ring's behaviour on removal is **tested** by
`removing_a_node_moves_only_the_keys_it_owned` in the nightly unit suite of
2026-12-04.

So the row names the strategy, and the unit test that fixes it says why in
its name: `ring_hash_is_named_so_a_planner_can_refuse_to_slice_on_it`.
**Tested**. The layout header carries only `"sharded":true`, so a planner that
reads the header and not the placement row knows that the table is placed but
not whether the placement is stable. A ring version pinned at reshape
boundaries would make `ring_hash` plannable; it is **not designed**.

`redundancy` is rendered, and on a running cluster it is always 0: both
configuration spellings normalise to a policy with no extra owners. Part 1
chapter 21 carries what that means for durability. **Derived** from the
policy's constructor.

## The layout handler spawns, because analytics must never block a commit

Part 1 chapter 19 gave the rule. The state machine's request consumer is
strictly serial with the default `parallel_save` of 1 or less, and the layout
runs an `ntile` split over the ordered key, a full index scan. Run inline, it
would hold every cluster commit behind it for as long as it takes. So the
dispatch arm for the layout request runs the work on a task of its own: the
caller waits on its reply channel, the state machine does not. **Shipped**,
and a unit test checks that the layout request, with the other spawned
requests, is answered on its channel - **tested** in the nightly unit suite of
2026-12-04.

It is not the only arm that does this: the copy-position, effective-config
and recovery requests are spawned on the same reasoning, and the commit and
save requests are not.

The cost is stated rather than hidden. The scan is the price the repair's
frame sweep pays, without the per-row hash, and a planner should cache the
layout for the life of a query rather than ask per fragment. No source
measures it.

## The refusals name the fallback

A question the layout cannot serve is answered with a reason and an
alternative, as an `error` row.

- A table with no single integer primary key cannot be range-partitioned. The
  refusal says so and names the slice that still works,
  `abs(hashtext(<pk>::text)) % n = i`, with the caveat that `hashtext` is
  stable only within one PostgreSQL major version, so a mixed-version cluster
  would slice inconsistently - or a scan on one node.
- A table that is not configured for synchronisation on this node is refused
  and pointed at `yt_info('P')`, which lists the ones that are.

Two quieter rules sit beside them. The table name is tail-matched, so
`public.orders` finds `mydb.public.orders`. The default partition count is one
per node the answering node knows of, clamped to between 1 and 4096, and
never more than the table has rows, so an empty table is one partition.
**Shipped**.

`95_partition.sh` asserts both refusals on their text, including that the
first names the `hashtext` alternative. **Tested** in the nightly of
2026-12-04. The alternative itself is **not tested**: no source runs it. The
language-model `df` target meets the same refusal on a composite-key table in
its own suite and reads that table as one partition, carrying the refusal
text into its notes - **tested** in the `llm` suite of 2026-12-04.

## Tiling, executed rather than inspected

Two live checks prove the layout, on the easy shape and the harder one, and
neither trusts the JSON.

`95_partition.sh` seeds 50 rows with ids `i*i*7` - gappy on purpose, because
equal-width slicing looks right on dense ids and fails on real ones - asks for
four partitions and runs each `where`. The four counts are 13, 13, 12 and 12.
The test checks that they sum to 50 and, separately, that the set union of
the four is 50, so a gap and an overlap cannot cancel; and that the counts
are within one of each other, which is what separates `ntile` from slicing by
key width. **Tested**: 12 passed, 0 failed, in the nightly of 2026-12-04.

`97_mpp.sh` does the same over a table sharded `shard=owner; outer=pin` with
2000 rows. It asserts that `yt_info('P')` reports the table with
`"complete":true` and the shard column, that `p:public.mp_t/4` counts all 2000
rows in four ranges, and that four partial sums run at once add up to the
whole-table sum. **Tested**: 13 passed, 0 failed, in the same nightly. Every
partial runs on the leader, against the leader's copy.

## End to end, with the engine standing in the same container

`98_mpp_df.sh` is the one test that puts an engine in the loop. Chapter 03
gave its result and its function's bound check; what belongs here is how the
engine is stood up. The fixture installs the `ballista` wheel from PyPI on
every node, starts a `BallistaScheduler` on port 50050 and a
`BallistaExecutor` on loopback inside each node's container, and probes it
with `select 41+1` before anything depends on it. It then writes
`datafusion_url` for every node, restarts, and reads the value back from the
running configuration rather than from the table, because a setting written
and not loaded would otherwise be blamed on Ballista. A row on an
`on_commit_python` table runs the function, which reads
`yt_info('p:public.mp_t/4')` from inside - a server function is a planner too
- and has DataFusion compute one partial per partition. **Tested** in the
nightly of 2026-12-04, 14 passed, 0 failed.

It reads `p:` and never `P`. It applies the `where` predicates and nothing
from the header: not `sharded`, not `stable_window_sec`, not `filter` or
`ignore`, which the test table does not set. And every executor it reaches is
on the node the function runs on.

## What that test had to work around is the real design constraint

The function cannot hand DataFusion the rows it reads from PostgreSQL. An
in-memory table built with `ctx.from_pydict` fails in Ballista, and the
test's comment records the error, "LogicalExtensionCodec is not provided".
Ballista's documentation explains the mechanism: a plan reaches the scheduler
and the executors in serialised form, and a node the default codec does not
know needs a codec of its own. So the function copies each partition to a CSV
file with `copy_expert` and registers the file, and the executors, in the same
container, open it themselves.

That is the constraint on the whole design, not a quirk of a binding. A
distributed engine needs a source its own executors can reach, and nothing in
the cluster supplies one: no `TableProvider` over the cluster's PostgreSQL,
no shared file location, no codec. **Not built**. The CSV works only because
scheduler, executor and function share a filesystem.

Three more things stand between the test and a deployment.

- A `datafusion_url` with a password in it is not handed to `rppd`, and from
  inside a function that looks the same as no URL: `DF` is absent. Part 3
  chapter 05 has the rule.
- The deb cannot declare a PyPI dependency, so `ballista` is installed by
  hand on every node that may run the function - in the fixture, a 58 MB
  wheel per node.
- The `ballista` package on PyPI, 54.1.0, is classified "Development Status
  :: 2 - Pre-Alpha" by its own maintainers.

## One catalog, and no second one

A DataFusion catalog over the cluster could have grown its own description of
partitions, beside the cluster's. It does not exist. The configuration
protocol has no partition-reference or partition-key messages; what it has is
the shard configuration on each table, in two spellings, normalised once in
`ytserv` into a single policy - column, strategy, outer, redundancy - that the
write gate, the apply path and the placement surface all read. **Shipped**.
One source of truth for which node owns a row, several consumers: the surface
renders the policy the cluster enforces, so the two cannot drift.

What is not there is registration. Nothing exposes a synced table to an
engine's catalog on its own; a function or a planner asks for each table by
name. Whether every synced table should be exposed, or only tables that opt
in, is an open question with no design behind it, and it now carries a
second one: an exposed table also has to publish where it lives. **Not
built**.

## Where the argument fails

**The layout is cut by key range, never by placement.** "Planning against
placement" means the planner is told the placement and joins the two surfaces
itself. Slicing a table along `az_node_uuid`, the dimension that does not
move, is **not built**, and no source shows the join.

**Nothing consumes the placement surface.** No source shows DataFusion
reading `yt_info('P')` or applying the window. `98_mpp_df.sh` ignores both,
and `97_mpp.sh` reads `P` only to assert on it.

**No scan fans out to distinct holders.** Every parallel execution in the
sources is parallel over partitions of one node's copy. In `97_mpp.sh` and
`98_mpp_df.sh` the rows are seeded on every node out of band, with the sync
trigger off, and their owner values name no node, so the "sharded" table is
whole everywhere. The sharding there is configuration, and the tests prove the
layout, not a distributed scan.

**`complete` checks an address, not liveness.** A peer that has answered once
keeps an address, so a node that is down now can still be listed as a holder
with `complete` true. **Derived** from the code.

**There is no measurement.** The three tests assert that partials sum
correctly; none times anything. No source gives the cost of the layout scan,
its effect on concurrent commits, the cost of the CSV extract, or any speed
against a single-node scan.

**No role story for a provider.** No source decides whether a provider reads
PostgreSQL through the service's role or a dedicated read-only one, and there
is no row-level security story for this path. Part 3 has not covered it.

**The fallback is offered and untested.** The `hashtext` slice in the
refusal has no test, and its major-version caveat is stated, not shown.

## What follows

Chapters 13 and 14 go to the edge - SQLite, Turso, the lite node - where there
is no second engine to plan against at all. Chapter 20 is the one consumer of
the layout inside the product, the language model's `df` target, with its
single-node scope and its refusals. Part 2 owns the schema a provider would
read, and Part 3 the access question this chapter leaves open. What would make
the title's strong reading true is a list of things **not built**: the
`ballista` package delivered with the product, a source the executors can
reach, slicing by zone, a ring version for `ring_hash`, and a planner that
reads placement and routes each partition to a node that holds it.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution (`yt-cluster-lite/tests`, PolyForm
Noncommercial):

- `topology/95_partition.sh` - the gappy seed, executed predicates, sum and
  union, the evenness check, both refusals; nightly run `20261204-175924`,
  suite `topology-1` (log of run `20261204-133615`), 12 passed, 0 failed.
- `topology/97_mpp.sh` - the sharded table, `yt_info('P')` and the layout,
  parallel partials on the leader, the out-of-band seed; run
  `20261204-175924`, suite `topology-3`, 13 passed, 0 failed.
- `topology/98_mpp_df.sh` and `topology/98_mpp_df.py` - the wheel, the
  scheduler and executor in the container, the live config check, the CSV
  workaround and its comment; run `20261204-175924`, suite `topology-py`, 14
  passed, 0 failed.
- the `llm` suite of run `20261204-175924` (log of run `20261204-133615`) -
  the `df` target's partition plans and the composite-key refusal in its
  notes.
- `nightly/logs/20261204-133615/unit.log` - the `state::placement::tests`,
  `state::partition::tests` and `state::mod_test` results.

Public (the `rppd` repository): `rppd/README.md` §DataFusion / Ballista
client.

Public (the published essay): *Where Rows Live*, Part 07 "The payoff - query"
and the closing constraint of Part 08.

Internal, read for mechanism and not reproduced: the placement and layout
implementation and its unit tests, the dispatch of the layout request, the
repair's stability window, the shard policy and its ring, the `datafusion_url`
setting and its hand-over to `rppd`, the configuration protocol's shard
messages, the language-model `df` target, and the project's analysis of
DataFusion and Ballista as an MPP layer.

Earlier chapters this one refers to: chapter 03 of this part (`DF`,
`98_mpp_df.sh`'s result); Part 1 chapters 19 (the layout surface), 21 (the
two strategies), 23 (the skip rule) and 28 (the handoff, `complete`, the
stability constraint); Part 3 chapter 05 (a URL with a password).

External: Apache DataFusion, *Library User Guide* - "Custom Table Provider";
Apache DataFusion Ballista, *User Guide* - "Extensions Example"; the
`ballista` project page on PyPI (version 54.1.0, its classifiers).

<!-- nav -->
*[&larr; 4.11 ClickHouse: queues, and the shadow cluster](11-clickhouse-queues-and-the-shadow-cluster.md) &middot; [up: Part 4](00-part.md) &middot; [4.13 Embedded configuration: SQLite and Turso &rarr;](13-embedded-configuration-sqlite-and-turso.md)*
<!-- /nav -->
