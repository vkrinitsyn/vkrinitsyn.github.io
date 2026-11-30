---
published: false
---

# 1.24 Two-phase commit, and when it earns its price - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| A two-phase commit is required when one user-visible decision spans nodes and a constraint holds across them, and is a mistake otherwise | **asserted** - chapter 03's decision rule, derived from its definitions |
| A two-statement transaction at `half` on three nodes cost 23.6 ms at 42 transactions per second: 5.7 times PostgreSQL's synchronous replication to two standbys, 18% of its throughput | **measured** 2026-09-13 |
| Of 19.50 ms of origin waiting, prepare is 3.05 ms and commit 5.11 ms - 8.16 ms, 42% of the waiting | **measured** |
| The members' reported work for the two phases, 1.95 and 3.60 ms, is about half of their 11.20 ms total | **measured** |
| The cost fits about 11 ms fixed plus about 10.7 ms per statement, from 22.70, 39.31 and 44.08 ms for one, two and three statements | **measured**, with the fit **derived** by the project from those three points |
| A statement added to a transaction costs about what the whole two-phase commit costs | **derived** from that fit |
| Party members apply inside open transactions which the origin's commit asks each to prepare, using PostgreSQL's own two-phase commit | **shipped** |
| The node therefore needs `max_prepared_transactions` raised, and the apply pool is sized from it with a floor of 32 | **shipped** |
| A prepared transaction holds rows locked with no session present, and its existence is recorded both in the database and in the cluster's record | **shipped** state, **derived** as the root of the defect family |
| A two-statement transaction at `half` makes six sequential remote round trips | **measured** |
| Transport is 1.46 ms per round trip: wire 0.76 ms (52%), asynchronous stack about 0.70 ms (48%), protocol-buffer encoding 0.0022 ms (0.15%) | **measured** |
| Transport overhead is 34% of the transaction in every configuration measured, tracking round-trip count only | **measured** |
| PostgreSQL's synchronous replication does the same job in one round trip and ships to standbys in parallel: 4.03 ms for one standby, 4.15 ms for two | **measured** |
| Six round trips against one accounts for 5.7 times the latency | **derived** |
| The available tuning - one check-in per transaction, and overlapping the check-in with the fan-out, strictly sequential today - is worth 3 to 5 ms of 23.6 | **recorded** as the project's own estimate |
| Matching a single acknowledgement round trip is a protocol change rather than tuning | **recorded** - the project's stated conclusion |
| When a write registers nothing, the reply says so and the trigger skips both the prepare and the commit round trips | **shipped** |
| That skip measured 282 to 358 transactions per second at one client (+27%) and 803 to 1078 at eight (+34%), with 500 transactions producing 1000 modify calls and zero completion calls, and no prepared-transaction leaks at `half` | **measured** 2026-09-13 |
| The flag is stamped once in a wrapper rather than at each of five early returns | **shipped**, with the reason recorded |
| The client ORs the flag in and never clears it, because a transaction can touch several tables | **shipped** |
| The flag's sense is negative so the protocol default is the old behaviour, which makes it safe across a version skew | **shipped** |
| The peers' summed affected-row count must not be used to decide it, because a legitimate zero-row apply is indistinguishable | **recorded** as an explicit warning |
| A member stopped after preparing had a later rollback only recorded, and the prepared transaction held its rows for good; the database is now asked | **tested** - severe finding, fixed |
| A member that came back with the transaction prepared and no record of the subterm had a decided write applied over its locks and waiting for good; transactions found prepared at start-up are now looked up once and finished by the decision | **tested** - severe finding, fixed |
| A decision reaching a member whose process no longer listed the transaction left the row locked; a decision now finishes a prepared transaction by name when the database holds it, listed or not | **tested** - severe finding, fixed |
| An origin killed between prepare and commit sent a close from its restart, and a member closed its record as committed while never committing the transaction; a close now leaves a prepared record to its outcome | **tested** - severe finding, fixed |
| A close no longer closes a member's statements that never reached a prepare there; the record returns to its initial state and the catch-up brings the outcome | **shipped** - part of the same family's fix |
| The authoritative copy of a prepared transaction's existence is the database's, and every fix in the family moves the code from the record to the database | **derived** from the five fixes |
| A party member's participation in the two-phase commit had been optional: a failed statement or an unacknowledged prepare dropped the member and the rest went on, with only an abandon notice - lost in a partition - keeping its record from closing committed | **tested** - fixed so every member is a participant and such a failure rolls the transaction back on every node |
| That finding was observed as a node cut off mid-transaction which came back, read its subterm as held, never pulled it, and ended with the row missing and its version complete | **tested**; the project notes the path is not proven from logs alone, and the fixes close every path that can leave a record held without its rows |
| A duplicate insert committed although every party member refused it; now a member holding the key refuses it as a conflict, the leader checks an insert as it checks an update, and a party that has lost every member is vetoed | **tested** - the suite's first severe finding, fixed |
| The strongest level now means every node online, so a safe restart is an ordinary event | **shipped** |
| A two-phase commit with an optional participant guarantees what one round trip would while costing six | **derived** |
| A catch-up's write waited on a lock held by a prepared transaction whose outcome that same catch-up had to bring, so the node stayed behind for good; the wait is now bounded at twice the statement timeout, then rolled back as a gap the next catch-up closes | **tested** - severe finding, fixed |
| Row locks were held for good by party sessions whose origin's rollback never arrived; a session blocking a local writer now yields, one whose origin has decided is ended, and the status call that asks the origin had itself to be fixed | **tested** - severe finding, fixed |
| At the eventual level the two phases cost 0.14 ms together, because there is no party and nothing to prepare | **measured** |
| A cluster-level one-phase-commit knob exists and is off, with nothing published about it | **shipped** as a setting, **not built** as a documented behaviour |
| No measurement compares a two-member party with a larger one; every figure here is three nodes at `half` | **recorded** as absent |
| The wire measured is poor for gigabit, and a normal local network would put the transaction near 20 ms without changing the ranking | **derived** by the project from the measured hop cost |
| The single-stream transport measured 8% better on this serial workload - 23.69 against 25.65 ms - while the concurrency measurement recorded a regression | **measured** both ways; the project's conclusion follows the concurrent result |
| The `wal` level was unwired in every configuration measured, so the paired configurations were the same run twice | **tested** - the internal push fired zero times |
| The whole defect family was found under kills, pauses and partitions, with unit tests passing throughout | **tested** - and the subject of chapter 25 |
