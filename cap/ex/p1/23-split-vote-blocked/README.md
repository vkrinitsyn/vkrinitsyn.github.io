# 23-split-vote-blocked - a blocked row whose cause is known, which is the only way to test the surface

**Class: Illustrative** - `split-vote.sh` needs a cluster of **six** nodes.
**It was not run for this book**, because the authoring machine has no
cluster, no container runtime and no local PostgreSQL. Its run instructions
are intact, so running it is a matter of having the lab rather than of writing
anything new. **No output is shown in this directory**, and the reasoning
below is marked as reasoning wherever it is not something the chapter states
outright.
**Requires:** exactly six nodes - the script refuses fewer rather than
pretending a 2-2 on four is the same experiment - `NODES` and `TBL` in the
environment, and, because this book names neither, `STATS_SQL` and
`ALERT_SQL`. `BLOCKED_SQL` is optional and phase 5 is about whether it can
exist. It **deliberately blocks a row cluster-wide** and then releases it.

**Chapter:** 1.23, *Divergence, and how a copy is repaired*
**Supports:** §The vote, the repair, and the row that is blocked - the whole
section, including the three-against-three live check, the dedicated SQL
state, the critical alert, the minute re-check and the release; §The repair
had never once run, for the ambiguity phase 5 tests; §What turning the repair
off does not turn off, for why the block is not optional.

## What it tests

### The case the chapter specifies exactly

The chapter is unusually precise here, so the script follows it rather than
inventing a variant: "a deliberate three-against-three split on a six-node
cluster: two distinct values across six nodes, no majority, the row blocked
for writes and filed as critical." Three things are therefore named in advance
and the script only has to observe them - the block, the dedicated SQL state
from chapter 16, and the release once the copies agree.

The counter that must **not** move is `repaired`. There is nothing to repair
from, and a cluster that picked 11 or 22 here would be inventing an answer -
which the chapter frames as the point rather than a limitation: "Blocking a
row is not a failure of the mechanism; it is the mechanism refusing to invent
an answer. A cluster that guesses is a cluster that destroys the evidence an
operator needs."

### Why six, and why the script refuses five or four

*Reasoning.* A tie needs an even split with no majority. A 2-2 on four nodes
is not the same experiment, because the quorum arithmetic differs, and a run
on four would produce a number that looks like this one and means something
else. The script refuses rather than scaling the fixture down, on the grounds
that a fixture quietly adjusted to the lab available is how a check stops
testing what its name says.

### The phase worth the run

This is why the directory exists rather than being a footnote to
`23-corrupt-and-heal`. A few pages earlier the chapter says:

> "blocked because the repair failed" and "blocked because the cluster cannot
> agree" look identical in the surface. **A cluster whose repair is entirely
> broken therefore presents as a cluster doing its job.**

*Reasoning.* That ambiguity cannot be tested with one experiment, because any
single blocked row is consistent with both causes. It needs two rows whose
causes are known independently of the surface:

| directory | the row it makes | cause, known in advance |
|---|---|---|
| `23-corrupt-and-heal` | one node against the rest | repairable - should **not** block |
| this one | three against three | unrepairable - **must** block |

Run both on the same cluster and phase 5 asks the question neither can ask
alone: **does the surface record why a row is blocked, or only that it is?** A
cause, a reason string, a count of repair attempts, a distinct state -
anything an operator could branch on at three in the morning. If the two
surfaces differ only in the row's identity, the ambiguity the chapter names is
still open, and the chapter does not say whether it was closed.

If there is no `BLOCKED_SQL` to set, that is itself the answer.

### The block is on the row, not the table

*Reasoning, from §What turning the repair off does not turn off.* The chapter
says every divergence puts the row under recovery whatever the table's setting
says - "A table's configuration can turn off the *looking*; it cannot turn off
the *answer*." Phase 4 therefore checks both halves: the blocked row's write
is refused, and a write to a **different** row of the same table still
succeeds. A table-wide block would be a much larger availability cost than
the chapter describes, and it is one command to confirm.

## How to run it

```sh
export NODES="host-a host-b host-c host-d host-e host-f"
export TBL=tied
export STATS_SQL="select rounds, checked, divergent, repaired, blocked
                    from <the repair counter surface>"
export ALERT_SQL="select ... from <the alert surface>"
export BLOCKED_SQL="..."          # optional - phase 5 is about whether it exists
./split-vote.sh
# then drop the table afterwards - and if phase 6 did not complete, dropping
# it is also how the blocked row goes away
```

## What to look for

**`blocked` up, `divergent` up, `repaired` unchanged.** All three, in that
combination. `repaired` moving here would mean the cluster chose between two
values it had no grounds to choose between.

**The SQL state in phase 4**, verbatim, because the state is what an
application branches on. A *successful* write there is the finding: the
difference could still grow while the cluster is unable to say which value is
right.

**The second write in phase 4 succeeding** - the one to a different row.

**Phase 5 against a `23-corrupt-and-heal` run on the same cluster.**

**The release in phase 6**, and the previously-refused write succeeding
afterwards.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.** The two-experiment argument for testing the surface, and the
refusal to scale the fixture down, are reasoning about how to test the claim -
not results.

**It cannot produce the other cause.** The script makes a row blocked by
disagreement. It cannot make a row blocked by a *failed repair*, because the
repair works on a current build - that would need the parameter-binding
defects back. So phase 5 compares a known-disagreement block against a
known-repairable row that should not block at all, which is one step weaker
than comparing the two blocked states directly. The direct comparison needs a
build with a deliberately broken repair write, which is a harness and not a
shell script.

**The release is manufactured.** Phase 6 makes the copies agree by writing
out of band on three nodes, which is not how agreement arrives in production -
there it comes from a later write, a catch-up, or an operator's decision. What
the chapter claims is that the row is released once the copies agree, and the
route to agreement should not matter to that. That is the assumption rather
than something tested.

**Nothing here covers the deferral rules** the chapter describes for a node
behind the members in an earlier term, or the self-resolution rule by whole
subterm. Those need term control and a kill, and they are the Jepsen suite's
rather than this directory's.

## Source

Chapter 1.23, *Divergence, and how a copy is repaired* - §The vote, the
repair, and the row that is blocked; §The repair had never once run; §What
turning the repair off does not turn off; §Four false alarms, and one that
fired three hundred times, for what a wrong detector costs. Chapter 1.16 for
the dedicated SQL state writes to a blocked row are refused with.
`ex/p1/23-corrupt-and-heal/` is the other half of phase 5 and has to be run
on the same cluster for it to mean anything. The evidence tags for every claim
the chapter makes are in `p1/23_status.md`.
