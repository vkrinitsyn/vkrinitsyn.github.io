# 24-different-entities - one configuration, two write shapes, and nothing was turned off

**Class: Illustrative** - `entities.sh` needs a cluster. **It was not run for
this book**, because the authoring machine has no cluster, no container
runtime and no local PostgreSQL. Its run instructions are intact, so running
it is a matter of having the lab rather than of writing anything new. **No
output is shown in this directory**, and the reasoning below is marked as
reasoning wherever it is not something the chapter states outright.
**Requires:** two or more nodes, `NODES` and `TBL` in the environment, and one
encoded rule - `CFG` - placing entities in **different** boundaries by their
entity key, at a level that defends a cross-boundary constraint. `TRACE_SQL`
is optional and is the difference between evidence and timings.

**Chapter:** 1.24, *Two-phase commit, and when it earns its price*
**Supports:** §When it earns its price - the table's second row, that writes
to different entities need nothing between them and the party is derived per
statement; §The cheapest two-phase commit is the one that never runs.

## What it tests

### The claim is structural, not a speedup

> | writes to different entities | nothing between them | the party is derived
> per statement, so "two participants" is a computation, not a deployment -
> chapter 19 |

*Reasoning.* That is not "a per-entity workload is faster because it skips a
step". It is that there is no step to skip. The party is computed from the
rows a statement touches; when those rows live on one node the party is one
node, and a two-phase commit over one participant is not a distributed
decision at all.

So the experiment is a **shape** comparison with everything else nailed down:

| | phase 1 | phase 2 |
|---|---|---|
| transaction touches | entity 1 **and** entity 8 | one entity |
| participants, derived | two | one |
| table, rule, level, node | identical | identical |
| statements issued | two `UPDATE`s | two `UPDATE`s |

Both transactions do the same amount of database work. The only difference is
where the rows live.

### The thing that did not happen is the finding

*Reasoning, and it is why this directory is separate from `24-transfer`.* No
configuration changes between phase 1 and phase 2. The rule is written once in
phase 0 and never touched again. So if phase 2 pays nothing, it is not because
the protocol was turned off for it - it is because there was nothing for the
protocol to do.

That distinction is the difference between a tuning knob and a derivation, and
it is why the chapter cites chapter 19 here rather than chapter 16. A knob
would mean an operator has to know which tables to set; a derivation means a
workload that is already partitioned by a business entity pays nothing without
anybody deciding anything. The book's whole argument from chapter 02 onwards
rests on the second reading.

### The pair, and why neither half is enough

| directory | varies | holds fixed |
|---|---|---|
| `24-transfer` | the configuration | the write shape |
| this one | the write shape | the configuration |

*Reasoning.* One alone is ambiguous. Varying only the configuration shows the
level has a price but not that the price follows the write; varying only the
shape shows that shape matters but not that the level is what prices it.
Together they are the chapter's sentence - the price is a property of the
table you turned it on for, and of the write you actually issued.

### Why the timing is the weaker half

*Reasoning, and it is stated plainly in the script.* A faster per-entity run is
consistent with the two phases being absent, and equally consistent with
better locality, fewer lock conflicts, or a warmer cache. A structural claim
wants the **party size**, not a stopwatch - which is what `TRACE_SQL` is for.
Without it the run has timings and no direct evidence, and the script says so
in phase 4 rather than letting a ratio stand in for a mechanism.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=orders ENTITIES=8 N=400
export CFG=...              # entities in different boundaries, by entity key
export TRACE_SQL="select ... party size / prepare+commit counts ..."
./entities.sh
# then drop the table and remove its yt_config row - it does not clean up
```

`TRACE_SQL` is opaque because chapter 24 says the party is derived per
statement and chapter 19 is where the derivation lives, but **no surface for
reading a derived party is printed in this book.** That gap is the reason
phase 4 has a paragraph about what the timings cannot establish.

## What to look for

**The party size in the trace: two in phase 1, one in phase 2.** With the
prepare and commit calls present in the first and absent in the second. That
is the claim, observed.

**The ratio between the two elapsed times**, not the absolute values - both
include a `psql` start-up per transaction, which is large and identical in
both columns.

**That no configuration row was written between the phases.** It is the
premise of the whole comparison, and it is visible in the script rather than
in the output.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**Without `TRACE_SQL` it settles nothing structural.** This is the honest
limit of the directory: the interesting claim is about how many participants
were derived, and a shell script timing `psql` invocations cannot see that. A
run without the trace should be reported as timings, not as a confirmation.

**It cannot reproduce the chapter's measured speedups.** The +27% and +34%
figures belong to `24-skip-complete`'s subject and were measured back to back
under the chapter's own conditions with a real client. A loop of `psql` calls
is dominated by process start-up.

**One boundary crossing, chosen by hand.** Entities 1 and `ENTITIES` are used
because they are the pair most likely to fall either side of a hash or range
split. Whether they actually do depends on `CFG`, and the script cannot verify
it without the trace - so a phase 1 that accidentally stayed inside one
boundary would look like a fast crossing run and quietly ruin the comparison.
That is the single most likely way to get a misleading result here.

**And it says nothing about contention.** Both shapes run single-threaded on
purpose, so that the difference is the derived party and not lock behaviour.
The concurrent case is `24-transfer`'s.

## Source

Chapter 1.24, *Two-phase commit, and when it earns its price* - §When it earns
its price; §The cheapest two-phase commit is the one that never runs. Chapter
1.19, *Virtual dynamic partitioning*, for the derivation that makes "two
participants" a computation. Chapter 1.02, *The workload is already
partitioned*, for why this case is the common one rather than the lucky one.
Chapter 1.16 for the per-table level, which this directory deliberately does
not change. `ex/p1/24-transfer/` is the opposite comparison and the two are
meant to be read together. The evidence tags for every claim the chapter makes
are in `p1/24_status.md`.
