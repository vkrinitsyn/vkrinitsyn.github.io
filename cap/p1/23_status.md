---
published: false
---

# 1.23 Divergence, and how a copy is repaired - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| Divergence is possible by design below the strongest commit level, through dropped rows outside the routing and through a kill between a database commit and the log record | **derived** from chapter 16's levels and the recorded defects below |
| Detection is a compare-and-set miss on the write path, raised on both the apply and the party-modify | **shipped** |
| A detected divergence becomes a handled response rather than a log line | **shipped** |
| Finding the row is a descent: bounds, frames with per-row hashes folded by exclusive-or and a sum, comparison with the peers, descent into the differing frame, then a vote | **shipped** |
| The split is the same ordered split the partition layout uses, and the cost is a full index scan over the key | **shipped**; the cost is **asserted** by the project as the known price |
| A frame carries its bounds, a row count, an exclusive-or, a sum and the newest timestamp it saw | **shipped** |
| The per-row basis is the row as a document minus ignored columns, chosen over a text cast because a text rendering is column-order dependent and would make two nodes differ on every row while holding identical content | **shipped**, with the reason recorded |
| Both folds are commutative because two nodes never scan in the same physical order | **shipped**, with the reason recorded |
| The split is by equal row count rather than equal key width, because real keys are gappy and equal-width ranges give one frame holding almost everything; ordered position gives equal cardinality and exact boundaries in one index pass | **shipped**, with the reason recorded |
| The partition surface of chapter 19 rests on the same split decision | **derived** - the project records it as verification paying for itself twice |
| Two independent conditions defer a verdict: a stabilisation window set as a multiple of the statement timeout, and an incomplete subterm for the row's last writer | **shipped** |
| After five deferrals a row is reported unverifiable under load, a third state distinct from verified identical and known divergent | **shipped** |
| Re-queuing a skipped row reset its settle clock, so a row under steady write pressure could be deferred forever without reaching the threshold; re-queue and first-queue are now separate operations | **tested** - fixed |
| The unrepairable case is proven by a deliberate three-against-three split on six nodes: two distinct values, no majority, the row blocked and filed as critical | **tested** - the alert check |
| The frame checksum summed 60-bit hashes into a signed 64-bit integer, overflowing at about sixteen rows per frame, so no table of a few hundred rows could be compared, filled or moved | **tested** - fixed in October 2026 |
| The failure surfaced as the driver's three-word "db error" | **tested** |
| The fix wraps modulo the unsigned range and is unchanged below the signed maximum, so nodes on either side of the upgrade agree | **shipped**, and the reason it is a safe change is stated |
| A majority rewrites the minority copy, delete then insert, locally, under a lock the leader can see | **shipped** |
| With no majority the row is blocked cluster-wide, filed as a critical alert, re-checked every minute, and released when the copies agree | **shipped**, live-proven in the alert check |
| Recovery repairs rows a node lacks, the newest above its own maximum, and a row only it has, keeping an ignored column as it was | **tested** - the recovery check |
| The key-columns query bound a text value against a cast parameter and failed to serialize, so the repair half of self-healing had never run | **tested** - fixed; the defect is recorded with its cause |
| It was invisible because the surface read zero rounds and zero rows checked, which is indistinguishable from nothing needing repair | **tested**, and named as the reason it survived |
| With rounds running, the repair write died on the same trap one layer down, giving the signature "three divergent, zero repaired, one blocked" | **tested** - fixed |
| Blocking after three failed repairs hid the defect correctly, because "blocked after a failed repair" and "blocked because unrepairable" look identical | **tested**; surfacing repair failure separately is **recorded** as worth doing |
| The repair's unit tests all passed and always had, because none of them can bind a parameter against a real PostgreSQL | **tested** - and the thesis of chapter 25 |
| Nothing drove the repair against a live cluster until the shape change needed it | **recorded** |
| The due-work scan iterated the queue of rows written on this node, so a node that only missed rows had nothing queued and a quiescent table stayed stale indefinitely | **tested** - fixed by a second pass over configured tables |
| A table with an empty queue now becomes due on an age trigger with an empty row list, and the sweep contributes whatever differs | **shipped** |
| First sight starts the clock rather than sweeping at once, to avoid every restart sweeping every table together | **shipped**, with the reason recorded |
| A queue-driven round stamps the clock too, so a busy table is not swept twice | **shipped** |
| The quiescent check is built so only the age path can fire, and it reports sweep, split, one divergent, one repaired, nothing else disturbed | **tested** |
| The published suite records 51 findings, all fixed and retested, none critical: 24 severe, 21 warning, 6 low | **tested** - the project's own published tally |
| Four of the six lowest-severity findings are false divergence reports | **tested** - counted from the published table |
| A kill between an apply's commit and its record produced a false divergence; the fix makes the apply prepare, record, then commit | **tested** |
| A two-phase step cut off by its deadline produced the same false report | **tested** |
| A later term's write over an older term's missing tail produced a false divergence, and the existing deferral looked for a hole where only an end was missing | **tested** - fixed by rolling such a write back to the catch-up, uncounted against the deferral limit |
| The repair now waits until the node holds what the members decided, the row's last write is closed cluster-wide, and no transaction touches it | **shipped** |
| A gap whose every row a later transaction wrote resolves itself; a gap with only some of them stays a gap | **shipped** |
| A restart that took a write before reading its log files created a second file for the term, and a later start kept the emptier one: 305 divergence reports on one node and 25 rows blocked, with the history still valid and every copy equal at the end | **tested** - fixed by refusing to create a term's log before start-up has read the files, and by keeping the fuller of two files |
| With `half` and the repair setting off, a row already differing drew further apart for a whole run | **tested** - finding 29 |
| Every divergence now goes under recovery whatever the table's setting: blocked, re-checked, repaired from a majority, released on agreement | **shipped** - the configuration can turn off the sweep, not the response |
| The surface reports rounds, sweeps, checked, divergent, repaired, critical and blocked, with each table's effective configuration | **shipped** |
| `diff_data` emits the `INSERT`, `UPDATE` and `DELETE` that make a target's rows match a reference's, is called as a library by `ytctl` and `sge`, and orders its output parents first with deletes last | **shipped** - a published crate, with the division of labour over schema against data stated by the project |
| A schema gate proves both sides have the same columns and primary key before any checksum, so a column skew reports as one difference rather than many | **shipped** |
| The gate names the ignore-column set that would unblock comparison, and an unknown verdict never blocks, because a checker that cannot reach a peer must not refuse writes | **shipped** |
| Alerts have one sink shared with the health monitor: logs first, persists second, holds repeats for five minutes per source, subject and key, resolves rather than deletes, never fails its caller | **shipped** |
| A manual round is a configuration row that becomes a job with a readable status | **shipped** |
| The repair's write round-trips through the cluster as a fresh write and works only because delete-then-insert clears the peer's row first; it fails where a party is too short to commit | **recorded** - noted as wasteful rather than broken |
| Repair failure has no counter of its own | **recorded**; whether it has been added is an open question in this book |
| A ring-placed table with one owner per key has no second copy to compare and no majority to repair from | **derived** from chapter 21's hard-coded redundancy |
| The alert table is node-local, a peer's alerts are invisible to other nodes, and a node being down files no alert at all | **shipped** state, recorded as a limit |
| Delivery to a webhook, chat channel or email, and the leader-speaks-with-fallback arrangement, are designed and not built | **not built** - a design dated 2026-11-05 |
| The sweep's cost is unmeasured on a table where it would matter | **recorded** - absent from the test estate |
