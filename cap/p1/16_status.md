---
published: false
---

# 1.16 Consistency as configuration - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| A table's settings are one `A`-module row keyed `schema.table`, holding an encoded `CfgTabl`, written by `yt_setup` on every node with the trigger suppressed, by the operator's interface, or by a move job in a cluster transaction | **shipped** |
| Table configuration lives in the table's own database, and cannot be centralised because a PostgreSQL function cannot write across databases | **shipped**, and the impossibility is the project's own reasoning |
| The stored row is sparse and the effective value resolves at read time: table row, then database override, then catalog default, then compiled default | **shipped** - built as the combined-configuration work of 2026-10-13..16 |
| A stored `0` therefore does not mean "no timeout", and only the effective view tells an operator what is in force | **shipped**; that this has cost debugging time is **recorded** - one Jepsen build found a setup whose settings never took effect on a node |
| The commit level is a mode plus a node count that includes self, where a count of zero means "not configured" | **shipped** |
| The five levels are none, nodes with count 0, nodes with count *n*, half, and all | **shipped** |
| `all` means every node online at that moment, never below a majority of the node set, and a Down member takes no slot | **shipped**, and the rule is the author's stated intent |
| `half` counts a Down member in its denominator and excludes Spares | **shipped** |
| `nodes` with count 0 is strong on write and eventual on read, not reduced durability: three writable nodes at 388 tps against one at 227 | **measured** - chapter 15's rig and configuration |
| A level also decides what recovery treats as valid data: under all or half a gap a majority does not hold is rolled back, and under a single node that node's copy decides | **shipped**, after the Jepsen run that committed nothing for 300 seconds |
| A transaction runs at the strongest level among the tables it writes | **shipped** - the same fix |
| Sequential consistency is a separate three-valued field: off, on with a fixed node set and a conflicting commit refused - `55409`, or `40001` where a retry would merge onto the other write - and on with leases | **shipped** - `ytserv/src/state/checkin.rs` 1743-1758 (`checkin-row-conflicts-seq`) through `concurrent_refusal` 2913-2925; `locales/en.yml` 1255-1256, 1274 |
| Leases sit above sequential consistency because a lease lets the holder mint subterms locally, which the leader's conflict scan cannot see, and that is sound only where conflicts are refused rather than merged | **shipped**, and the reasoning is the source's own |
| The merge rests on the law `Base + patch_A + patch_B` equals `Base + patch_B + patch_A` when the two patches are disjoint, and the later one is refused when they are not; `jsonb` paths are computed by the server's own code, and the published `diff_doc` runs only for positional array changes, BSON documents and the schema gate | **shipped** - `ytserv/src/ycluster/merge.rs` (`diff`, `merge_order`, `merge_bson`), `state/schema.rs`; the law is `diff-doc-rs/README.md`'s stated guarantee; sources as in `p4/16_status.md` |
| A merge refusal surfaces as `55409` | **tested** - run `20261204-133615` `topology-1`, `96_jsonb_merge.sh`: "the intersecting write is refused with 55409"; `96b_merge_more.sh` four more `55409` refusals |
| With sequential consistency off and a changed-field set matching the merge rule, the write runs its two-phase commit on non-intersecting nodes and the others receive the patch afterwards | **shipped** per the protocol's own description; this book has no measurement of that path |
| The merge runs at any level, `half` and `all` included; only `merge_async` needs `nodes` with a count of one or more | **tested** - run `20261204-133615` `topology-1`: `96_jsonb_merge.sh` section 2 under the default `half` (script line 36) and section 3 under `all` (line 375) both pass; `merge_async`'s condition from `p4/17-documents-mongodb-api-jsonb-and-commuting-patches.md` and `ytserv/merge.md` |
| The `wal` level is accepted, stored, displayed and ignored: the internal push fired zero times in every measured configuration | **not built** - the field is unwired; both test configurations labelled `wal=half` were plain `nodes=0` and `nodes=half` |
| The remaining fields are timeouts, merge, recon, `ignore_col`, `filter`, `db_source`, zone routing, shard placement with its four placement choices, four commit hooks, and parallel apply | **shipped** as fields; each mechanism is its own chapter's claim |
| The ClickHouse sink appends on insert and update, propagates neither delete nor truncate, and logs a failed push without failing the transaction | **shipped** |
| Parallel apply requires the flag on every table in the subterm and on every table one foreign key away in either direction, and rolls back and re-applies in order on any miss | **shipped** |
| The four refusals an application must handle are `55409`, `40001`, `55000` and `0A000`; `55409` takes every conflict a retry would run over (`[rmw]`, sequential consistency, a merge's intersecting patches), `40001` every one a retry resolves | **shipped** - `ytserv/src/state/checkin.rs` `concurrent_refusal` 2913-2925, `[rmw]` 1610-1617, in-flight keys (wait-die) 381, 559, 602; lower subterm `state/cluster.rs` 156-163; `55000` `state/recon.rs` 3129; split tested in `unit.log` `a_conflict_asks_for_a_retry_only_when_one_merges` (run `20261204-133615`) |
| `half` with reconciliation off let a diverged row drift for a whole run; every divergence now goes under repair whatever the field says, blocked cluster-wide with `55000`, re-checked every minute, repaired from a majority | **tested** - Jepsen finding 29, fixed |
| A gap no node held, with one member unreachable all run, held every write to every synced table | **tested** - Jepsen finding 37, fixed by the strongest-table rule |
| A gap held in flight by one member gated every synced table; it now gates only the rows that transaction writes | **tested** - Jepsen finding 41, fixed |
| A table placed by zone or shard is refused `half` and `all` where the row is written, in the server and the tooling, because its party is sized from its holders rather than from the cluster | **shipped** - built 2026-10-27 |
| The holder-count rules are warnings rather than refusals, re-checked on every node's reconcile, re-filed every five minutes, and resolved when the table complies | **shipped** - the owner's decision, so that nothing already running breaks |
| `nodes=0` is safe only with one writing source; a row written from two has no right copy, the higher subterm from its own source wins, the row is blocked until the copies agree, and a same-term-same-subterm pair is resolved by hand | **shipped** as behaviour, **recorded** as a caveat in the test document; nothing refuses the configuration |
| Two nodes is the ordinary answer, half the cluster the rare dictionary, every node the refuse-conflicts case | **asserted** - chapter 03's claim 11, here with the price list beside it |
| A misfiled configuration name once made every registered table fall back to defaults silently; the natural key closes the class | **shipped** - the key change is part of the combined-configuration work; that it removed this specific fault is **derived**, and queued for the author |
| No statement like `SYNCHRONIZE TABLE ... WITH QUORUM = ALL` exists; the interface is the encoded row | **not built** - the architecture note describes an interface, not the mechanism |
