---
published: false
---

# 1.01 The theorem, and the trap - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim in this chapter | State |
|---|---|
| The theorem, its proof, PACELC, the critique literature | published literature, cited below |
| Per-table consistency configuration (`nodes`, `half`, `at_least`, `sc`) | **shipped**, and exercised by the public checks; the reference is Chapter 16 |
| Zone, tier and origination rules enforced on the write path | **tested** - 100 live checks on a six-node, three-zone, two-tier lab |
| Rewriting a placement rule while the table is written to | **tested** - the reshape protocol, Chapter 22 |
| The three measured configurations above | **measured**, 2026-09-14, conditions as stated |
| Round-trip accounting: 1.46 ms transport per hop split 0.76 wire / 0.70 async stack / 0.0022 protobuf; 1, 2 and 6 sequential hops at 4.15 / 8.29 / 23.6 ms; 8.30 ms and 2.96 ms of transport, 34% in both | **tested** - cluster test 1, 2026-09-13, remote leader, three-node lab, c=1, `s2.sql` |
| 11 ms fixed plus 10.7 ms per statement, from 22.70 / 39.31 / 44.08 ms at one, two and three statements | **tested** - same round, measured directly rather than fitted from the two-statement case |
| ~20 ms on a healthy gigabit LAN, ~19 ms with the wire removed entirely | **derived** - arithmetic on the per-hop split. The 20 ms figure is the report's own; the 19 ms is the same arithmetic taken to its limit and is not achievable by any fabric |
| Checkin as 4.48 ms of a 23.6 ms transaction, and the largest avoidable cost in a cluster commit | **tested** for the figure, **asserted** for "largest avoidable" - it rests on the stage table of this round, where no other single stage is both larger and removable |
| The rig: Intel Core i5-4670, 4 cores, 3.40 GHz, AVX2 - `peak_tflops = 0.2176`, that is 217.6 GFLOPS | **recorded** in `bench/calibration.json` for the single-node calibration anchors. For the three-node rounds it is an **assumption**: those reports record each node's OS, glibc, PostgreSQL version, NIC and RTT, but not its CPU |
| It is a 2013 part because the work began on it about a decade ago, and it has stayed the reference machine since | **asserted** - the author's account of why the baseline does not move. The processor's generation is a matter of record; that it was the machine the work started on is the author's own statement |
| Faster silicon shrinks the local share and leaves the round trips standing, so a newer machine does not soften the argument | **derived** from the decomposition in the next section, where the transport share is 34% of a synchronous commit and is invariant across the three configurations measured. It is an inference from those numbers, not a measurement on newer hardware |
| `wal=half` | **not built** as of that run: the field was unwired and the push fired zero times |
