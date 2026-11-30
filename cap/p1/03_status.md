---
published: false
---

# 1.03 Consistency, from the observer's side - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| `nodes=0` is eventual on reads and strong on writes; a peer serving stale reads still blocks before writing those rows | **tested** - cluster test 3, 2026-09-14, finding 3, stated in those terms by the report |
| Write latency and throughput 2.577 ms / 388.0 tps, 4.410 ms / 226.8 tps, 18.257 ms / 54.8 tps | **tested** - same round, write-only, c=1, three-node lab, 0.75 ms RTT |
| The same three figures per TFLOP: 1,783 / 1,042 / 252 | **derived** from the row above against one node's `peak_tflops = 0.2176`, on the assumption Chapter 01 states - the cluster reports do not record their CPU |
| Ordering cost separable from durability cost: `checkin` 0.12 ms local / 2.50 ms remote, fan-out 0.00 ms at `nodes=0` / 2.95 ms at `nodes=half` | **tested** - same round's per-stage table. `checkin` and fan-out are stages of `cluster_save`, not the whole statement; Chapter 14 accounts for the rest |
| Conflicting writes are refused rather than resolved by overwriting; the first commit wins | **shipped** - the behaviour of the write path under a constraint; the arbitration mechanism is Chapter 12, the measured stage Chapter 14 |
| Per-table configuration of how many nodes must confirm | **shipped**, exercised by the public checks; the reference is Chapter 16 |
| Two nodes as the ordinary requirement and half the cluster as the rare one | **asserted** - the author's position, resting on the entity-boundary observation of Chapter 02 rather than on a survey. The *cost* of each setting is measured; the claim about how many tables need which is not |
| The dictionary pattern - half the cluster, written almost never | **asserted** for the frequency, **shipped** for the configuration that serves it |
| Last-write-wins can discard an acknowledged write under clock skew | **established** - a property of the mechanism, not of this system; this system does not implement last-write-wins |
| Proper notification of the refused writer: same interaction, carrying the new state, naming the open decision, not rendered as an error | **asserted** - the author's position, and an interface requirement rather than a database mechanism. What the database supplies is the refusal and the value that caused it; what an application does with them is outside this system's boundary and inside this book's argument |
| The routing rule - retry a duplicate or transient collision, escalate a changed premise | **asserted** as a rule. The refusal that makes an automatic retry safe is **shipped** (Chapter 16); the retry and the escalation belong to the client and are **not built** as a supplied library |
| After the fact, the row is blocked rather than guessed and the discrepancy is raised to an operator | **shipped** - the repair path's skip rule and the alerting around it; Chapter 23 |
| Where two-phase commit is required and where it is not | **asserted** as a decision rule. It is derived from this chapter's definition rather than measured, but the price of getting it wrong is the measured seven-fold spread in the table above, and Chapter 24 builds the case the rule says it is for |
