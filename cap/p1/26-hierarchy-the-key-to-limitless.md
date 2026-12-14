---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "26"
order: 126
title: "Hierarchy: the key to limitless"
permalink: /cap/1/26-hierarchy-the-key-to-limitless/
---

# 26. Hierarchy: the key to limitless

> Growth has two shapes here. Flat growth adds nodes inside one boundary, and
> chapter 19 is what keeps a write from getting more expensive as it happens.
> Vertical growth links whole clusters, up for analytics and down for
> dictionaries, with regions beside each other as neighbours - each keeping its
> own leader, its own quorum and its own data. The first shape has a ceiling.
> The second is how you get past it. And the word *limitless* earns its place
> only if you are willing to say which half is built, which half is arithmetic,
> and what each one was measured on.

## Two kinds of growth, and one word that covers both

The product's own claim is short: a write waits only for the nodes its table
asks for, and clusters link into a hierarchy. Both halves have to be true for
"no cap on nodes" to mean anything, and they are true to different degrees.

The first half is chapter 19's: the party is derived per statement, so a table
that needs two acknowledgements needs two whether the cluster holds three nodes
or three hundred. That removes the write's *quorum* from the count of nodes. It
does not remove everything else that counts nodes, which is the next section.

The second half is this chapter's, and it is where the honesty has to be
deliberate. **Links between whole clusters are built and measured.** The tiered
mesh *inside* one cluster - groups, a relay role, scoped quorum, splitting and
merging groups as they grow - is a settled design with no code, as of the date
the design was settled. Both are called hierarchy. Only one of them has ever
run.

One word needs disambiguating before it causes trouble. The project uses
**relay** for two different things: the cross-cluster feed that carries rows up
and down between linked clusters, which exists and was tested; and the *relay
role* of a node that leads its group and is an ordinary member of its parent
group, which is part of the unbuilt in-cluster design. This chapter says
"cross-cluster feed" for the first and "relay role" for the second.

## Why flat stops: five surfaces that count every node

Every node holds every other node, filtering nothing. That makes five separate
things scale with the cluster:

| What counts nodes | Cost per node |
|---|---|
| liveness | one ping to every peer, every tick |
| connections | a socket per peer, pooled |
| election | a broadcast that iterates every peer |
| write fan-out | a party drawn from all peers - at half, about half the cluster per write |
| discovery | name-service records, advertised endpoints, configuration rows, all proportional to the cluster |

At a thousand nodes, on a tick of 1.23 seconds, that is **999 connections per
node, 499,500 sockets cluster-wide, 812,195 liveness calls per second**, and
**526 nodes in a single half-level write**. Two tiers in groups of about 32 give
**31 connections per node** (61 for a node carrying the relay role), **15,972
sockets**, **25,972 calls per second** and **16 nodes per write** - about
thirty-one times better on each.

Group size lands on the square root of the cluster for a reason worth one line:
a member holds `g-1` connections inside its group, a relay-role node holds those
plus one to each of the `n/g` other groups, so the worst per-node degree is
`g + n/g - 2`, which is smallest when both terms are equal. Generally that is
`k`-th-root behaviour for `k` tiers - three tiers at ten thousand nodes give
about twenty-one connections per node instead of 9,999.

**And then the sentence that keeps this chapter honest: connections are the
symptom.** The subterm counter runs on one leader, behind a serialized call, and
is consulted once per write statement - 2.5 ms when that leader is remote and
0.2 ms when it is local, measured. That counter caps throughput *however the
mesh is arranged*, and fixing it needs no topology change at all. It is why the
project's own plan puts the counter first and the mesh second, and why chapter
18's local leader is worth more today than any amount of tiering.

<figure>
<img src="/cap/img/p1-26-five-surfaces.svg" alt="the five things that count nodes, flat against two tiers, with the numbers at a thousand nodes">
<figcaption><b>Figure 1.26.1.</b>
The five things that count nodes, flat against two tiers, with the numbers at
a thousand nodes.
</figcaption>
</figure>

## Placement is transitive; connectivity is not

This is the load-bearing distinction of the whole chapter, and it is easy to
miss because both halves are called "topology".

A tier number says **where rows belong**, and it composes: if this zone is above
that one, and that one above a third, the first is above the third. A tier
number says nothing about **which node opens a connection to which** - and
answering that question with "any node to any node" makes a hierarchy cost
exactly what a flat mesh costs, while looking organised.

So connectivity gets its own rules, in three relations:

| Direction | Who may dial | What they may dial |
|---|---|---|
| down | any node of the upper cluster | the **leader** of the lower cluster, and optionally its deputies |
| up | the **leader** of the lower cluster | an ordinary node of the upper cluster |
| sideways | a leader only | the **leader** of a same-tier cluster, and optionally its deputies |
| none | - | today's flat mesh, which is the default |

Two rules do the work.

**Downward is leader-terminated.** An upper node dials a lower cluster's leader,
never an arbitrary member. The consequence is the one that makes hierarchy cheap:
the lower cluster's membership can change *entirely* - every node replaced -
without the upper cluster reconfiguring anything, and the number of
cross-boundary connections is bounded by the number of **clusters**, not by the
number of nodes.

**Sideways is leader-to-leader only.** A member never dials sideways, because a
member dialling sideways is a second, unscoped mesh wearing a hierarchy's name.

The optional deputy target is what stops an election from severing a link: the
far side already holds a connection to the node that will take over, so a
failover is a switch rather than a rediscovery. The deputy has to hold the
replica set anyway to take over without a resync, so it is present and current
by the time it is needed.

*Example: `ex/p1/26-members-not-peers/`.*

<figure>
<img src="/cap/img/p1-26-boundary.svg" alt="the same roster read as peers and as members, with the four loops that had to be asked which they meant">
<figcaption><b>Figure 1.26.2.</b>
The same roster read as peers and as members, with the four loops that had to
be asked which they meant.
</figcaption>
</figure>

## Analytics up, dictionaries down - and nothing fetched sideways

The per-table half of this is already built, and chapter 20 described it as
configuration: which zones hold the table, which may *originate* writes, and
whether its rows may travel up or down. Three cases fall out of those fields:

- **Analytics up.** A table a lower cluster writes and an upper cluster reads.
- **Dictionaries down.** A table the top writes and every tier below receives as
  an update - the "writable by the top only" case, which is a zone holding a
  table it may not write.
- **Local.** Both directions refused and one zone listed: the table never leaves
  that zone.

And the rule the whole design leans on: **not propagated means not readable.**
A node in a zone the table does not reach never receives the rows, and nothing
forwards a read to where they live. Query forwarding and a read-through cache
were both considered and rejected. That refusal is what makes a boundary cheap -
a boundary that can be crossed on demand by any reader is not a boundary, it is
a latency surprise - and it is why *regions are neighbours*: each cluster keeps
its own leader, its own quorum and its own data, and the only thing that crosses
is what a rule names.

*Examples: `ex/p1/26-analytics-up/`, `ex/p1/26-dictionary-down/`.*

## Another cluster's term N is a different term N

The links were tested on three linked clusters - an upper one with an east and a
west below it - starting at eleven nodes and growing to seventeen, in
thirty-nine runs over two days of October 2026, which found forty-three faults
and took thirty-one releases to fix.

Four of those faults are one mistake, and the mistake is the most instructive
thing in this chapter: **a mechanism that enumerated *peers* when it meant
*members*.**

- **An unrouted table drew its party from every peer**, cross-cluster links
  included. In this layout the unrouted table is the configuration table itself,
  so a lower leader's party took in real nodes of the other clusters, every
  runtime configuration write failed, and the lower clusters lost their leaders.
  Chapter 19's "unconfigured collapses to flat" is exactly right inside one
  cluster and exactly wrong across a boundary.
- **The catch-up pull crossed boundaries.** A node that found itself behind
  pulled the missing subterms of its term from every peer in its roster, links
  included - and *another cluster's term N is a different term N*, so whatever
  came back was applied as this cluster's. Five upper rows appeared on the west
  leader; four on each lower copy. The pulls and broadcasts now go to members
  only, and a member additionally **refuses** a commit, an apply, an election or
  a pull that arrives *from* a link.
- **A routed table's party took in the upper nodes it crossed to**, which are
  links of the lower cluster and not its members, so every write to the shared
  table failed with "no response from any nodes". A routed table's party now
  comes from members too; what crosses a boundary is the cross-cluster feed's
  job, never a party's.
- **A broadcast to more than ten peers never returned.** The reply channel had
  ten slots and every send was joined before any reply was read - and a lower
  cluster's liveness sweep reaches twelve peers with its links included. A
  fixed-size buffer is a node-count assumption in disguise.

The general form: **a cluster boundary is not a label on a roster.** Every loop
that iterates peers has to be asked whether it means members, and four separate
loops had to be asked here - which is chapter 25's rule about leak points,
wearing a different costume.

## A dial rule is a claim about another cluster's present

The sideways and downward rules permit a leader and its deputies, which means
they need to know *who that is right now*. Four more faults came from that, and
together they say something a design document cannot.

- **Deputies accumulated.** Every deputy ever reported was kept, so the set only
  grew: after one neighbour's leadership had moved twice, a leader held four
  permitted sideways targets instead of two. The pair is now replaced outright,
  and taken from the far leader only.
- **Deputies oscillated.** A leader picked them by ping latency on every tick, so
  two healthy peers swapped places every few seconds. They now keep their place
  while they can still take over - the damping the in-cluster design predicted it
  would need for the relay role, met early in a different mechanism.
- **A stale record permitted too many targets.** Whether a neighbour node leads
  was read from its recorded state, and a node that had led once kept counting.
  The rule now reads the far cluster's *current* leader, as it last answered, and
  its current deputies.
- **A new leader signed in through the wrong node.** Every node of the cluster
  above refuses a lower leader's pings until one of them has admitted its
  sign-in. A node that has never led knows nothing about the cluster above when
  it takes over; this one signed in through the upper *leader*, which admitted it
  there and nowhere else, then tried a node that had been retired from the upper
  cluster and was gone, and failed on it every tick. No ordinary upper node ever
  admitted it, the cross-cluster feed had nobody to go through, and that
  cluster's cursor stood still in both directions. The sign-in now avoids the far
  leader, defers a node it failed through in the last thirty seconds, and moves
  off the leader on the next tick.
- **A node retired above stayed in the lower clusters' rosters**, pinged and
  failing every tick, because the roster check skipped every cross-cluster peer -
  a lower leader that signed in holds no row there. A cross-cluster peer that has
  an address and a row now goes with its row like a member; one signed in from
  below, held without an address, stays.

Stated once: **every dial rule is a claim about another cluster's present state,
and this cluster can only know that state as of the last answer.** Rules written
as if the far side were static turn into rules that permit four targets, dial a
dead node forever, or stop a feed without reporting it.

<figure>
<img src="/cap/img/p1-26-dial-rules.svg" alt="down, up and sideways, with what each may dial and the deputy that keeps a link through an election">
<figcaption><b>Figure 1.26.3.</b>
Down, up and sideways, with what each may dial and the deputy that keeps a
link through an election.
</figcaption>
</figure>

## What the last run proves

The final run passed all seven phases: **883 checks, none failed, no gap.**
Three linked clusters grew at runtime on every level by physical copy, each copy
following in three to four seconds and caught up within a second. Leadership
moved to each new node within a second. Every follower restarted and was back in
seven seconds; every leader restarted and was leading again in five to six;
every leader was stopped for a minute, replaced in nineteen to twenty-four
seconds, and came back as a follower holding every row. The east cluster was
turned over **entirely** - three copies added and all four original nodes retired
one by one, under load - and the upper and west clusters by one node each. Writes
that start on followers committed, six of six, in every cluster.

Across the boundaries: a top write reached every member of both lower clusters
by the cross-cluster feed a second later; an east write reached the upper cluster
within nought to five seconds and **never reached west**; and every write a
cluster may not make was refused. The writers made about 14,300 writes, of which
91 - 0.6% - were refused while a leader changed, and not one of those was ever
acknowledged. Four later regression runs, after the job layer of chapter 22
landed, still passed with nothing failed.

One counterpoint deserves recording beside chapter 25, because it is the same
project saying the opposite thing about the same tool: **every fix here that can
be reproduced without a cluster has a unit test, and 259 of them pass.** Unit
tests are not weak. They are for what a unit test can hold, and a cluster
boundary is not one of those things.

*Example: `ex/p1/26-three-clusters/`.*

## In what sense "limitless"

The claim, assembled honestly:

| Part of the claim | Status |
|---|---|
| a write waits only for the nodes its table asks for | **built and measured**, three nodes - chapter 19 |
| clusters link vertically, with direction enforced | **built and measured**, three linked clusters |
| regions as neighbours, each with its own leader, quorum and data | **built and measured** in the same estate |
| only the tables a rule names cross, as copies, with no fetching back | **built** - chapter 20's routing fields |
| tiers of groups inside one cluster, with scoped quorum and a relay role | **designed, not built** |
| group split and merge thresholds | **designed**, and the project calls the numbers guesses |
| a thousand nodes in one cluster | **arithmetic** |

So: growth by aggregation is real, at one layer, between clusters, at the scale
of a laboratory. Growth by tiering inside a cluster is a design whose arithmetic
is convincing and whose code does not exist. The word *limitless* is a claim
about the shape of the solution - that adding capacity never requires a
redeploy, a vendor change or a data migration - and not a measurement. Chapter
15 put the flat ceiling at about a hundred nodes on the author's judgement; this
chapter explains why a ceiling of that order is plausible, and what the escape
hatch looks like.

## Where the argument fails

**The in-cluster hierarchy is a document.** No code, by its own statement, as of
the date it was settled. Every number in the second section is arithmetic from
measured per-call costs, not a run.

**Three clusters of eleven to seventeen nodes is not a thousand.** The boundary
rules were exercised hard, and they were exercised small. Nothing in this book
runs a hierarchy at a scale where the hierarchy would be the point.

**The counter, not the mesh, is the throughput cap.** A tiered mesh would reduce
connections and liveness traffic by a factor of about thirty; it would not raise
the write rate by itself, because the subterm counter is serialized on one
leader. A reader who takes the thirty-one-fold figures as a throughput promise
has read them wrong.

**The split and merge thresholds are guesses.** Two square roots up and half a
square root down, named as guesses in the plan, and never measured.

**One defect is open.** A roster row naming a host that does not resolve is
refused when it is written *and* stops a node from starting: a node whose roster
names a stopped host exits at start-up. In a layout where clusters list each
other, that is a cross-cluster failure mode with a single-node symptom.

**The services do not come along.** The event runtime and the key-value layer
stay cluster-level, and the project states plainly that neither is designed for
a thousand nodes and neither should try. A hierarchy that scales the database
does not thereby scale everything beside it.

**The security axis is deliberately absent here.** It is independent of this
one, default off, and Part 3's subject; nothing in this chapter implies it.

## What follows

Chapter 27 takes the opposite tack: instead of moving a node closer to the rows,
it lets a node write rows it does not hold - views, instead-of triggers, and
pulling a shard on demand. It is the loophole in *not propagated means not
readable*, and it is narrower than it sounds.

## Examples

- `ex/p1/26-three-clusters/` - the laboratory layout: one upper, two lower, with
  the dial rules and what each cluster is allowed to write.
- `ex/p1/26-analytics-up/` - a table written below and read above, with the
  routing row that makes it so.
- `ex/p1/26-dictionary-down/` - a table written only at the top, refused as a
  write origin everywhere else.
- `ex/p1/26-members-not-peers/` - a pull that must not cross a boundary, and the
  refusal a link now gets.

## Sources

- `yt-cluster/topology.md` - the five scaling surfaces with the thousand-node
  figures, the square-root group size, the three independent switches and the
  rule that the unconfigured path is the same code, the cross-cluster link
  relations with their two rules, the already-built per-table routing fields and
  the not-propagated-not-readable rule, the invariants including the relay role's
  need for damping, and the open items with the thresholds named as guesses.
- `yt-cluster/topology-long.md` - the per-surface derivation, the square-root
  argument in full, and the socket and liveness totals flat against two tiers.
- `yt-cluster-lite/tests/rmc/results.md` - the three-cluster estate: the run table,
  the four boundary faults, the five dial-rule faults, the final run's phases and
  timings, the write and refusal counts, the regression runs, the unit-test count
  and the open roster-row defect.
- `vkrinitsyn.github.io/yt/pillars.md`, pillars 5 and 21 - the claim this chapter
  tests: no cap on nodes, hierarchical and regional boundaries, analytics up and
  dictionaries down, regions as neighbours with their own quorum.

<!-- nav -->
*[&larr; 1.25 Nine defects and 231 passing tests](25-nine-defects-and-231-passing-tests.md) &middot; [up: Part 1](00-part.md) &middot; [1.27 Infinite DML: writing rows this node does not hold &rarr;](27-infinite-dml-writing-rows-this-node-does-not-hold.md)*
<!-- /nav -->
