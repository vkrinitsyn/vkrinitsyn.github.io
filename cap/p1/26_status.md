---
published: false
---

# 1.26 Hierarchy: the key to limitless - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| The product's claim is that a write waits only for the nodes its table asks for, and that clusters link into a hierarchy | **asserted** - the project's own summary of the design |
| The derived party removes the cluster's size from a write's quorum | **shipped** - chapter 19 |
| Links between whole clusters are built; the tiered mesh inside one cluster is a settled design with no code as of the date it was settled | **shipped** for the links, **not built** for the in-cluster tiers |
| The word "relay" names two different things: the cross-cluster feed, which exists, and the relay role of a node inside a tiered cluster, which does not | **recorded** - stated here to prevent a confusion |
| Five surfaces scale with the cluster: liveness, connections, election broadcast, write fan-out and discovery payloads, because every node holds every other and filters nothing | **shipped** state, **derived** as the cost |
| At a thousand nodes on a 1.23-second tick: 999 connections per node, 499,500 sockets, 812,195 liveness calls per second, 526 nodes in a half-level write | **derived** - arithmetic on measured per-call costs |
| Two tiers in groups of about 32: 31 connections per node, 61 for a relay-role node, 15,972 sockets, 25,972 calls per second, 16 nodes per write - about thirty-one times better | **derived** |
| Group size lands on the square root because worst per-node degree is the group size plus the number of groups, minimised when they are equal; three tiers at ten thousand give about twenty-one per node | **derived** |
| Connections are the symptom: the subterm counter is serialized on one leader and consulted per write statement, at 2.5 ms remote and 0.2 ms local, and caps throughput however the mesh is arranged | **measured** for the per-call cost, **asserted** by the project as the ordering of the work |
| Placement is transitive and connectivity is not, so connectivity needs its own rules | **asserted** - the project's stated reasoning |
| Downward links terminate on the lower cluster's leader, so its membership can change entirely without the upper cluster reconfiguring, and cross-boundary connections are bounded by clusters rather than nodes | **shipped**, and proven by a cluster turned over entirely while linked |
| Sideways links are leader-to-leader only, because a member dialling sideways is a second unscoped mesh | **shipped**, with the reason recorded |
| An optional deputy target keeps a link through an election, and the deputy already holds the replica set | **shipped** |
| The per-table routing fields give analytics up, dictionaries down - a zone holding a table it may not write - and a table local to one zone | **shipped** - chapter 20 |
| Not propagated means not readable: no query forwarding, no read-through cache, both considered and rejected | **shipped**, and the rejection **recorded** |
| Regions are neighbours: each cluster keeps its own leader, quorum and data, and only what a rule names crosses | **shipped** - the estate's own layout |
| The estate is three linked clusters, eleven nodes growing to seventeen, thirty-nine runs over two days in October 2026, forty-three faults, thirty-one releases | **tested** |
| An unrouted table drew its party from every peer including links, which in this layout is the configuration table, so runtime configuration writes failed and the lower clusters lost their leaders | **tested** - fixed |
| The catch-up pull crossed boundaries, and another cluster's term N is a different term N, so five upper rows landed on the west leader and four on each lower copy | **tested** - fixed; pulls and broadcasts now go to members only, and a member refuses a commit, apply, election or pull from a link |
| A routed table's party took in the upper nodes it crossed to, which are links and not members, so every write to the shared table failed; a routed table's party now comes from members, and crossing is the feed's job | **tested** - fixed |
| A broadcast to more than ten peers never returned, because the reply channel had ten slots and every send was joined before any reply was read, while a lower cluster's liveness sweep reaches twelve with links | **tested** - fixed |
| The four boundary faults are one mistake: a loop that enumerated peers where it meant members | **derived** from the four fixes |
| Deputies accumulated because every one ever reported was kept, giving one leader four permitted sideways targets; the pair is now replaced and taken from the far leader only | **tested** - fixed |
| Deputies chosen by ping latency on every tick oscillated, and now keep their place while they can take over | **tested** - fixed, and the same damping the in-cluster design predicted for the relay role |
| Whether a neighbour node leads was read from a recorded state, so a node that had led once kept counting; the rule now uses the far cluster's current leader as it last answered | **tested** - fixed |
| A new lower leader signed in through the upper leader, which admitted it nowhere else, then dialled a node retired above and gone, so no ordinary upper node admitted it and the feed stood still in both directions | **tested** - fixed by avoiding the far leader, deferring a recently failed node, and moving off the leader on the next tick |
| A node retired above stayed in the lower clusters' rosters because the roster check skipped cross-cluster peers; one with an address and a row now goes with its row | **tested** - fixed |
| Every dial rule is a claim about another cluster's present state, knowable only as of the last answer | **derived** from the five fixes |
| The final run passed all seven phases: 883 checks, none failed, no gap | **tested** 2026-10-05 |
| Three clusters grew at runtime on every level by physical copy, each following in three to four seconds and caught up within a second, with leadership moving to each new node within a second | **measured** |
| Followers were back in seven seconds; leaders were leading again in five to six after a restart; a leader stopped for a minute was replaced in nineteen to twenty-four seconds and returned as a follower holding every row | **measured** |
| The east cluster was turned over entirely - three copies added, all four original nodes retired one by one under load - and the upper and west clusters by one node each | **tested** |
| Writes that start on followers committed six of six in every cluster | **tested** |
| A top write reached every member of both lower clusters a second later; an east write reached the upper cluster within nought to five seconds and never west; every write a cluster may not make was refused | **tested** |
| About 14,300 writes, of which 91 - 0.6% - were refused while a leader changed, and none of those was ever acknowledged | **measured** |
| Four later regression runs, after the job layer landed, passed with nothing failed | **tested** |
| Every fix reproducible without a cluster has a unit test, and 259 pass | **recorded** - the project's own discipline, beside chapter 25's finding |
| A thousand nodes in one cluster is arithmetic, not a run | **derived** - stated as the limit of the claim |
| The split and merge thresholds are two square roots up and half a square root down, named as guesses and never measured | **recorded** |
| A roster row naming a host that does not resolve is refused when written and stops a node from starting | **tested** - open |
| The event runtime and the key-value layer stay cluster-level, and the project states neither is designed for a thousand nodes | **recorded** |
| The security axis is independent of this one and default off | **recorded** - Part 3's subject |
