# 26-three-clusters - the rule violations here break nothing, which is why they have to be counted

**Class: Illustrative** - `three-clusters.sh` needs three linked clusters. **It
was not run for this book**, because the authoring machine has no cluster and no
container runtime. Its run instructions are intact, so running it is a matter of
having the lab rather than of writing anything new. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** three linked clusters - `UPPER`, `EAST` and `WEST` in the
environment - and nothing else. `LEADER_SQL` and `LINK_SQL` are both optional
and both improve the run considerably; without `LINK_SQL` phase 3 falls back to
`pg_stat_activity`, which cannot tell a link from a `psql`.

**Chapter:** 1.26, *Hierarchy: the key to limitless*
**Supports:** §Placement is transitive; connectivity is not - the dial-rule
table and both rules; §Why flat stops: five surfaces that count every node, for
the degree arithmetic and the counter that caps throughput regardless; §Analytics
up, dictionaries down, for the three cases phase 5 points at.

## What it tests

### The one distinction the chapter says is load-bearing

> A tier number says **where rows belong**, and it composes... A tier number says
> nothing about **which node opens a connection to which** - and answering that
> question with "any node to any node" makes a hierarchy cost exactly what a
> flat mesh costs, while looking organised.

Placement is transitive; connectivity is not. The four dial rules are what stops
the second collapsing into the first, and this directory is the inventory that
checks them.

### Why an inventory, and why it comes first

*Reasoning.* The other three directories in this chapter each assume a layout -
which nodes are east, which is the leader, where a boundary is. An assumed layout
is how a test ends up measuring the wrong boundary and reporting a pass, so the
layout is established by its own script rather than by a comment in each of the
others.

Phase 1 resolves each node's cluster from **this script's declaration**, not from
the roster's own idea of it, and that choice is the chapter's general form
applied to the inventory itself:

> **a cluster boundary is not a label on a roster.** Every loop that iterates
> peers has to be asked whether it means members.

A roster that lists cross-cluster peers indistinguishably from members is the
defect. Asking the roster what it holds cannot find it.

### The finding: none of these violations breaks anything

*Reasoning, and it is the reason the directory exists.* Phase 3 looks for four
things, and only the first is a correctness bug:

| | the rule | what a violation costs |
|---|---|---|
| a lower non-leader dialled from above | downward is leader-terminated | the bound in phase 4 stops holding |
| a lower non-leader dialling up | up is the lower leader's job | an unscoped upward mesh |
| a member with a sideways connection | sideways is leader-to-leader only | "a second, unscoped mesh wearing a hierarchy's name" |
| a connection to a node in no declared cluster | the roster check skipped cross-cluster peers | a node pinged and failing every tick |

**A hierarchy with members dialling sideways works correctly and costs what flat
costs.** Nothing fails, nothing logs, no alert fires. That is exactly why these
have to be *counted* rather than waited for - and it is the one class of defect
in this part of the book that a happy-path suite cannot catch no matter how many
checks it has, because the system is behaving.

### Phase 4's honest admission: the count is not the experiment

The chapter's claim is that cross-boundary connections are bounded by the number
of **clusters**, not of nodes. Phase 4 prints both predictions - about `2u + 3`
under the design against `ue + uw + ew` for a flat mesh - and then says the
thing that matters:

> the discriminating experiment is not the count. It is to **add a node** to a
> lower cluster and count again.

*Reasoning.* Under the design the number does not move; under a flat mesh it
rises by the size of the other clusters. A single count at one size is consistent
with both, because any count can be explained by some topology. This is almost
certainly why the chapter's own run grew from eleven nodes to seventeen instead
of measuring seventeen - and it means a one-shot run of phase 4 is informative
only when read beside a second run at a different size.

### The sentence that stops this directory overclaiming

> **connections are the symptom.** The subterm counter runs on one leader, behind
> a serialized call, and is consulted once per write statement - 2.5 ms when that
> leader is remote and 0.2 ms when it is local, measured. That counter caps
> throughput *however the mesh is arranged*, and fixing it needs no topology
> change at all.

*Reasoning.* A directory that counted sockets and declared the scaling problem
measured would be measuring the symptom and missing the cap. Phase 6 therefore
states the degree formula as *arithmetic* and names the counter as the real
limit. The 2.5 ms against 0.2 ms is chapter 18's local leader, and the chapter is
explicit that it is worth more today than any amount of tiering.

## How to run it

```sh
export UPPER="u1 u2 u3" EAST="e1 e2 e3 e4" WEST="w1 w2 w3 w4"
export LINK_SQL="..."      # optional but strongly worth having
./three-clusters.sh
# run it again after adding one node to EAST - phase 4 only means
# something as a pair
```

Nothing is left behind: phase 2's probe rows delete themselves and no table is
created.

## What to look for

**Any violation in phase 3, in a cluster that has a leader.** A cluster
mid-election produces violations that are timing, not design - phase 2 is what
tells the two apart.

**A missing leader in phase 2.** It may be the chapter's own first fault rather
than an artefact: an unrouted party that took in cross-cluster peers made "the
lower clusters lose their leaders".

**`OUTSIDE` in phase 3.** A node in no declared cluster is either a stale roster
entry or a wrong declaration, and both are worth knowing.

**Phase 4 read against a second run at a different size.** Alone it settles
nothing.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**Without `LINK_SQL` phase 3 cannot see links.** `pg_stat_activity` reports TCP
clients, including this script's own connections, and the book names the
cross-cluster feed and the sign-in while **printing no surface for either**. The
fallback is a lower bound on who dials whom and will show false violations and
miss real ones.

**Phase 1's module `R` is a guess.** Chapter 13 describes roster, membership and
rank and names no table. Empty counts there mean the roster is elsewhere, not
that it is empty - and reading those zeros as a finding would be the chapter's
own `0 rounds, 0 rows checked` mistake.

**It cannot test the in-cluster mesh at all.** Groups, the relay role, scoped
quorum, and splitting and merging groups as they grow are "a settled design with
no code". Phase 6's formula is arithmetic. The chapter is careful that both
halves are called hierarchy and only one has run; this script measures the one
that has.

**It does not measure the deputy behaviour.** The optional deputy target, the
damping that stops oscillation, and the sign-in that avoids the far leader are
four of the chapter's faults and all of them need leadership to move. A static
inventory sees none of it.

**It does not measure the counter.** The 2.5 ms against 0.2 ms is the number that
actually caps throughput and it is a latency measurement under load, not an
inventory - chapter 18's territory.

## Source

Chapter 1.26, *Hierarchy: the key to limitless* - §Placement is transitive;
connectivity is not; §Why flat stops: five surfaces that count every node;
§Another cluster's term N is a different term N, for the roster fault phase 3's
fourth check looks for; §A dial rule is a claim about another cluster's present.
Chapter 1.20 for the three per-table cases phase 5 points at. Chapter 1.13 for
roster, membership and rank. Chapter 1.18 for the local leader that phase 6's
closing note is about. Chapter 1.19 for the per-statement party. The other three
directories of this chapter all assume the layout this one establishes. The
evidence tags for every claim the chapter makes are in `p1/26_status.md`.
