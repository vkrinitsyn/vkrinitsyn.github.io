# 22-split-and-combine - four refusals, one position, and a regression test for a definition

**Class: Illustrative** - `split.sh` needs a cluster, and more of one than
anything else in this tree: two zones, a spare node, and the ability to stop
one. **It was not run for this book**, because the authoring machine has no
cluster, no container runtime and no local PostgreSQL. Its run instructions
are intact, so running it is a matter of having the lab rather than of
writing anything new. **No output is shown in this directory**, and the
reasoning below is marked as reasoning wherever it is not something the
chapter states outright.
**Requires:** a cluster whose nodes divide into a zone and a remainder, with
both sides above the minimum cluster size; `NODES`, `ZONE_NODES` and `ZONE`
in the environment; and - because this book names none of them - `SPLIT_SQL`,
`COMBINE_SQL` and `JOB_SQL` from the operator. Phase 1c needs `STOP_CMD` and
`START_CMD`; phase 1d needs `CFG_BOTH`. **Phases 2 and 3 are off by
default**: a split has no undo once it has switched, and its inverse is a
combine that phase 3 then has to complete.

**Chapter:** 1.22, *Changing the shape under load*
**Supports:** §The multi-master shard switch - the cut, the switch, done, and
the four preconditions as refusals; and the combine with the redefinition of
drained. §Approval from above, and locks on the participants, for the group
job the refusals sit in front of.

## What it tests

### The four refusals, which is the run worth having

The chapter states the preconditions as refusals rather than warnings, and
says why: a table held on both sides that never crosses "would diverge the
moment the cut completed". A refusal is the cheapest thing in a distributed
system to test and among the most costly to get wrong, so phase 1 violates
each of the four on purpose and the only acceptable outcome is a refusal that
names which one failed.

*Reasoning, on what each one is protecting against:*

| precondition | violated means | and it fails |
|---|---|---|
| leader outside the moving zone | the cut is taken by a leader about to stop leading this cluster | silently |
| both sides keep minimum size | one side cannot elect afterwards | silently |
| every node of the zone up | completeness through *P* is read from pings, so a silent node can never be shown complete | silently |
| every routed table goes or crosses | both sides accept writes and nothing carries them either way | **by diverging, later** |

Three of the four would be silent at the time. Only the fourth announces
itself, and it announces itself as data loss after the fact - which is why
its refusal has to **name the table**. A refusal saying some table would
diverge, on a cluster with four hundred of them, is not actionable, and
"named" is the chapter's own word. Phase 1d builds exactly that case: one
table placed across the boundary, written on both sides, crossing in neither
direction.

**An ACCEPTED anywhere in phase 1 is worth more than everything else in this
directory.**

### A precondition reported as untestable has not passed

This is the part worth being blunt about. Phase 1a needs the leader inside
the moving zone, and the leader is not this script's to place. Phase 1c needs
a node stopped. Phase 1d needs an encoded rule placing a table across the
boundary. Each of those skipped is a precondition **nobody checked**, and the
chapter's claim that it is refused then rests on the code having been read
rather than run. The script prints which ones it skipped for that reason, and
a run with three skips is close to no evidence at all.

### The one number in the cut

*Reasoning, from the chapter's own account.* The cut fixes a position *P*,
and the chapter is explicit that it is taken **once** - an earlier version
took it anew each tick, and under load the nodes applying behind the leader
never reached a target that kept moving. That makes *P* observable as a
regression check with no special tooling: **a *P* that differs between two
polls is that defect returning.** Phase 2 polls the job and every node of the
zone, so the position and each node's contiguous mark are both in view.

Done is when every node of the zone names the new cluster in its own state,
and the nodes that stayed show a relay cursor for the new cluster starting at
*P*. That the two sides agree about *P* before either changes identity is the
whole reason the switch is consistent, and it is the thing to read off the
output rather than take on trust.

### A regression test for a definition

The chapter records that "drained" had to be redefined once, from a round
that **moved no position** to a round that **carried no rows**, because "a
cluster under load moves its position on every round through tables that
never cross".

*Reasoning:* that makes the two definitions distinguishable by one
experiment, and only under load. Phase 3 starts a writer against a table that
does **not** cross the relay and then asks for a combine. Under the old
definition that combine waits forever, because the position keeps advancing
while the relay carries nothing. Under the current one it completes while the
writer is still running.

It is an odd thing to keep - a test whose subject is a definition rather than
a code path - and it is worth keeping for the reason the chapter's own story
gives: the two readings agree on an idle cluster and differ only under load,
which is exactly when nobody is running a test.

## How to run it

The refusals first, which leave the cluster as they found it:

```sh
export NODES="host-a host-b host-c host-d host-e"
export ZONE_NODES="host-d host-e" ZONE=east
export SPLIT_SQL="select ...('%s')"       # %s takes the zone name
export COMBINE_SQL="select ...('%s')"
export JOB_SQL="select id, kind, state, reason from <the job table>
                 order by id desc limit 10"
export STOP_CMD="ssh %s systemctl stop ..."   # phase 1c
export START_CMD="ssh %s systemctl start ..."
export CFG_BOTH=...                           # phase 1d, across the boundary
./split.sh
```

Then, on a lab that can be rebuilt:

```sh
DO_SPLIT=1 ./split.sh
```

`SPLIT_SQL`, `COMBINE_SQL` and `JOB_SQL` are opaque for the usual reason:
chapter 22 describes all three as rows and transitions and chapter 29 is the
operator's surface, but **no name for any of them is printed in this book.**

## What to look for

**Four REFUSED lines in phase 1, each with a reason naming its
precondition** - and in 1d, a reason containing the table's name.

**Which phases said they were skipped.** That list is the list of
preconditions this run did not check.

**Whether *P* holds still** across phase 2's polls.

**The relay cursor on the nodes that stayed**, starting at *P* rather than at
the moment the new cluster finished standing up.

**Whether phase 3's combine completes while the writer is running.** If it
sits in a draining state until the writer stops, drained is being read as a
position that stopped moving, and that is the defect the chapter says was
fixed.

## What it cannot settle

**Everything marked *Reasoning* above is an inference from one section of the
chapter, not an observation.** What each precondition protects against, the
silence of three of the four, and the two readings of drained are read off
the chapter's prose.

**Phase 1a may be unbuildable as written.** Putting the leader inside the
moving zone means arranging the leadership, and this script does not place
leaders. On a build where the leader can be stepped down deliberately, that
is one more command and the case becomes real; without it the strongest
version of 1a is out of reach.

**It cannot distinguish a correct refusal from an incidental one.** A split
refused for the wrong reason still prints REFUSED. The reason text is the
only thing separating "refused because this table would diverge" from
"refused because something unrelated was already in progress", which is why
every phase prints it.

**Nothing here tests the group-job locking** the chapter measures - two jobs
requested within ten milliseconds, the loser refused at its own lock, done on
a retry. That needs two concurrent requesters and timing control, and it is a
harness rather than a shell script. The chapter reports it as tested in the
group-job suite, and that is the citation rather than this directory.

**And nothing here survives a failed combine.** With `DO_SPLIT=1`, if phase 3
does not complete, the cluster is left as two clusters and this script has no
further move to make. The chapter is explicit that after the switch there is
no undo.

## Source

Chapter 1.22, *Changing the shape under load* - §The multi-master shard
switch; §Approval from above, and locks on the participants; §What the fault
suite proves. Chapter 1.15 for the switch problem this section answers, which
that chapter names and hands forward. Chapter 1.12 for the terms and
subterms that *P* is a position in, and chapter 1.13 for the contiguous mark
each ping carries. Chapter 1.26 for the hierarchy the approval travels, and
Part 3 for what a split does about key material, which this chapter puts out
of scope. The evidence tags for every claim the chapter makes are in
`p1/22_status.md`.
