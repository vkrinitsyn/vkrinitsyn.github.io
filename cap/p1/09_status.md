---
published: false
---

# 1.09 The bill for avoiding it - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| A rule is either enforced by something that cannot be bypassed or it is not enforced; an unenforced rule returns as a business event with a department attached | **asserted** - claim 5 in operational form, and the organising argument of the chapter |
| The five shapes - double booking, oversell, duplicate account, lost acknowledged write, operation that never returns - are the business faces of the failures catalogued below | **asserted** as a classification; each shape is matched to a published finding in the sections that follow |
| The costs attributed to each shape in the first table are reasoning about consequences, not measurements from this system | **asserted**, and marked as such: no field incident data is published in this book |
| A lost acknowledged write is the one failure whose rate the business cannot measure, which is why claim 13 treats it as disqualifying rather than tunable | **asserted**, and the mechanism is the one measured below: a zero-row apply is not an error anywhere |
| A duplicate insert committed although every party member refused it; the fix carries a member's refusal to the leader, checks `INSERT` as `UPDATE`, and vetoes a transaction that lost every member | **tested** - severe finding 1 in the published record, fixed and retested; chapter 07 has it in full |
| A node that is behind can write on data it does not hold, satisfying its constraint against a smaller world; the fix refuses its writes until it holds what the members hold | **tested** - severe finding 2 in the published record, recorded as stale writes and read skew |
| Before the fixes, the pre-fix build produced invalid runs with lost updates, incompatible list orders, divergence, a leaderless cluster and sessions holding locks for good | **recorded** - the published record's own before-and-after statement |
| The target held to afterwards permits stale reads and no lost, duplicated or diverging write | **tested** - Elle `cursor-stability`, named as the suite's checker target |
| 298 of 300 applies logged zero rows affected and were accepted as success; the nodes never converged; the statement chain itself was correct, and with a two-second gap the same path applied 100% correctly on all three nodes | **measured** - the replication cost profile, at the cheap setting |
| Giving applies a single ordered consumer took zero-row applies to 0 of 300, DIVERGED to CONVERGED, and 8.71 ms / 115 tps to 8.29 ms / 121 tps | **measured** in the same session; the gain is explained by the ordering sitting off the originating transaction's critical path |
| Convergence then held under concurrency: `nodes=0` at 110.8 and 93.3 tps, `nodes=half` at 41.1 and 42.7 tps, for 4 and 8 clients, with zero failed transactions | **measured** in the same session |
| A node back from a pause opened a term's log twice, so a commit found no record and was never sent: every member held the transaction prepared, rows locked, copies different | **tested** - severe finding 13 in the published record |
| Row locks held indefinitely where a transaction's origin had decided but its rollback never arrived; the fix makes a blocking session yield and ends one whose origin has decided | **tested** - severe finding 5 in the published record |
| A client hang converted into `40001` so the application can retry and the catch-up can land | **tested** - a warning-class finding and its fix; offered as the chapter's pattern, that the correct outcome of a failure is an error |
| The ledger is 51 findings, every one fixed and retested, none critical: 24 severe, 21 warning, 6 low; after the fixes, 16 passing runs across six case definitions | **tested**, and published by the project itself |
| The severe class is bounded - the damage stays in that row or that node - and the warning class is availability with no data difference | **recorded** - the project's own severity definitions, quoted as the bound on the guarantee rather than as a claim of harmlessness |
| The alert sink exists: one call, logging first and persisting second into a node-local unreplicated table, a five-minute repeat hold, never failing its caller, readable over SQL | **shipped** |
| Delivery to any outside channel is not built; a node that is down files no alert, and a peer's conditions are not visible from other nodes; an outside monitor is the design's answer to a cluster that is entirely down | **design** - stated as a design in the source, and repeated here as a design |
| None of the five shapes are unique to clusters; a single instance has one failure mode instead of five; and the mechanisms that refuse these failures cost what chapter 08 measured | **asserted**, and offered as the limits of the chapter |
