# 28-one-feeder - one feeder is right for a replicated table and silent data loss on a sharded one

**Class: Illustrative** - `one-feeder.sh` needs a cluster and a readable
analytical store. **It was not run for this book**, because the authoring machine
has neither. Its run instructions are intact. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** `NODES` and `OLAP_SQL` - without the second, nothing runs, because
every measurement here is at the store. Phases 2 to 4 need `FEED_ON_CMD` and
`FEED_OFF_CMD`; the chapter calls this a node-level switch and **prints no
surface for it**. `TBL_REP`/`CFG_REP` and `TBL_SHARD`/`CFG_SHARD` are two tables
with two placement rules, which is the comparison the directory is for.

**Chapter:** 1.28, *Data flow: sources and destinations*
**Supports:** §The analytical side, and three choices worth stealing - the
node-level switch, the bounded queue, and the store definition as a
configuration row; §One boundary, enforced in both directions, for why the queue
drops; §Where the argument fails, for the chapter's own verdict on the gap.

## What it tests

### The finding, which is an inference the chapter leaves to the reader

> A **node-level switch** decides whether this node feeds the analytical store,
> so one node can be designated the feeder rather than every node duplicating the
> same write.

*Reasoning.* "Rather than every node duplicating the same write" is only true
when more than one node holds the row. Put that beside the previous section's
"they fire on rows **this node has locally committed**" and four cases fall out,
of which the chapter discusses two:

| placement | feeders | at the store |
|---|---|---|
| replicated | every node | `N` copies of each row. The switch is the fix |
| replicated | one | exactly one copy. **Correct** |
| sharded | every node | exactly one copy of each row - **already correct without the switch** |
| sharded | **one** | **only that node's shard arrives.** The rest of the table is silently absent |

The fourth row is the finding. Designating one feeder is the documented advice,
and on a sharded table it is a **data-loss configuration** - and every property of
the loss makes it hard to notice:

- every row that arrived is correct
- no error, no warning, nothing failed
- the store has no way to know how many rows it should hold
- the shortfall is **stable**, so it does not look like a backlog
- turning more feeders on fixes it, which makes it look like a capacity problem
  rather than a configuration one

The remedy is to feed from every node, which on a sharded table produces no
duplication at all - so the switch's purpose does not apply there, and leaving it
on is both correct and easier to reason about.

### Why this directory and `ex/p1/28-commit-as-event/` cannot be read apart

*Reasoning.* A low store count in that directory's phase 3 is **either** this
configuration working as designed **or** this configuration quietly dropping most
of the table, and the table's placement rule is the only thing that decides
which. Each directory's pass is the other's failure in isolation, and neither can
be turned into a monitoring check alone.

### Phase 1 insists on two facts, and a reader will skip the second

A count at the store is *(rows held by feeders)*, and **both factors are
configuration**. *Reasoning:* reading the count without both the feeder set and
the placement rule is reading one number of a product, which is how the fourth
row of the table above goes unnoticed.

### The bounded queue: the absence of a signal is the result

> that queue is **bounded at ten thousand rows and drops rather than grows**. A
> sink that grew would eventually apply back-pressure to the transactional path,
> which is the thing the sink exists to stay out of.

Phase 5 overruns it and measures the shortfall. *Reasoning, and it is the phase's
whole point:* the shortfall is the **expected behaviour**, so measuring it settles
nothing by itself. The result is what happens next - looking for any signal that
rows were dropped and finding none:

| where to look | what the book says |
|---|---|
| the writing session | nothing. The insert succeeded |
| the node's log | unknown - whether a drop is logged, at what level, once or per row, is not stated |
| a counter | no surface is named |
| the store | nothing. It holds what it was sent and has no notion of what it was not |

The chapter agrees with this in advance, and it is the harshest thing it says
about itself:

> the dropping queue is correct and lossy... **this chapter cannot tell you how a
> consumer learns that happened, which is a worse gap than the loss itself.**

So **a run that reports the shortfall and stops has measured the loss and missed
the finding.**

### Phase 6's fifth state is the one the chapter does not name

> edit it once, and every node's store picks up the change **without a restart**,
> with the per-node outcome readable as **written, unchanged, refused, or off**.

Four named outcomes is an unusually good surface, and it makes a real assertion
possible: after one edit **every** node must report one of the four, and the *set*
of reports is the test. *Reasoning:* `unchanged` is worth distinguishing from
`written` precisely because a node reporting `unchanged` when the value did change
is not reading the row at all. And the failure state is the fifth one - **a node
that reports nothing** - which is the only one the chapter does not list.

## How to run it

```sh
export NODES="host-a host-b host-c" OLAP_SQL="..."
export TBL_REP=rep CFG_REP=... TBL_SHARD=shd CFG_SHARD=...
export FEED_ON_CMD="..." FEED_OFF_CMD="..." QUEUE_MAX=10000
./one-feeder.sh
# read it beside ex/p1/28-commit-as-event/
```

Phase 5 writes three times the queue bound as fast as it can. **On a shared
cluster that is a load test nobody asked for.**

## What to look for

**Phase 4's three counts: distinct cluster-wide, at the feeder, at the store.**
The store matching the feeder rather than the distinct count is the finding.

**Phase 2's multiplication**, and that every duplicated row is individually
correct.

**After phase 5's shortfall, whether anything anywhere said so.** That is the
result.

**In phase 6, that every node reported something.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot read the feeder switch.** The chapter names a node-level switch and
prints no surface, so phase 1 reports reachability rather than state and phases 2
to 4 depend on commands supplied from outside.

**Without the switch commands, phases 2 to 4 are not a comparison.** They would
run three times with one configuration and print three identical results as if
they were one - which the script says rather than letting it happen quietly.

**Nothing here is measured in the chapter's sense.** "This book has no numbers
for any of them under load - not the dispatch cost, not the analytical insert
rate, not the blob upload." Phase 5's shortfall is a correctness observation that
happens to involve throughput, and its size depends entirely on the lab.

**It cannot establish whether a drop is logged.** The book does not say, so phase
5's most important question has to be answered by looking rather than by
asserting - and if the answer is "nothing", that is a finding about the product,
not about the run.

**Phase 6 stops at the definition and does not touch the secret.** "The secret
that goes with it lives in an encrypted configuration row, and Part 3 owns that
subject", so the phase is deliberately not extended into reading or writing one.

**It says nothing about the other three destinations.** The stored function, the
key-value surface and the queue are `ex/p1/28-commit-as-event/`'s, and the feeder
switch is described as applying to the analytical store specifically.

## Source

Chapter 1.28, *Data flow: sources and destinations* - §The analytical side, and
three choices worth stealing; §One boundary, enforced in both directions;
§Commit is an event, for *rows this node has locally committed*, which the
finding depends on; §Where the argument fails. Chapters 1.20 and 1.21 for the
placement rules that make the four-case table. `ex/p1/28-commit-as-event/` is the
other half of the measurement; `ex/p1/25-log-on-change/` is where phase 5's
search for a signal belongs; `ex/p1/25-counted-no-op/` is what phases 2 to 4
become without the switch commands. The evidence tags for every claim the chapter
makes are in `p1/28_status.md`.
