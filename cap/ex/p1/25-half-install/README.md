# 25-half-install - both halves must be checked on the same node, because the dangerous state is half

**Class: Illustrative** - `half-install.sh` needs a cluster. **It was not run
for this book**, because the authoring machine has no cluster and no container
runtime. Its run instructions are intact, so running it is a matter of having
the lab rather than of writing anything new. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** two or more nodes for the defect and six for the inversion in
phase 5; `NODES`, `TBL` and `SETUP_SQL` in the environment. `SETUP_SQL` is
needed because chapters 11 and 16 name `yt_setup` as the registration call but
**print no signature for it**. `LEADER_SQL` is optional and the script prefers
its own behavioural probe anyway. `STOP_CMD` gates phase 6, which is the only
phase that tests the design rather than the bug.

**Chapter:** 1.25, *Nine defects, 231 passing tests, and what that ratio means*
**Supports:** §The one worth a full page: a control plane stored in the thing it
controls - all of it: the shared transaction, the rollback that takes the
trigger with it, the message that names nothing, the election dependency, the
five-of-six bootstrap, the node-local fix, and *a cluster that cannot elect a
leader must still be installable*.

## What it tests

### The one design decision this directory is really about

Two operations share a transaction, and they are not the same *kind* of thing:

| | what it is | does it replicate |
|---|---|---|
| create the trigger | local data definition | never |
| write the configuration row | a cluster write, once `yt_config` is itself registered | yes, and refused off the leader |

> The refusal aborts the statement, and the rollback takes the trigger creation
> with it. The node ends up with **neither**, while the leader's copy of the
> configuration says the table is registered.

*Reasoning.* Put that way the defect is not really about leaders at all. It is
about a transaction spanning a local operation and a remote one, where failure
of the remote half silently undoes the local half - and the local half was the
only part that was ever going to work on that node.

### Why every phase checks both halves on one node

*Reasoning, and it is the script's whole shape.* There are four states, not
two, and only one of the four is reported by either question on its own:

| trigger | config row | state | what a one-question check sees |
|---|---|---|---|
| yes | yes | installed | fine, either way |
| no | no | not installed | "no trigger" or "no row" - correct |
| no | **yes** | **half** - the control plane is lying | asking only for the row: **fine** |
| yes | no | half - inert trigger | asking only for the trigger: **fine** |

So a check that asks one question passes on two of the four states wrongly, and
the two it gets wrong are the dangerous ones. Worse, the natural distributed
version - trigger checked here, configuration row checked on the leader -
reports *installed* on a cluster in precisely the broken state. That is this
same chapter's trap in different clothing: **never verify on one node and
assert on another.**

### The symptom, which is the reason the defect was expensive

> Every later write on that node fails with a message that names neither the
> table nor the reason.

The message is `yt_complete: not connected`. Phase 4 reproduces it by writing
to every node in turn, and the reading instruction matters more than the output:
a node with *neither* half refuses, which is loud; a node with a configuration
row and *no trigger* **accepts the write and does not replicate it**, which is
silent and worse. Only phase 2's `HALF` verdict warns of the second.

### The inversion, which is why counting nodes reads as health

> the bootstrap registration of the configuration table itself succeeded on
> five nodes and failed on one - leaving that one as the **only** node *without*
> a configuration trigger, and therefore the **only** node on which the *next*
> registration could succeed. One node in six could originate a write. The
> other five were silently inert.

*Reasoning.* This is the most counter-intuitive measurement in the chapter and
phase 5 exists for it alone. Five of six succeeding is a 83% pass rate that
describes a cluster in which 83% of nodes cannot do the thing they appear
configured to do. Any metric of the form "how many nodes registered
successfully" scores this cluster well.

Phase 5's honest limit is stated in its own output: on a long-lived cluster a
clean result means the bootstrap worked once, not that it would work again. The
check only separates the builds on a **freshly bootstrapped** cluster.

### The fix has three parts and only two are mechanical

| change | kind |
|---|---|
| suppress the trigger for the configuration write | mechanical |
| put that write in its own subtransaction, so it cannot roll back the DDL | mechanical |
| make registration **purely node-local** | semantic |

> that is the correct semantics rather than a convenient shortcut: creating a
> trigger is local data definition and never replicates, so letting only the
> configuration row travel produced the worst of both worlds - peers holding a
> configuration row for a table with no trigger, half-registered and silently
> so.

*Reasoning.* The third change is the one worth defending, because "make it
local" looks like retreating from a distributed guarantee. It is not: the
replicated half could never have produced a working install on its own, so
replicating it only ever manufactured the `HALF` row in the table above.

### Phase 6 is the phase that will catch the next regression

> **a cluster that cannot elect a leader must still be installable.**

*Reasoning.* Every other phase in this directory passes on a build where
registration has quietly started requiring a leader again, because every other
phase runs on a cluster that *has* one. Phase 6 is the only one that would fail,
and it is gated behind `STOP_CMD` because it has to break the cluster to ask.

The chapter ties it to chapter 20's note that the zone and shard configuration
modules are not leader-restricted, and says the asymmetry is deliberate. That
makes phase 6 a test of an intended property rather than a regression test for
the bug - the only such phase here.

## How to run it

```sh
export NODES="host-a host-b host-c host-d host-e host-f"
export TBL=halfdemo CFG_TBL=public.yt_config
export SETUP_SQL="select yt_setup('public.%s')"
./half-install.sh
# STOP_CMD="..." also runs phase 6, and leaves nodes stopped
# then drop the tables and remove their yt_config rows
```

Phase 1 exits if no node accepts a cluster write, and the message explains why
that is not a skip: if `yt_config` is not itself registered, the defect's
precondition is absent and phase 2 succeeds for an unrelated reason.

## What to look for

**Any `HALF` verdict, on any node, in any phase.** Nothing else in the directory
matters as much.

**Which node is the leader, written down.** The blast radius was an election
outcome, so a re-run after an election is a different experiment, not a
confirmation.

**Phase 2 against phase 3.** Same registration, two nodes; if only the leader's
works, the asymmetry is the defect.

**Phase 4's accepted writes on nodes phase 2 called `HALF`.** An accepted write
that does not replicate is the quiet half of this.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot see the subtransaction.** Whether the configuration write is wrapped
so it cannot roll back the data definition is a fact about source code. The
script observes the *outcome* - both halves present on the registering node -
which is consistent with several implementations, including a lucky one.

**It cannot see trigger suppression either.** That the configuration write does
not fire replication is checkable only by watching for a cluster write the
script has no surface to watch; `ex/p1/24-skip-complete/` is the directory that
needs the same counters and says the same thing about them.

**Phase 5 needs a fresh bootstrap to mean anything**, as its own output says.
Reproducing the five-of-six would mean bootstrapping a six-node cluster on an
unfixed build, which is a release-engineering exercise.

**It does not reproduce the election dependency.** Showing that the affected set
*changes with the election* needs forced elections between runs. The script
records which node was leader so that two runs can be compared by hand; it does
not force one.

**The message is read, not parsed.** `yt_complete: not connected` is quoted from
the chapter's table. If a build emits a better message - naming the table, say -
phase 4 will print it and the script will not notice that the defect's most
quoted symptom is gone, which is the improvement the chapter's §Observability as
a fix would ask for.

## Source

Chapter 1.25, *Nine defects, 231 passing tests, and what that ratio means* -
§The one worth a full page: a control plane stored in the thing it controls; and
§Two traps where a true failure named a false cause for the one-node-assert
trap the four-state table is an instance of. Chapter 1.16, *Consistency as
configuration*, for what the configuration row is and the three things that
write it. Chapter 1.11 for `yt_setup` among the node's SQL functions. Chapter
1.20 for the zone and shard modules not being leader-restricted, which is the
other side of phase 6. The evidence tags for every claim the chapter makes are
in `p1/25_status.md`.
