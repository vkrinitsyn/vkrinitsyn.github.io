---
published: false
---

# 1.14 The write path, statement by statement - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| A write has five stages - checkin, `set_data`, the modify fan-out, prepare, complete - with the first three per statement and the last two per transaction | **shipped** |
| Checkin is one round trip to the leader per write statement, and a collision is refused `40001` at once rather than waited out or repaired inside the statement | **shipped** |
| The party members apply synchronously inside transactions they leave open, and those are completed with PostgreSQL's own two-phase commit | **shipped** |
| The remaining members receive committed row images asynchronously and apply them in subterm order | **shipped** |
| What crosses the wire is the computed value, not the delta: the statement is evaluated once, on the node holding the row | **asserted** - the author's statement about the cluster, consistent with the apply path replaying row images and with chapter 09's severe finding as the cost of getting it wrong |
| Peers cannot re-derive or repair a value, so apply order is load-bearing | **derived** from the above and from the measured ordering defect below |
| One subterm inversion at position 253 of 351 applies lost exactly 98 rows | **measured** - the ordering defect, recorded with its arithmetic in the test report |
| Each node keeps a per-term contiguous high-water mark of materialised subterms, holds out-of-order arrivals until the gap fills, and applies anyway after a bounded timeout with a loud log line | **shipped** |
| The mark must be set from both the asynchronous apply path and the synchronous party modify, because at `half` a peer receives a given subterm through exactly one of them | **shipped**, and the subtlety the fix turned on |
| Per-row apply ordering, allowing more parallelism than per-subterm ordering | **design** - deliberately not attempted |
| Per-statement stage costs are `cluster_save` 0.16 / 3.26 / 5.44 ms across `nodes=0`, `nodes=half` with a local leader, and `nodes=half` with a remote leader, with checkin 0.12 / 0.27 / 2.50 and fan-out 0.00 / 2.95 / 2.64 | **measured** - three-node rig, concurrency 1, ICMP RTT 0.75 ms, `peak_tflops = 0.2176`; two sessions, as the caveat states |
| With a local leader a `nodes=half` transaction is down to four remote round trips, about 13.6 ms of the 18.3 measured; `nodes=0` has none | **measured** |
| The origin waits 19.50 ms of which remote nodes report 11.20 ms of work, leaving 8.30 ms - 34% - and at `nodes=0` 4.50 against 1.54, leaving 2.96 ms, also 34% | **measured** |
| Of the 19.50 ms the origin waits, 11.34 falls before the client's `COMMIT` and 8.16 at the commit, so the commit is the smaller half | **derived** - arithmetic on the per-transaction breakdown, and the measured form of chapter 11's argument about where in a transaction the trigger sits |
| The 34% tracks round-trip count and nothing else | **derived** - the same share at six crossings and at two, with the per-hop transport of chapter 01 multiplying out to within 6% of both |
| PostgreSQL synchronous replication does the same durability job in one round trip, in parallel to both standbys - 4.03 ms with one, 4.15 ms with two | **measured**, and the baseline the ratios are against |
| The local trigger path is four unix-socket gRPC calls per transaction at about 415 µs, 96% inside libcurl's own work, about eleven syscalls a call | **measured**, with propagation off so only the local path runs |
| Protobuf is 0.0022 ms for all four operations of a round trip, measured directly on a 149-byte row message | **measured** |
| `wal=half` in the configuration labels is inert: the field was unwired and the internal push fired zero times | **not built**, as chapter 01 records it |
