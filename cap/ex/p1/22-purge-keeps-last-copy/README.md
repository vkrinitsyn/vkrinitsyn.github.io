# 22-purge-keeps-last-copy - three reasons a row survives a purge, one of them named

**Class: Illustrative** - `purge.sh` needs a cluster. **It was not run for
this book**, because the authoring machine has no cluster, no container
runtime and no local PostgreSQL. Its run instructions are intact, so running
it is a matter of having the lab rather than of writing anything new. **No
output is shown in this directory**, and the reasoning below is marked as
reasoning wherever it is not something the chapter states outright.
**Requires:** four or more nodes, `NODES` and `TBL` in the environment, two
encoded placement rules naming **disjoint** sets, and - because this book
names none of them - `REPORT_SQL`, `PURGE_SQL` and `JOB_SQL` from the
operator. Phase 6 additionally needs `DOWN_NODE`, `STOP_CMD` and
`START_CMD`. **This is the one script in the tree that deletes rows**, which
is what a purge is; it deletes them only from the table it created itself.

**Chapter:** 1.22, *Changing the shape under load*
**Supports:** §What a move does not do: delete - the whole section: the
no-deletion rule, the narrow definition of stale, the cleanup job that
reports and purges only when asked, the local delete that does not
replicate, and the rule that a purge never deletes the last copy.

## What it tests

### The rule, read as a condition rather than as a reassurance

> A purge never deletes the last copy. A stale row goes only once a **live**
> holder inside the table's scope answers **with the same checksum** for that
> key. A row no other node holds is kept and counted in the job's reason.

*Reasoning.* That is a conjunction - live, and same checksum - so it has
three ways to fail, and the chapter's reassurance covers one of them:

| why a stale row survives | the chapter's words | what it means |
|---|---|---|
| no other node holds the key | **named** - "a row no other node holds is kept" | the rule working as designed; leave it |
| another node holds it with a **different** checksum | not mentioned | divergence - chapter 23's business, and somebody should look |
| the only other holder is **down** | not mentioned | a purge that did not finish; the next run deletes it |

The three are kept by the same clause and, as far as the chapter says,
counted in the same number. They want different responses, and one number
for three situations is a number an operator cannot act on. **Whether the
job's reason actually distinguishes them is the question this directory
exists to ask**, and phases 4 and 5 are how it gets asked.

The script builds all three deliberately, by writing **directly on a
detached old holder** after the move has flipped - once the rule changes that
node is outside the table's fan-out, so a local write there does not
replicate. That is the chapter's own mechanism used as a construction tool.
If local writes on a detached holder *do* replicate on the build under test,
phase 2 says so and the experiment stops there, having found something
better than it went looking for.

### Whether the reported count means anything across two runs

*Reasoning.* The rule says a **live** holder. A purge run while a node is
down must therefore keep rows it would otherwise delete. The effect stays
safe either way - nothing that mattered was deleted - but the reported count
moves with cluster liveness. Two runs a week apart are then not two
measurements of the same thing, and a falling count is not progress; it is a
different set of witnesses. Nothing in the chapter says the reason records
which nodes answered. **Phase 6 runs the same purge twice, once with a node
stopped.**

### Where a kept row lives, and who can read it

*Reasoning, and the uncomfortable part.* Follow the safety rule to its end
state. A row no owner holds is kept - so it survives on a node the routing
does **not** place it on. An owner-side read goes to the owners and finds
nothing. The row is then simultaneously:

- protected from deletion, by the rule
- invisible to any read that respects the placement
- reported as lost by nothing, because it was not lost

A purge that deleted it would have been data loss. A purge that keeps it
produces a row that exists and cannot be found, and nothing in this chapter
moves it to an owner. **The rule is right.** The state it leaves is not a
resting place, and the chapter presents it as one. Phase 5 reads all three
cases from every node and then from an owner alone, which is what an
application sees.

### Purged is a per-node fact

*Reasoning.* Each member deletes its own stale rows locally and nothing
replicates - which is what keeps the purge off the replication path and is
the reason it is safe to run on a live cluster. The cost is that a node which
was down during the purge deletes nothing on its own behalf and rejoins
holding a full stale copy. The cluster is then in a state where the cleanup
has run and some members have not been cleaned, and whether a second run
catches it depends on somebody asking. The chapter reports the count as
"summed across members", which reads like a cluster-wide total and is a sum
over whoever answered.

## How to run it

```sh
export NODES="host-a host-b host-c host-d"
export TBL=purged ROWS=1000
export CFG_BEFORE=... CFG_AFTER=...             # DISJOINT sets
export REPORT_SQL="..."                         # report stale rows, no delete
export PURGE_SQL="..."                          # cleanup WITH purge
export JOB_SQL="select id, state, reason from <the job table>
                 where target = 'public.purged' order by id desc limit 5"
./purge.sh
# DOWN_NODE=host-c STOP_CMD="..." START_CMD="..." also runs phase 6
# then drop the table and remove its yt_config row - it does not clean up
```

The three calls are opaque here for the same reason the placement rules are:
chapter 22 describes the cleanup job as a row with a reason and chapter 29 is
the operator's surface, but **no name for any of the three is printed in this
book.** Rather than invent one, the script requires them.

## What to look for

**The control, before anything else.** The matching row must be gone from the
stale holder and present on the owners. If it survived, the purge did not run
and nothing else in the output is evidence.

**The job's reason in phase 4**, against the three-way table above. Whether
it separates a last copy from a divergent row is the finding. If both land in
one count of rows kept, an operator reading that number cannot tell a healthy
cluster from one with divergence in it.

**The owner-side reads at the end of phase 5.** The last-copy row answering
on one non-owner and nothing on the owner is the end state described above,
observed.

**Phase 6's two counts**, if it was run: same cluster, same rows, different
numbers.

## What it cannot settle

**Everything marked *Reasoning* above is an inference from one paragraph of
the chapter, not an observation.** The three-way breakdown of the keep
clause, the liveness sensitivity and the orphan end state are read off the
rule's wording. Until the script runs somewhere, this directory argues rather
than reports.

**The scope is modelled as the whole cluster.** The chapter says "a live
holder inside the table's **scope**", and a real scope is the job's.
Narrowing it can only remove candidate holders, which makes a keep *more*
likely rather than less - so the reasoning above is a floor on how many rows
survive a purge, not an estimate.

**The constructions are not how these rows arise in production.** Writing on
a detached holder makes a divergent row and an orphan in two commands;
really they come from a fill losing a race, a node missing subterms, or a
repair interrupted. The purge's decision should not care how a row got
there, and that is the assumption the script makes rather than one it tests.

**Nothing here exercises the refusal.** The chapter says a purge is refused
while the table is moving, and that a node purges nothing while a move is
open there. Testing that means issuing a purge mid-fill, which is
`22-cancel-before-flip`'s phase 2 pointed at a different call, and it is not
built.

**And nothing here repairs anything.** A divergent row found by phase 5 is
chapter 23's subject. This directory can only show that the purge declines to
touch it.

## Source

Chapter 1.22, *Changing the shape under load* - §What a move does not do:
delete. Chapter 1.23, *Divergence, and how a copy is repaired*, for what
should happen to the divergent row this script constructs and the purge
leaves alone. Chapter 1.21 for the stale holder and the non-owner policies
that decide which rows count as stale in the first place;
`ex/p1/21-stale-holder/` is where those are approached directly.
`ex/p1/22-cancel-before-flip/` depends on this purge for its phase 4. The
evidence tags for every claim the chapter makes are in `p1/22_status.md`.
