---
published: false
---

# 1.18 Speedup: local leader, node 0, cluster WAL, HPC - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| Check-in happens once per write statement, always to the leader, and carries a request for a number | **shipped** - chapter 14's stage list |
| With a remote leader the origin's check-in costs about 2,500 µs; with a lease about 650; with the leader local 212, inside chapter 12's 120-270 µs range | **measured** - three nodes, 0.75 ms apart, commit level half, statement cache of ten at 98.4% hit, load generated on the leader-to-be |
| Co-locating the leader with the write origin is +43% in throughput against a remote leader and +29% against the lease, needing no lease | **measured** - the same session |
| It moves the cluster from 18% to 26% of PostgreSQL's own synchronous-replication throughput | **measured** - the same session |
| In a different session with the leader local, a `half` transaction measured 18.257 ms and made four remote round trips - two fan-outs, a prepare and a commit, about 13.6 ms of it - while `nodes=0` made none | **measured** - the second session; the two sessions' totals are not comparable and are not averaged here |
| Leadership moves on one command taking a uuid prefix, host or address, forcing an election on the target or sending a promote request to it | **shipped** |
| The promote request carries a force flag that bypasses the anti-bouncing guard and the eligibility gate, and the automatic path never sets it | **shipped** |
| Issued from a non-target node, leadership moved and all three nodes agreed within 12 seconds and stayed stable | **measured** - verified 2026-09-14 |
| A pre-existing defect left an incumbent believing it still led the same term indefinitely, because a confirm repointed the leader pointer without changing the incumbent's state; it is now a step-down | **tested** - found by the handover feature, which reaches it every time where an automatic election almost never does |
| The heuristic grants a lease to a non-leader node after ten consecutive check-ins inside two seconds for the same up-to-four keyed tables with no other node modifying them | **shipped**; the thresholds are configurable defaults |
| Deletes are never leased; integer keys get a frame, uuid or text keys a capped set of up to a hundred, other key types nothing | **shipped** |
| Every grant is bounded by about twenty seconds and by no more than half the subterms left in the term | **shipped** |
| A lease is a block of subterms pre-assigned under a uuid, blocked from ordinary issue, minted locally, acknowledged in the background, extended before it lapses, and withdrawn wholesale at a term change | **shipped** |
| A leased transaction writing outside its agreement must amend synchronously, and where it collides with another in-flight subterm the result is a rollback and a retry outside the lease | **shipped** - the owner's decision of 2026-10-16, taken over waiting or wound-wait |
| A shard lease is available from sequential consistency up; the heuristic's key lease needs the third level | **shipped** |
| The global knob that used to arm the feature was removed; arming is per table | **shipped** |
| The lease registry is unit-tested: grant and cap, refusals, a live lease blocking a grant, extend, hand-back, acknowledge, stop, holder lookup, covering writes, and the holder's estimate | **tested** - unit tests, dated 2026-10-16 |
| The lease has no throughput measurement under contention | **recorded** - absent from the test estate |
| Arming a key lease requires the third consistency level, so it raises the level of every transaction that writes that table, and what the third level costs against the second is unmeasured | **derived** from the row above and chapter 16's strongest-level rule; the cost is **recorded** as absent |
| `nodes=0` is the only configuration with no remote round trips, at 2.577 ms against 18.257 for the same workload | **measured**; that this is a different guarantee rather than a speedup is chapter 16's claim |
| The cluster WAL is the per-term record of subterms and their outcomes, used for position, catch-up and repair | **shipped** |
| The per-table `wal` field that would write peers' logs ahead of a commit is inert, and the RPC meant to ship a whole WAL file was never built and has been removed | **not built** |
| One long-lived bidirectional stream per peer is implemented and default off; it replicated six of six serial writes correctly and diverged under back-to-back load, head-of-line blocked, wedging the node at thirty transactions | **tested** - a measured regression, recorded as such and left gated off |
| The recorded conclusion is that a single ordered stream is worse than independent per-operation calls, because it turns the receiver's serialization into explicit head-of-line blocking | **tested**, and stated as the design's own conclusion |
| One-phase commit is present, default off, pending a nightly A/B; no numbers are published | **not built** in the sense that matters to a reader: present, unproven, unmeasured |
| Nothing in this chapter removes the four round trips a `half` transaction makes; that needs a protocol change | **asserted** - chapter 14's conclusion, carried forward |
