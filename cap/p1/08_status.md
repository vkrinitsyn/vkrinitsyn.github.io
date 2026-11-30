---
published: false
---

# 1.08 Where eventual consistency stops being fine - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| Eventual consistency is correct until a read becomes an input to a write, or a constraint must hold across more than one machine | **asserted** - the author's rule, and claim 6. It is the organising test of the part rather than a measured property |
| The harmful thing is not staleness but staleness entering a decision, so the question is "does anything decide on this?" rather than "how stale" | **asserted**, with the mechanism in chapter 03 |
| Trigger one has a mechanical test: follow the read value to the next write and look for it in a predicate, an assignment or a written quantity | **derived** - it follows from the definition of the trigger, and the example query pair shows both forms |
| Moving the decision inside the write makes a single-row decision correct without cluster-wide agreement, because the node holding the row decides against the row | **established** - standard PostgreSQL semantics for a predicated `UPDATE`, and the reason it is cheap here is chapter 01's cost model |
| What reaches the other nodes is the computed value, not the delta, so the node that decides has to be the one holding the current row | **asserted** - the author's statement about the cluster, with chapter 09's severe finding, a node behind writing on state it lacked, as the cost of getting it wrong |
| The 80/20 mix on the three-node rig: 2360.3 / 1509.3 / 932.7 / 263.2 tps, with writes at 1.471 / 2.686 / 4.366 / 16.134 ms | **measured** - one session, three nodes, concurrency 1, conditions as stated. Per TFLOP of one node: 10,847 / 6,936 / 4,286 / 1,210 |
| The near-side configuration is faster than PostgreSQL's own synchronous replication on the same hardware | **measured** in the same session - 1509.3 against 932.7 tps overall, 2.686 ms against 4.366 ms a write |
| The `nodes=0` read latency of 0.075 ms is below plain local PostgreSQL's 0.153 ms | **recorded** and **not explained**: the test report offers no mechanism, and nothing in this book rests on it |
| The near side scales with concurrency (1,737 to 2,655 tps/TFLOP from one client to eight); the far side is flat (250, 280, 263) | **measured** - the convergence runs, multi-row workload, concurrency 1, 4 and 8 |
| Eventual converges, and it was checked: 14 of 14 runs after the write-ordering fix, across both configurations, hot-row and multi-row, concurrency 1, 4, 8 and the 80/20 mix | **tested** - recorded in the same test document as the figures above |
| The three table groups land on the two sides as: entity-local near, reference far but cheap because rarely written, cross-boundary far and deliberate | **derived** from chapter 05's classification and the measured prices here |
| `nodes`, `half`, `at_least`, `sc` and `wal` each answer a different question, resolved per table | **shipped** for the fields themselves; the combined resolution surface across databases is **design** |
| In the session that produced these figures, `wal=half` was not wired: the internal log send fired zero times, so both runs were effectively `nodes=0` and `nodes=half` with `wal` ignored | **recorded** as a finding in that session, and repeated wherever this book quotes those configurations |
| The rule is hard to apply where the decision is invisible, where derived data becomes an input later, and where the read cannot be moved inside the write | **asserted**, and offered as the limits of the rule |
