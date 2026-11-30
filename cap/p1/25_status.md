---
published: false
---

# 1.25 Nine defects and 231 passing tests - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| The estate is a six-node laboratory, three zones and two tiers, on PostgreSQL 18, as of September 2026 | **recorded** - the project's own published header |
| 100 live checks across 11 scenarios, plus a migration suite against a live database | **tested** - the published scenario table sums to exactly 100 |
| 231 unit tests, 173 in the server and 58 in the operator tool | **recorded** |
| Nine defects, every one found by running a live cluster, none by a unit test, all of which passed throughout | **tested** as defects, **recorded** as the attribution |
| The nine live in parameter binding, start-up ordering, transaction scope and log levels - the seams a stubbed dependency cannot reach | **derived** by the project from its own nine |
| A commit threshold counted against the cluster while the party was filtered by scope, with an unsigned subtraction below zero presenting as a twenty-digit node requirement | **tested** - chapter 19's defect, fixed |
| The repair's key lookup and the repair's write each failed on a parameter type inferred from a cast, the second reachable only once the first was fixed | **tested** - chapter 23's defects, fixed |
| One optional value encoding three distinct facts flipped ownership onto a node holding zero rows | **tested** - chapter 22's defect, fixed |
| The backfill's monitor ticked before the peer list was populated and returned early and silently | **tested** - fixed |
| The copy's insert re-entered the cluster write path, so the conflict appeared on the peer | **tested** - fixed |
| Trigger creation and the configuration write shared a transaction, so a refusal on a non-leader rolled back both and left the node with neither | **tested** - fixed |
| Which nodes were affected depended on which node won the last election | **derived** from the mechanism and observed in the measured bootstrap |
| On a fresh six-node cluster the bootstrap registration succeeded on five nodes and failed on one, leaving one node in six able to originate a write and five silently inert | **measured** |
| The fix suppresses the trigger for the configuration write, puts it in its own subtransaction, and makes registration purely node-local | **shipped** |
| Node-local is the correct semantics because creating a trigger is local data definition and never replicates; letting only the configuration row travel left peers with a row for a table with no trigger | **asserted** by the project as the right semantics, with the reason given |
| A cluster that cannot elect a leader must still be installable | **asserted** - the project's stated principle |
| The absence of recent writes was indistinguishable from falling behind, producing 6,613 demotions, every peer marked spare and all writes refused | **tested** - fixed |
| A suppression flag was a session setting whose dotted name PostgreSQL accepts without anything being defined, so it silently did nothing | **tested** - fixed |
| A digest comparison of two empty tables passed, printing agreement for a day while both sides held zero rows; digest comparisons now refuse to run below a required row count | **tested** - the harness's own defect, fixed |
| A cluster write dying between prepare and commit left a prepared transaction holding table locks across a database restart, so the next run's opening drop blocked and the run produced no output at all | **tested** - the harness's own defect, fixed |
| Restarting a container did not pick up a rebuilt image, and several rounds of "the fix didn't work" were the old binary; the deployed executable is now searched for a string from the change | **tested** - fixed |
| A strict shell with a non-matching search in a command substitution killed the script with no summary line, so finding nothing looked identical to never finishing; it cost the migration test its final two checks on the run that first went green | **tested** - fixed |
| A multi-row transaction replicates intermittently in this estate, so a seed must use single-row transactions | **recorded** as a harness rule, with the behaviour **tested** |
| Verifying a seed on one node and asserting on another reported an expected value against an empty result, which read as a failed update when the seed had never arrived | **tested** - fixed |
| In the final round two failures were correct about the cluster and imprecise about what they measured: one raced a flip that lands seventy seconds after the data, and the other counted every unresolved alert on a shared sink | **tested**; the product behaved correctly in both |
| Roughly half the failures in the whole effort were assertions rather than defects | **recorded** - the project's own estimate |
| Three times the right response was observability rather than logic: the backfill result, the comparison verdict and the refusal to start a move were logged below the level production runs at | **tested** - fixed |
| A move stuck for three minutes produced a configuration row, a hundred lines of activity and no word about the blockage | **tested** |
| A once-per-operation result must be logged at the level the system runs at, and state transitions should log on change | **asserted** - the project's stated rule |
| Every live scenario is a happy path: no node killed mid-write, no partition, no leader loss under load, all writes serial | **recorded** - the project's own scope statement |
| The live estate and the fault-injection estate are different machines, workloads and years, and their totals may not be added | **derived** - this book's own reading rule |
| One move that refused to flip survived a three-minute wait and has not recurred; instrumentation means a recurrence will name its cause | **recorded** as open |
| Four of the nine were a rule that held on one path and not another | **derived** by the project from its own table |
| Verification built for the migration gate turned out to be what the query planner needed, so it paid for itself twice | **derived** by the project |
| Nothing measures what the 231 unit tests prevented | **recorded** as absent, and named as the limit of this chapter's argument |
