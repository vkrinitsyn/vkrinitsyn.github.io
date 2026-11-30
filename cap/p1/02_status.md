---
published: false
---

# 1.02 The workload is already partitioned - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| 80/20 read-write mix figures: 2360.3 / 1509.3 / 932.7 / 263.2 tps, read and write latencies per configuration | **tested** - cluster test 3, 2026-09-14, three-node lab, c=1, single samples |
| tps/TFLOP figures throughout this chapter, against `peak_tflops = 0.2176` | **derived**, and resting on the assumption stated in Chapter 01: the cluster reports do not record their CPU, so the denominator is taken from `bench/calibration.json`'s single-node anchors |
| Write-only figures: 4.410 ms / 226.8 tps baseline, 2.577 ms / 388.0 tps at `nodes=0`, 18.257 ms / 54.8 tps at `nodes=half` | **tested** - same round, re-measured baseline |
| Write share of elapsed time 71 / 85 / 96%, and degradation −91.7% → −86.9% | **tested** - derived arithmetic on the measured latencies, finding 4 of the same report |
| Concurrency curve 333-378 / 496.8 / 577.8 tps at `nodes=0` against 54.3 / 60.9 / 57.2 at `nodes=half` | **tested** - same round; convergence verified on 14/14 runs |
| Per-stage attribution: `cluster_save` 3.26 ms at `nodes=half` of which fan-out 2.95 ms, against 0.16 ms at `nodes=0` | **tested** - same round. Note that `cluster_save` is not the whole statement; the remainder is accounted for in Chapter 14 |
| `nodes=0` read latency below plain local PostgreSQL (0.075 vs 0.153 ms) | **tested but not relied on** - the report itself warns the 80/20 figures are 9-15% below the prior round and that single samples cannot be separated from run-to-run variance. Used here only to support the weak claim that reads are not made meaningfully more expensive |
| Partitioning by a business entity such as `user_id` as the primary intended use | **design** - it is the first use case in the shard design document, and the mechanism that derives it at runtime is **tested** (Chapter 19) |
| Read-dominated, entity-scoped workloads as the *general* shape of transactional applications | **asserted** - an observation about schemas, supported by one lab profile and by the workloads this system replaced, not a surveyed result. The falsification list in §Where the claim fails is the honest boundary of it |
