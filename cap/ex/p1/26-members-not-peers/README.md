# 26-members-not-peers - the buffer defect is invisible below eleven peers, and the row distribution names which mechanism crossed

**Class: Illustrative** - `members.sh` needs three linked clusters, and phase 3
needs one of them to exceed ten peers counting links. **It was not run for this
book**, because the authoring machine has no cluster and no container runtime.
Its run instructions are intact, so running it is a matter of having the lab
rather than of writing anything new. **No output is shown in this directory**,
and the reasoning below is marked as reasoning wherever it is not something the
chapter states outright.
**Requires:** three linked clusters as `ex/p1/26-three-clusters/` establishes
them, plus `TBL` and `CFG_ROUTED`. `PEER_SQL` is the one optional variable that
changes what the directory is worth, for the reason phase 1 gives. `SWEEP_SQL`
gates phase 3.

**Chapter:** 1.26, *Hierarchy: the key to limitless*
**Supports:** §Another cluster's term N is a different term N - all four faults
and the general form; §Placement is transitive; connectivity is not, for which
links a node should hold at all.

## What it tests

### One mistake, four loops

> **a mechanism that enumerated *peers* when it meant *members*.**

| fault | the loop | presented as |
|---|---|---|
| 1 | an unrouted table's party | every runtime configuration write failed; **the lower clusters lost their leaders** |
| 2 | the catch-up pull | five upper rows on the west leader, four on each lower copy |
| 3 | a routed table's party | every write failed with "no response from any nodes" |
| 4 | a broadcast's reply buffer | a broadcast to more than ten peers never returned |

> The general form: **a cluster boundary is not a label on a roster.** Every loop
> that iterates peers has to be asked whether it means members, and four separate
> loops had to be asked here - which is chapter 25's rule about leak points,
> wearing a different costume.

Nothing in this directory tests a boundary. It tests four enumerations.

### The first finding: fault 4 is invisible below eleven peers

Ten slots, twelve peers. *Reasoning:* below eleven peers the broadcast returns
and the defect is **invisible rather than absent**, so a lab that is too small
reports a pass. Phase 2 computes members plus the links the dial rules permit,
per cluster, and **refuses to run phase 3** below the threshold.

The chapter's own sentence inverts onto the test:

> **A fixed-size buffer is a node-count assumption in disguise.**

So is a lab too small to cross it. This is the same shape as
`ex/p1/23-split-vote-blocked/`, which refuses fewer than six nodes rather than
pretending a 2-2 on four is the same experiment.

And phase 3 carries a second admission that is worth more than the phase: the
defect's observation is a **timeout**, which is also what a slow lab produces.
The discriminator is the threshold itself - a sweep that returns at ten peers and
hangs at eleven is the buffer; one that is slow at both is a slow network.
**Fault 4 therefore needs two runs at two sizes to be settled at all.**

### The second finding: per-node counts say which mechanism crossed

The chapter's numbers are the clue - five upper rows on the west leader, **four**
on each lower copy. *Reasoning:* that asymmetry is diagnostic, not noise:

| row distribution below | what crossed |
|---|---|
| the leader holds **more** than its followers | a **pull** - it landed where it was pulled to, then replicated onward imperfectly |
| every node holds the **same** | a **feed** - it came through the designed path |
| nothing arrived and writes **failed** | faults 1 or 3, which present as failures and never as arrivals |

A per-cluster count collapses the first two into "rows crossed" and loses which
mechanism did it. Phase 6 therefore counts per node.

### Fault 1's sentence is about scope, not logic

> Chapter 19's "unconfigured collapses to flat" is exactly right inside one
> cluster and **exactly wrong across a boundary**.

*Reasoning.* Nothing was wrong with collapsing to flat. What was wrong was the
set it collapsed to - and that is a harder class of bug than a wrong rule,
because the rule reviews correctly in isolation. The chapter's choice of the
configuration table as the unrouted table in this layout is what turned it from
annoying into a lost leader.

Phase 4's reading instruction follows from that: no lower node accepting a
configuration write **reads as "this cluster has no leader"**, which is exactly
how the chapter describes the consequence.

### Fault 3 is the most self-describing of the four

"No response from any nodes" is not a refusal. *Reasoning:* a refusal is a rule
being applied; this is a party that could not be satisfied because it was drawn
from the wrong set. The two messages read nothing alike, which is why this fault
needed the least diagnosis of the four.

### Phase 7 records the biggest gap rather than inferring past it

The fix for fault 2 has two halves:

| | testable here |
|---|---|
| the pulls and broadcasts now go to members only | yes - phases 3 to 6 |
| a member refuses a commit, an apply, an election or a pull **arriving from a link** | **no** |

*Reasoning.* Four verbs are four assertions, and a build that refuses a pull
while accepting an apply satisfies any test that checks one of them. The second
half exists precisely because the first can be broken again by a later change -
it is defence in depth, so testing only the outer layer tests the wrong one.

Exercising it needs a process that connects to a member *as a link* and attempts
each of the four, which is a harness with a protocol implementation in it. The
honest consequence: **absence of foreign rows in phase 6 is consistent with the
refusals working and with nothing having tried**, so it is recorded as untested.
What phase 6 does settle is the converse - foreign rows present means at least
one of the four refusals is not in force.

## How to run it

```sh
export UPPER="u1 u2 u3" EAST="e1 e2 e3 e4" WEST="w1 w2 w3 w4"
export TBL=shared CFG_ROUTED=...
export PEER_SQL="..."     # strongly worth having - see phase 1
export SWEEP_SQL="..."    # gates phase 3
./members.sh
# then run again at a different cluster size - fault 4 needs two sizes
```

## What to look for

**Phase 2's gate.** A skipped phase 3 is not a pass for fault 4.

**Phase 6 node by node, not cluster by cluster.** The asymmetry is the finding.

**Phase 4 finding no leader below.** That is fault 1 presenting, and it means the
cluster needs attention before anything else in this chapter is run.

**Phase 5's exact message.** "No response from any nodes" is fault 3; a refusal
is a working rule.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**Without `PEER_SQL` phase 1 is arithmetic, not observation.** The defect is that
*a node's own enumeration* includes links. Counting from this script's
declaration computes the number the node *should* have reached, which is the
opposite question, and it makes phase 2's gate advisory rather than measured.

**The four refusals are untested**, as phase 7 says at length. This is the
directory's largest gap.

**Fault 4 cannot be settled by one run**, for the timeout reason above.

**It cannot reproduce fault 2.** Making a node fall behind, pull, and cross a
boundary needs a node brought back after a gap while a link is present - and the
fix means it no longer happens, so reproducing it needs an unfixed build. Phase 6
looks for the *residue* on whatever cluster it is pointed at.

**The configuration table's module letters are a guess.** Phase 6 groups
`yt_config` by module because that is the surface the chapter's five-and-four
were counted in; the book prints module `A` for table settings and names a
catalog database for cluster-wide rows, and no complete module list appears.

**It says nothing about the dial-rule faults.** Deputies accumulating,
oscillating, a stale record permitting too many targets, and the sign-in through
the wrong node are five more faults in the same chapter, all needing leadership
to move. `ex/p1/26-three-clusters/` sees the static consequences; none of these
directories forces an election.

## Source

Chapter 1.26, *Hierarchy: the key to limitless* - §Another cluster's term N is a
different term N, all four faults and the general form; §A dial rule is a claim
about another cluster's present, for the faults this does not cover; §Placement is
transitive; connectivity is not. Chapter 1.19 for "unconfigured collapses to
flat" and the per-statement party. Chapter 1.25 for the leak-point rule the
general form restates. `ex/p1/26-three-clusters/` establishes the layout and sees
which links exist; `ex/p1/23-split-vote-blocked/` is the same refuse-below-a-size
discipline phase 2 uses. The evidence tags for every claim the chapter makes are
in `p1/26_status.md`.
