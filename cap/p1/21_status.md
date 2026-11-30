---
published: false
---

# 1.21 Sharding, and placement you can plan against - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| There are two placement strategies: a column whose value is the owner, and rendezvous hashing over the key and the live nodes | **shipped** |
| The owner-naming column accepts a zone name, a full node identifier or a short identifier prefix | **shipped** |
| Removing a node from a ring moves only the keys that node owned | **tested** - a named unit test asserts it |
| The ring is built from the live peer set, so a plan can be invalidated by a membership change | **shipped** behaviour; the consequence for planners is **derived** |
| The ring hash is a hand-written FNV-1a rather than the standard library's default hasher, because that hash is not guaranteed stable across library releases and a changed score silently relocates every row's owner | **shipped**, with the reason recorded in the design notes |
| A hash whose output crosses a process boundary is a wire format and needs a version-stable definition | **derived** - the general rule behind the row above, and the same reasoning as chapter 19's hash fallback caveat |
| One function folds the short and long configuration spellings into a single internal shape, so no decision downstream knows which was used | **shipped** |
| A signature-ignoring flag in the short form has been refused when written since October 2026 | **shipped** - refused rather than honoured |
| The reject-the-outsider policy drops rows a node does not own; the consume-the-outsider policy keeps a full local copy and goes on taking updates | **shipped** |
| The consume policy narrows nothing: every node still holds every row, and placement then means ownership rather than storage | **derived** from the policy's behaviour |
| Placement is enforced at party scoping, the write gate and the apply, intersected with the zone rule | **shipped** |
| There is no origin-side pre-check, because the origin does not know the live ring and a disagreed ring is a row with two owners | **shipped**, with the reason recorded |
| A table placed by the owner-naming column holds each row only in its owner's zone | **tested** - the topology suite |
| Ring placement has one owner per key: the replica count is hard-coded to zero extra copies | **shipped** - the design describes one primary plus *R−1* replicas; the code does not |
| A ring-placed table under `half` or `all` commits on its single owner, with the other nodes receiving the row by the asynchronous apply | **derived** from the row above, and the root cause of chapter 16's guardrail |
| When the owner-naming column names a zone, the holders are every node of that zone, so redundancy is expressed as the zone's population | **shipped**; using it deliberately as the redundancy mechanism is **derived** |
| An owner going down moves its keys to a live node that may not hold those rows, so the durability `half` and `all` promise does not hold across a failure | **asserted** - stated in the design review of the code, and the reason for the guardrail |
| A placement change deletes nothing: old holders keep their rows, a rejecting holder as a stale copy that still receives writes it drops, a consuming holder as a live copy | **shipped** |
| A move records the old holders as stale, detaches them automatically, and purges only when asked | **shipped** - chapter 22 has the ordering |
| The placement surface reports where a table lives | **shipped** |
| The placement design document and the configuration in the tree have drifted, with two overlapping shapes noted as needing reconciliation | **recorded** - the project's own note |
| Nothing measures placement at scale: the live checks are six nodes and a handful of rows | **recorded** - absent from the test estate |
| The placement surface describes and does not route; reading rows this node does not hold is chapter 27 | **not built** here, by scope |
