---
published: false
---

# 1.20 Zones, tiers and the shape as data - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| A node's own zone comes from its instance configuration; the cluster-wide map comes from replicated configuration rows, one per node and one per zone | **shipped** |
| Every node builds the same placement map from those rows, with no new gossip path and no wire field | **shipped** - the route chosen over the original per-peer field |
| Three per-node fields from the original design are unwired, and the recorded decision is to delete them | **recorded** - a design decision, not a code state |
| A table's routing rule names the zones that hold it, the zones that may originate writes, and whether rows may travel up or down | **shipped** - one configuration field, resolved like every other |
| Zone rules are enforced at party scoping, at the leader's write gate, and at the apply | **shipped** |
| A record arriving outside the routing is dropped rather than stored and hidden | **shipped** |
| "Up" and "down" meant nothing until zones carried a tier number, zero being the top | **shipped** - the tier row and the direction function |
| The crossing test is membership and the tier hop together, and the scope computation calls it per peer so the two cannot drift | **shipped** |
| The direction is neither for a same-zone, unzoned or untiered node, so a flat cluster cannot be filtered by accident | **shipped** |
| A write originating in a minority zone is accepted, lands on both nodes of that zone and reaches none of the other four | **tested** - the topology suite, six-node fixture |
| The "do not go up" rule keeps a lower-tier table off the top tier | **tested** - the same suite |
| A zone may hold a table while only a permitted zone originates writes to it | **tested** - the same suite |
| Two nodes out of six are all of a zoned table's holders, not a minority of them | **derived** from chapter 19's denominator rule, and visible in the first check |
| Creating a zone is a live configuration change; as a job it waits until every member and every linked cluster holding the catalogue reports it | **shipped** |
| A deleted zone row arrived as its key alone and the placement map kept the entry until a restart | **tested** - the gap, now fixed by rebuilding the map on any configuration delete |
| Deleting a zone with a node placed in it or a table routed to it is refused, naming them; force applies only to a zone whose nodes are all gone | **shipped** |
| Of the three designed layouts, only the flat tag is built | **shipped** for the tag; **not built** for the relayed sub-cluster and the zone-as-cluster |
| The owner's ruling is that a node needing its own leader and terms is a neighbour cluster rather than a zone, which is chapter 26 | **asserted** - a recorded decision, dated 2026-10-16 |
| A node may lease a shard's subterms and issue them as a holder, which is not a leadership | **shipped** - chapter 18's lease |
| A zone-placed table asking for `half` or `all` is refused where the configuration row is written | **shipped** - built 2026-10-27 |
| A holder count below the cluster's minimum size is a warning, filed every five minutes while it stands and resolved when it clears | **shipped** - the owner's choice over a refusal, so that nothing existing breaks |
| That warning is the leader's alone, because a just-started node has met only some members | **shipped**, with the reason recorded |
| It counts members placed in the table's zones of this cluster; a linked cluster's zones are not holders | **shipped** |
| The configuration modules for zone and placement rows are not in the leader-restricted set, which the design names as a gap against its own stated intent | **recorded** - the design's own note; closing it is described there as a one-line change |
| Nothing measures a tier deeper than two; the depth and the group thresholds in the design are estimates and guesses | **asserted** - stated as such in the design document |
| The mesh is unchanged by any of this: a zoned cluster of a hundred nodes is a hundred-node full mesh | **shipped** state of the code, carried from chapter 19 |
| A node whose own zone label matches no known zone is simply unzoned, which collapses to flat | **derived** from the collapse rule; nothing validates the label |
| Marking an edge table "do not go up" filters nothing unless that table is also held in a zone above its own | **derived** from the crossing test; the three shapes are counted in `ex/p1/20-tier-direction` |
| An unmatched zone label collapses to flat for the direction booleans; for the write-origin rule it is unresolved between refusing the origin and exempting it | **derived**; which of the two the gate does is **recorded** as absent |
| The force flag has exactly one reachable state, and it is the state this chapter calls dangerous; which half of the precondition it narrows is not stated | **derived** |
| Where a node's own zone and its configuration row disagree, the leader's two points accept a write the apply drops; whether the drop is reported to the prepare is **recorded** as absent | **derived** from the enforcement points and the leader-restriction gap together |
