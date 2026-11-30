---
published: false
---

# 1.19 Virtual dynamic partitioning - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| The party is the set of peers one write statement involves, computed per statement from configuration every node holds | **shipped** |
| It is enforced at three points - party scoping, the leader's write gate, and the apply - so a record that arrives out of scope is dropped rather than stored | **shipped** |
| The node set is the zone scope intersected with the shard scope, peers only | **shipped** |
| An unconfigured table resolves to flat, and the unconfigured path is the same code rather than a parallel branch | **shipped** - the scope function collapses to flat for an unconfigured table or an unzoned node |
| Before the fix, the party was filtered by scope and sized from the whole cluster, so every write to a zoned or placed table was aborted as "not enough working nodes" | **tested** - the defect is recorded with its arithmetic: ten nodes, a two-node zone, `half`, five slots asked, one eligible |
| The same error lived in the prepare and commit acknowledgement thresholds, so a correctly built party would still have waited for the cluster-sized count | **tested** - found and fixed in the same pass |
| It was latent rather than a regression: an unconfigured table has no scope to disagree with | **derived** from the row above and the flat-path rule |
| The fix is one definition of the table's node set and one copy of the threshold arithmetic, replacing four private copies | **shipped** - `party_size_for`, with the node set lifted out of party selection |
| The node set is pinned at the transaction's first statement so the prepare asks for the number the party was sized to | **shipped** |
| Pinning turns a departing holder into a visible failure, where recomputing would turn it into a silent weakening | **derived** from the row above and chapter 16's level rule; what a prepare does when its pinned count can no longer be met is **recorded** as absent |
| A multi-table transaction takes the minimum node set, because the acknowledgement count must be one every table can satisfy | **shipped**; that this is the mirror of chapter 16's strongest-level rule is **derived** |
| The absolute mode - *n* nodes - is the only one that can exceed its scope, and it is capped with a warning rather than refused | **shipped**, with the stated reason that refusing makes the routing rule unusable |
| With no eligible peer, a party slot floors at one and an acknowledgement threshold floors at zero; folding them would hang a sole holder | **tested** - a named unit test asserts they diverge only at no peers |
| While placement is moving, the incoming node is in the fan-out and out of the quorum denominator until a content comparison matches | **shipped** - chapter 22 carries the protocol |
| The unavailability gate counts only nodes inside the table's own set, the same reasoning that already removed off, paused and down nodes | **shipped** |
| The layout surface returns a plan header plus one partition row each, with bounds, an estimate and a `WHERE` clause | **shipped**, live in the topology suite |
| The partition set covers the whole integer line, so a row inserted outside the observed range still falls in a partition | **shipped**, with the stated reason |
| A boundary is the next bucket's first key rather than this bucket's maximum, because the keys between them are real | **shipped** |
| The layout runs an ordered split with minimum, maximum and count, not the repair's per-row checksums | **shipped** |
| The scan runs off the serial consumer path, because an inline ordered index scan would stall every cluster commit | **shipped** - the only arm of the call handler that does this |
| A table with no single integer primary key is refused with the hash fallback named, including that the hash is stable only within one PostgreSQL major version | **shipped**; the mixed-version consequence is **derived** |
| The ordered split is a full index scan, so a planner should cache a layout for the life of a query | **measured** in kind - the same cost the repair sweep pays - and **asserted** as advice |
| A table with no placement rule is the plannable case: any node can take any slice, and the partition count is independent of the node count | **derived**, and stated as such in the design |
| Ring-hash placement is not plannable, because the ring is built from the live peer set | **shipped** behaviour; the consequence for planners is **derived** |
| There is no fragment-execution path: the cluster describes partitions and does not run them | **not built** - deliberately out of scope here |
| Ring-hash redundancy is fixed at one owner per key | **shipped** - the redundancy count is hard-coded to zero in the policy |
| There is no origin-side placement pre-check, by design, because the origin does not know the live ring | **shipped**, with the reason recorded |
| Replication is scoped; the mesh is not - every node still dials every node | **shipped** state of the code, recorded as a limit |
| At a thousand nodes the design computes about 999 connections per node, roughly half a million sockets and about 800 thousand pings a second, against 31 and about 26 thousand for two tiers in groups of thirty-two | **asserted** - arithmetic in the design document; nothing in this book measures above seven nodes |
| The scoped mesh that would change that is not written | **not built** |
