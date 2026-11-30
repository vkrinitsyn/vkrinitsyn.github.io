---
published: false
---

# 1.15 The read path, and what 'eventual on read' costs - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| Nothing in the extension fires on `SELECT`, so a read of a synced table is an ordinary local read | **shipped** - the boundary of chapter 11: row triggers on write statements, one transaction callback, SQL functions |
| Reads cost the same with the cluster as without it: 0.179 ms at `nodes=half` against 0.153 ms with no trigger | **measured** - three nodes, 0.75 ms between them, 80/20 mix at one client, on the rig and capacity index of chapter 01 |
| The read column does not sort with the write column, and `nodes=0` measured faster than plain PostgreSQL | **measured**, and the conclusion drawn from it - that the cluster's read effect is inside the sample spread - is **derived** |
| At `nodes=half`, 80 reads take 14 ms and 20 writes take 323 ms, so writes are 96% of elapsed time | **measured**, arithmetic on the row above; 85% for PostgreSQL synchronous replication and 71% for plain local PostgreSQL |
| The 80/20 shape improves the degradation against no-trigger from -91.7% to -86.9% | **measured** |
| There is therefore no read tuning to do, and every lever is on the write path | **derived** from the two rows above |
| The goal is strong on write, eventual on read, in three parts: convergence, a refusal rather than a merge for conflicting writes to one row, and a read of the local copy | **asserted** - the author's statement of the design's goal, recorded as such |
| A conflicting write is rolled back on the refusing side for review, never both standing and never one silently lost | **shipped** - the refusals of chapter 16, `55409` and `40001` |
| Under sequential consistency with every online node in the commit, the published histories hold snapshot isolation | **tested** - Jepsen, Elle `cursor-stability`, the project's own published runs |
| The same histories are not serializable: cross-node write skew (G2-item) stands, and G-single and G2 are allowed by design | **tested**, and stated by the project as a deliberate limit |
| A commit-time read-set check with predicate read locks would close it; it is not planned | **asserted** - the project's own statement of what it is not building |
| A reader may assume no lost update and no dirty or intermediate read, and may not assume a row read is still true on another node at commit | **derived** from the two rows above |
| A node's staleness is a position, not a duration: per term, complete, missing, least and last, rendered by `yt_info` | **shipped** |
| The staleness bound is therefore alarmable, and a term-sized hole reads as a term rather than as a row count | **derived** from the row above |
| The bound counts transactions, not bytes, so a catch-up cannot be sized from it | **derived** |
| A client sees its own write on the node it wrote to, because that transaction commits locally before the client is answered | **shipped** - the trigger position of chapter 11 |
| Which other nodes hold it when the client is answered is exactly the level: origin alone, origin plus *n*, a majority, every online node | **shipped** - chapter 16 |
| There is no sticky-session routing and no read consistency level; the project's architecture note describes one and the per-table configuration has no such field | **not built** - no field, no code path; the note is older than the configuration it describes |
| Nothing throttles or rotates out a member that is merely behind; the admission threshold bounds a Spare, not a follower | **shipped** as described in chapter 13; that it leaves a slow member serving reads is **derived** |
| A read never leaves its node and a write involves only the derived party, so an added node adds read capacity outright and write capacity for entities whose parties do not overlap | **derived** from this chapter's measurements and chapter 19's runtime derivation |
| The scaling that follows is linear | **asserted** - the author's position; nothing in this book is measured above three nodes, with the Jepsen runs at five |
| One cluster's ceiling is about a hundred nodes | **asserted** - the author's figure; no document read for this book states it |
| The single subterm counter does not set that ceiling, because a lease stops most statements asking and a local leader removes the hop | **shipped** as mechanisms, in chapter 18; that this is what keeps the scaling linear is **derived** |
| Beyond one cluster, growth is by sharding and by clusters as neighbours, and the hard case is switching a live workload from one shard to another with no single writer to stop | **asserted** as the problem statement; chapters 21, 22 and 26 own the mechanisms |
| A read-heavy workload at high concurrency on a node that is also applying writes is not measured | **recorded** - absent from the test estate, named here so the gap is not read as a result |
