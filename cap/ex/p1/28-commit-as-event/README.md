# 28-commit-as-event - the assertion is a sum over nodes, and the same observation is a defect in one directory and the specification in this one

**Class: Illustrative** - `commit-event.sh` needs a cluster and at least one of
the four destinations. **It was not run for this book**, because the authoring
machine has no cluster, no analytical store, no object store and no etcd client.
Its run instructions are intact. **No output is shown in this directory**, and
the reasoning below is marked as reasoning wherever it is not something the
chapter states outright.
**Requires:** `NODES`, `TBL`, `CFG_SINKS`, and at least one readable destination
- `OLAP_SQL`, `KV_CMD` or `FN_SQL`. The script **exits** if none is configured,
because every assertion here is made at a destination and a run without one
observes four successful inserts and nothing else.

**Chapter:** 1.28, *Data flow: sources and destinations*
**Supports:** §Commit is an event - the four destinations and *rows this node has
locally committed*; §The analytical side, and three choices worth stealing, for
the append semantics and the never-fatal send; §Where the argument fails, for
phase 7.

## What it tests

### Finding 1: "locally committed" makes the assertion a sum

> They fire on rows **this node has locally committed**... the shard rule of
> chapter 21 and the zone rule of chapter 20 have already decided what this node
> holds, so a sink sees a correctly filtered stream without knowing that either
> rule exists.

*Reasoning.* On a sharded table no single node's stream is the table, so the
checkable claim is a sum: rows emitted across all nodes equals the distinct rows,
each exactly once. The two failure modes sit either side of it and **both pass a
presence check**:

| failure | what a sampling test sees |
|---|---|
| the sink fired on every holder | `N` times too many - and **every row is present**, so "did row 42 arrive" passes |
| the sink fired on the leader only | far too few - and every row that *is* there is correct, so a sample passes |

The duplicate case is the worse one, because the chapter says an insert and an
update **both append**: duplicates are indistinguishable from updates on the
analytical side **by construction**. There is no way for the destination to tell
them apart, so the count at the source is the only place the question can be
asked.

### Phase 3 and `ex/p1/28-one-feeder/` must be read together

*Reasoning, and it is the sharpest interaction in the chapter.* A low count in
phase 3 may be the node-level feeder switch working exactly as designed. So **in
isolation, each directory's pass is the other's failure**, and neither can be
turned into a monitoring check alone. The script says so at the point of
measurement rather than in a footnote.

### Finding 2: a failed send cannot be seen from the write path

> A failed send is logged and is **never fatal** - by the time it runs, the
> cluster transaction has already committed... which also means a destination can
> silently fall behind the truth.

*Reasoning.* No assertion about a sink can be made at the writing session. Phase 6
has three assertions and only the first two are easy:

1. the insert succeeds
2. the row never arrives
3. **something says so**

Assertions 1 and 2 together describe a working design *and* a silently broken
sink. Only a log line separates them - which makes this phase a dependency on
`ex/p1/25-log-on-change/`, because a once-per-operation result logged below the
production level is no evidence at all, and a failed send is exactly that kind of
result.

### Finding 3: the same observation, opposite verdicts

> A **delete** and a **truncate** do not travel at all, because there is nothing
> to append.

`ex/p1/26-dictionary-down/` phase 5 calls a lost delete the worst of three
failures, because a stale row cannot be found by comparing against the
authoritative side. **Here the identical outcome is the specification**, and the
chapter states the consequence rather than hiding it:

> the analytical side accumulates rows the transactional side no longer has. That
> is an application's problem by design, and the design says so.

*Reasoning.* Two directories, the same measurement, opposite verdicts - and the
difference is entirely in what was promised. That is the only thing that ever
makes an absence a defect, and it is worth one phase to make the pair legible to
a reader who runs both.

### Phase 4's hidden dependency on the destination engine

An update must make the store's row count **go up**. *Reasoning:* if it stayed
the same, something collapsed the rows, and that something is not the cluster -
the chapter says a table needing only the latest version "needs the right engine
on the analytical side to collapse them". So the phase is only interpretable if
the reader knows which engine is in the lab, and the script says to establish
that first.

## How to run it

```sh
export NODES="host-a host-b host-c" TBL=events CFG_SINKS=...
export OLAP_SQL="..."     # at least one destination is required
export KV_CMD="..." FN_SQL="..." BREAK_CMD="..." FIX_CMD="..."
./commit-event.sh
# run ex/p1/28-one-feeder/ as well - phase 3 is not interpretable alone
```

## What to look for

**Phase 3's three counts: per node, distinct cluster-wide, and at the store.**
The relation between them is the finding, not any one of them.

**Phase 4's count rising.**

**Phases 5's counts *not* moving**, twice.

**In phase 6, a log line.** Without it the phase's two passes are worth nothing.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**Nothing here is measured, because the chapter measures nothing.** "The sinks
are shipped as fields and mechanisms; this book has no numbers for any of them
under load - not the dispatch cost, not the analytical insert rate, not the blob
upload." Every phase is a correctness check.

**It needs the encoded rule**, and this book prints no field layout for
`CfgTabl`. The four destination fields are named in prose and nowhere else.

**It cannot read the destinations without being told how.** The analytical store's
schema, the queue prefix's layout and the stored function's record are all
supplied from outside; the chapter describes row-per-line JSON over HTTP and the
etcd protocol on its own port without printing either surface.

**The stored function is barely covered.** "Versioned by checksum, bound to a
table and a topic, given a queue and a priority" is four properties and the
script checks none of them - Part 4 owns the runtime. The one loop the chapter
names, where a function queries the whole cluster through the analytical engine,
needs the engine, which `ex/p1/28-plan-against-it/` records as absent from the
distribution.

**It cannot test the dropping queue.** That is the single most useful measurement
in the chapter and the least covered, and it belongs to
`ex/p1/28-one-feeder/`.

**It cannot define "the analytical store is correct".** Phase 7 is explicit: the
reconciliation of chapter 23 does not check it, the commit levels of chapter 16
do not cover it, and deletes never travel. There is no definition of correct to
monitor against, and a shortfall has at least three innocent explanations.

## Source

Chapter 1.28, *Data flow: sources and destinations* - §Commit is an event; §A
function, not a service; §The analytical side, and three choices worth stealing;
§A standard interface instead of a bespoke one; §Where the argument fails.
Chapters 1.20 and 1.21 for the zone and shard rules that pre-filter the stream.
Chapter 1.16 for the configuration row. Chapter 1.23 for the repair that does not
look at an analytical copy. `ex/p1/28-one-feeder/` is the other half of phase 3;
`ex/p1/25-log-on-change/` is what phase 6 depends on;
`ex/p1/26-dictionary-down/` is the same delete measurement with the opposite
verdict. The evidence tags for every claim the chapter makes are in
`p1/28_status.md`.
