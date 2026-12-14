---
published: false
---

# 2.12 Why schema is the hard part of high availability - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources are short-named below. `sge_worker.md` is `yt-cluster/sge_worker.md`
(status header 2026-11-04, at `sge` 2.3.0 and `ytserv` 1.20); `rdbm.md` is
`yt-cluster/rdbm.md` (2026-09-19, headed "Analysis only - nothing here is
implemented"); `rollout.md` is `sge/rollout.md` (the rollout change request of
2026-12-01, design throughout) and `version.md` is `sge/version.md`;
`topology-todo.md` is `yt-cluster/topology-todo.md`; the three scripts,
`env.sh`, `run_a.sh` and the defect list `PLAN.md` are in
`yt-cluster-lite/tests/topology/`.

Refreshed 2026-12-02, after the tests-and-CI re-verification against `sge` and
`schema_guard` at 2.6.0 and against the gate's own source, and for the figures
placed in the chapter since this file was written.

Material the chapter hands forward rather than carrying: the compatibility
lists, the expand/contract walkthrough and the dropped-column defect to 2.11;
the roll's mechanism, its workers and script transport to 2.13; reading state
across nodes and recovering a halted roll to 2.14; the estate accounting, the
F4 cache defect and the assertion-by-assertion reading of `38_sge_worker.sh` to
2.17; history by checksum per environment to 2.02. Those claims have no rows
here because the chapter no longer makes them.

| Claim | Status |
|---|---|
| A cluster mid-roll is a correct implementation of two schemas at once, traffic served by both, for as long as the roll takes | **shipped** - `sge_worker.md` opening rule, stated as the subsystem's one rule |
| Shortening the window does not make an incompatible change safe | **shipped** - the same rule, in those words |
| No length is published for a roll, and so none for the window | **derived** - no document read for this chapter gives a duration, on any cluster size; the absence is the finding, and R3 forbids supplying one |
| A roll has no deadline: a migration may take hours, and a script that never ends keeps the roll `rolling` | **shipped** - `sge_worker.md` checking-state section |
| The window is at least the sum of the per-node runs, plus the thirty seconds the worker waits on a node that is away | **derived** - arithmetic over the serial order and the away-wait of `sge_worker.md`'s rolling section; no source adds them up |
| The window is bounded from above by the migration, not by the cluster | **derived** - the consequence of the two bounds above |
| DDL does not travel on the replication path; a migration is a second distributed protocol over gRPC rather than WAL traffic | **shipped** - `sge_worker.md`, stated as what the integration is *not*. The replication mechanics it rests on are Part 1 chapters 08 and 14 |
| One `ALTER TABLE` on one node is itself a divergence | **tested** - `86_schema_block.sh` stages exactly that to raise the gate |
| `sge migrate` run by hand stays one node, one database, no roll | **shipped** - `sge_worker.md`; `sge/README.md` |
| A `yt:roll` row starts a roll on the node it was written in - any node, the leader not required - and that node is the origin | **shipped** - `sge_worker.md` rolling section |
| Each node's run is an ordinary `sge` deploy against its own database, keeping its own history rows, and no node reads another's rows or needs another's credentials | **shipped** - `sge_worker.md`, what the integration is, and the rolling section |
| Origin first, then the followers, the leader last, because a leader taking DDL locks stalls most expensively and the change has been proven on every follower by then | **tested** - `sge_worker.md` for the rule and the reason; `38_sge_worker.sh` asserts the order |
| Serial rather than parallel on purpose: every node not migrating is up and serving, and a failure halts with a known number of nodes migrated | **shipped** - `sge_worker.md` rolling section |
| The roll works end to end under failure | **tested** - `38_sge_worker.sh` in the nightly |
| A member never drops a column it does not have (decided 2026-10-12, strict) | **shipped** - `sge_worker.md`, writes-while-rolling section; the `32_schema_change.sh` header records the decision and its date |
| A write on a migrated node reaches the lagging members as a statement naming a column they lack and fails with `party short` or `no response from any nodes`; a write on an unmigrated node commits and replicates to the migrated nodes too | **tested** - `sge_worker.md` for the rule; `32_schema_change.sh` rolls a change under writes and asserts the asymmetry |
| A failed write leaves nothing behind on any node, and nothing fails once every node has the change | **tested** - `32_schema_change.sh` records the id of every write that failed, asserts that no node holds a row for any of them, and asserts that none failed more than thirty seconds after the roll ended, that margin being one write's timeout of slack |
| The magnitude of failing writes across a real mixed window, as a share of the offered load | **derived** - no source publishes a rate or a count; the chapter states the gap instead of estimating |
| No cluster-side quiesce of a single table exists today, so the obligation is the operator's: pause writes to the changing table for the length of the roll, or let the application retry | **shipped** for the remedy - `sge_worker.md` writes-while-rolling section states the pause-or-retry choice in those words. That there is no feature for it is **derived**: no source records it as an absence, and the "Not built" list has four items, none of them this |
| A forced roll of an incompatible change, run all at once with writes to the changed tables paused | **design** - `rollout.md` decided answer 8, dated 2026-12-01, in a document that states nothing is built yet |
| A member not yet migrated dropping a column the roll's diff names as new, while the row holds that column's default or NULL | **design** - `rollout.md` answers 1 and 7; it would relax the 2026-10-12 strictness rule above, and nothing of it is built |
| The two categories - backward compatible, or schema-adaptive code deployed before the migration and never with it - and that anything else is not a roll | **shipped** - `sge_worker.md` compatibility section. The per-category lists are 2.11's |
| An incompatible change breaks the unmigrated and the migrated halves at once, so no deployment order rescues it | **derived** - the consequence of the strictness rule and the classification taken together; no source states it in one sentence |
| `sge` cannot detect an unsafe change, because whether a column is still read is a fact about application code | **shipped** - `sge_worker.md`, in those words |
| The agent invariant - never assume a migration is backward compatible, and if category (1) cannot be shown, say so and stop | **shipped** - `sge_worker.md` agent invariants, the fourth |
| The plan-review-apply path has no classification step, and no history row, plan digest or config field carries the category a change was declared to be | **not built** - `sge_worker.md` gap table, row 7 |
| A compatibility verdict taken from the schema a migration leaves, diffed against the schema before it, carried on the roll's row, with an incompatible roll refused unless forced | **design** - `rollout.md` decided answers 2, 3 and 8, 2026-12-01. `sge diff`, its rule set and `sge::dbm_rollout::diff` are **shipped** in `sge` 2.6.0, published 2026-12-02. The cluster's half, the verdict on the roll's row and the forced roll, is **design**. **Updated for 2.6.0** |
| Expand and contract is three rolls, each individually safe, and a rename is expand and contract with a copy in the middle | **shipped** - `sge_worker.md` expand/contract section |
| The contract step is always an explicit versioned `V...sql` script and never a YAML declaration, because SchemaGuard YAML only adds and amends, and because the gate holds a column one node still has out of comparison until the drop has rolled everywhere | **shipped** - the same section; both reasons are its own |
| A schema gate runs before any row checksum, in `ytserv/src/state/schema.rs`, listed as S0, so a column skew reports as one schema difference rather than N divergent rows | **shipped** - `topology-todo.md` section 1.4 and its summary row, in those words |
| The verdict has five values - `Clear`, `Covered`, `Amendable`, `Unknown`, `Differs` - and only `Differs` stops the compare, `Unknown` explicitly not being a block because a gate failing closed would stop reconciliation cluster-wide on every leader restart | **shipped** - `ytserv/src/state/schema.rs`, the `Verdict` enum and `permits_compare`, which is a single `matches!` on `Differs`; **tested** by `only_a_differs_verdict_stops_the_compare` in `schema_test.rs`, which names all five. *Corrected twice: first cited to `topology-todo.md` section 1.4, which carries neither the verdict names nor `Unknown`, then to the header of `86_schema_block.sh`, which calls the verdict three-valued and leaves `Amendable` out. That header is stale against the code, and the code is the source* |
| `Amendable` is the verdict where every differing column is one SchemaGuard would amend under the cluster's `sg_migration` (`sg_amends`, with `with_size_cut`), and it does not stop the compare | **shipped** - `schema.rs`, the partition into amendable and rest before the `ignore_col` test. Added because the chapter now names all five values and the figure draws them |
| `yt_info('W')` names the table and the differing column and offers an `ignore_col` suggestion usable as it stands | **tested** - `86_schema_block.sh` assertions 1 and 2; `topology-todo.md` section 1.4 for `yt_info('W')` driving and reporting the gate, and its `suggested_ignore` row for *suggest, never apply* |
| While the gate holds a table, reconciliation neither compares nor repairs its rows, and converging the schema clears the gate unaided within seconds | **tested** - `86_schema_block.sh` |
| The gate does not refuse writes: across a roll under writes, rounds did leave a node of the other shape out, no table was left held out afterwards, and the per-node counters show no row blocked for writes at any point | **tested** - `32_schema_change.sh`, the rule in its header and the counters checked at its later assertions |
| What a cluster whose nodes disagree about a column loses is the consistency *check*, not the data path | **derived** - the three gate properties taken together |
| The stronger form - that such a cluster has no consistency left to defend - as the author's position rather than as behaviour | **asserted**, and unconfirmed. It is published at `cap/p2/00-part.md`, and no source read supports it; the chapter names that page, states the narrow claim, and queues the question |
| Ordering a migration against in-flight DML is the correctness problem a cluster has and a single database does not, the current integration does not address it, and the operating instruction is not to roll under heavy write load on the tables the migration touches | **not built** - `sge_worker.md` states both the non-coverage and the instruction |
| What a deeper integration would look like: one WAL subterm per applied migration, the strongest commit mode, and a wait for the applied high-water mark | **design** - `rdbm.md` section 3, 2026-09-19, in a file headed "Analysis only - nothing here is implemented" |
| Pillar 19's claim that each migration is ordered against ordinary writes on every node, and that it ships in the package and is configured in the same table | **external**, and contradicted - `yt/pillars.md` pillar 19, denied by the subsystem's own status in `sge_worker.md`. There is also no setting: `yt_config`'s only roll-related switch is `sge_all_at_once` (`sge_worker.md`, All at once). Its "otherwise the nodes stop agreeing about what their data means" is the diagnosis this chapter is built on |
| There is no HTTP way to start a roll: a database connection and an insert are the whole interface | **not built** - `sge_worker.md`, its "Not built" list, first item |
| `yt_info('E')`'s `sge` row says `off`, `idle`, `rolling` with the node count, or `halted`; any node also answers about a roll over gRPC, and `sge info` returns one node's deployment status as JSON | **shipped** - `sge_worker.md` checking-state section, which opens with the gRPC answer and closes with `sge info`. *Corrected: the chapter called `yt_info('E')` the only live view and `n of m` the whole of the progress reporting; the section contradicts both* |
| Each node's `sge_history` holds that node's part only: the local worker writes its row with `target` naming the node, and a node reads only rows naming itself, so the rows a physical copy brings are not its own | **shipped** - `sge_worker.md` rolling section, the move. *Corrected: the chapter also read `target` as scoping per database and environment and inferred cross-environment promotion from it; that reading is `rdbm.md`'s, promotion is on `sge_worker.md`'s "Not built" list, and both are now out of the chapter* |
| The history is the only record of which nodes carry which schema, and the rule follows from that: never mark a node's row done without having applied to it, because a false entry is worse than the failure it hides | **shipped** - `sge_worker.md` recovery section and agent invariant 1, which ground the rule in exactly that fact. *Corrected: the chapter derived the rule from `checksum`, which freezes what a version is and says nothing about whether a node applied it* |
| `38_sge_worker.sh`: twenty-seven assertion groups (W1 to W27), in the nightly, about twelve minutes on the container fixture | **tested** - the script's own header for the groups; `run_a.sh` for the nightly membership and the duration |
| `86_schema_block.sh`: five numbered assertions and ten checks in the run record, in the nightly, the fifth assertion being that an undrifted table beside the drifted one is *not* held | **tested** - the script's "What is asserted" list for the five; `PLAN.md`'s capability table for **10/10 PASS**, which the script's own seven `ok` and three `check` calls account for. Its header still calls the verdict three-valued, which is stale against `schema.rs`: the script is what needs correcting, not the chapter |
| `32_schema_change.sh` rolls a change by hand under a writer cycling through every voting node, compares every node's schema before and after, and asserts the gate reporting the window and clearing | **tested** - the script |
| That script is held out of the nightly group run, on the owner's call, since 2026-10-12, until a TCP-attached spare node stops missing rows committed during a roll, and is run by hand meanwhile | **not in the nightly** - `run_a.sh` carries the hold, its date and its reason (its S7/S8 on n7). The chapter outline recorded this as "tested, in the nightly"; that is stale, and the prose says so instead. Re-checked 2026-12-02: the hold is still there, `PART_2` is `38_sge_worker.sh 39_s3_blob.sh`, and the script is in no group list |
| The node that failure concerns is in the roster and a full member, outside the quorum, and can never be the PostgreSQL main | **shipped** - `env.sh`, which defines the TCP-attached spares in those terms (`membership.md`, Forever-Spare): full `etcd` and `rppd` members, in the roster, not in the quorum. Added because this clause mitigates an open failure and had no evidence row |
| `ytserv` shells out: `sge` executes scripts through the `psql` client and a git source through `git`, so both must be on every node, and the local worker runs on its own thread because that call blocks | **shipped** - `sge_worker.md`. The rule it breaks is `rdbm.md`'s, stated of `ytserv` by name - "`ytserv` cannot acquire a subprocess dependency on a client binary" - and that file is **design** only |
| The cross-node compare keeps column names, types and the primary key; `NOT NULL`, foreign keys, unique and check constraints, indexes, triggers, functions, views, sequences, grants and policies are outside it, while a whole-schema compare by `pg_dump` exists on demand | **shipped** - `sge_worker.md` gap table, row 3, for the scope; the `pg_dump` comparison is **tested** by `38_sge_worker.sh` W25 |
| A CI can name one commit on both the plan row and the apply row so the same scripts run, but nothing is tracked between a plan and its apply, so a database changed in between is not detected | **shipped** for the one-commit path, **not built** for the tracking - `sge_worker.md`, plan/apply section and its decided design, point 2 |
| Telling every node at once shortens the mixed window rather than widening it, and what it gives up is the serial roll's known number of nodes migrated at a failure | **shipped** - `sge_worker.md`, the all-at-once setting. The outline described this setting as deliberately widening the window; the source says the opposite, and the chapter follows the source |
| The worker refuses to start if a roll is in progress or abandoned; two rolls started in the same moment are documented as the operator's to avoid; and sequencing one migration across several databases of one cluster is answered by no source read | **shipped**, with a documented limit - `sge_worker.md`, rolling and recovery sections |
| There is no down migration: transactional rollback inside a script only, and after a roll that succeeded and was wrong the only move is a new forward version | **shipped** - `sge/README.md` key features, and no source read describes a down migration. That a roll halts rather than carrying on is **tested** by `38_sge_worker.sh` |

Re-verified 2026-12-02 and unchanged: `sge`'s own end-to-end harness
(`.github/workflows/e2e.yml` and `e2e/run.sh`, whose D1 covers `sge diff` and
whose Y1 and Y2 cover a roll across a three-node YT Cluster) is part of `sge`
2.6.0 and ran on its release push, run `46928947673`; this chapter does not rest
on it. `schema_guard`'s `tests/e2e_evolve.rs` and its new `e2e.yml` are committed
and do carry the suite as far as SQLite and MySQL, but this chapter makes no
claim about either, so no row changed for them.
