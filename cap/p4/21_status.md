---
published: false
---

# 4.21 Measured model quality, and the guardrail - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read. Public: `yt-cluster-lite/tests/nightly/logs/20261204-133615/llm.log`
240-440 (setup, model-service, cluster and question lines, totals) and
`unit.log` 1344-1498 (`llm::` tests, all `ok`);
`nightly/logs/20261204-050027/llm.log` (grep of `type`/`refused`/`plan`
lines and totals, 101 PASS, 0 FAIL); `nightly/results.yaml` (all `llm`
entries parsed: 96, 95 at 101/0 in 7-22 min, `20261129-062042` 0/1 34 min,
rerun `20261129-124450` 101/0, header and those two entries read in full);
`nightly/coverage.yaml` in full (run `20261205-042014`); `nightly/nightly.sh`
30-49 and 836-868; `yt-cluster-lite/tests/llm/README.md`, `report.md`,
`results.md`, `test.sh`, `probe.sh`, `data/grade.sql` in full; grep of
`lib.sh`, `up.sh`, `node/entrypoint.sh`, `data/pg.sql`, `data/ch.sql`.
Internal: `yt-cluster/llm/agent.md` 201-363, `yt-cluster/llm/llm2.md`
210-317 and 544-748; `yt-cluster/ytserv/src/llm/ch.rs` 420-447,
`ytserv/src/llm_test.rs` 735-895, `ytserv/src/llm.rs` 1020-1030 and
1148-1156, `ytserv/src/llm/catalog.rs` 534-546, `ytserv/src/llm/route.rs`
461-473; grep of `yt-cluster/arch1_22.md` (three LLM lines);
`signon/README.md` 30-46. Book: `cap/p4/20` and `20_status.md`,
`cap/p3/01` §The aim the rest of the part is held to, `cap/p3/14` §A
statement a language model writes is filtered like a person's, `cap/PLAN.md`
§2 and the Part 4 table.

Run provenance: both `llm` runs install deb `yt-cluster_1.21.11` (an
unpublished build; chapter 20's status records the llm module identical at
`v1.21.7`). Both report `ytserv 1.21.11` on all three nodes. The suite's
own log names are `results/run-20261204-161032.log` and
`results/run-20261204-061112.log`.

## What the suite asserts

| Claim | Status |
|---|---|
| The `llm` suite is the only measurement of `yt_llm()` with a run log behind it | **derived** - no other run log found; per-model figures in `llm2.md` §2.5 and `agent.md` §Test status have none |
| 4 model-service checks: `/health` of three models through the proxy, no-certificate refused | **tested** - `20261204-133615/llm.log` 301-304; `test.sh` 35-43 |
| 10 cluster checks: one leader, cluster id and ClickHouse file per node, three shards per ClickHouse node | **tested** - `llm.log` 306-315; `test.sh` 45-57 |
| 87 question checks, 29 per node | **tested** - `llm.log` 321-439, 440 (101 PASS, 0 FAIL) |
| Answered = engine, page rows, `yt_llm()` rows; fourth for df plan and R1 note; refusal = one check | **tested** - `data/grade.sql` `ask`, `refused`; `llm.log` per-question lines |
| 8 answered x 3 + 3 fourth checks + 2 refusals = 29 | **derived** - arithmetic over `llm.log` 321-359 |
| A green run asserts routing, checking and paging on a fixed set, not general model quality | **derived** - from the checks above |
| The model-service notes call their sample a sample, not a benchmark | **asserted** - `agent.md` §Model quality |
| 101/0 in run `20261204-133615` and in run `20261204-050027` | **tested** - both `llm.log` line 440 |

## Grading

| Claim | Status |
|---|---|
| Row = sorted values joined; answer = sorted rows; compared with a hand-written query; names, column order, row order ignored | **tested** - `data/grade.sql` `want_sql`, `want_tsv`, `ask`; PASS lines in both runs |
| C2 aliases over six asks: `total_view_duration` x3, `total_view_duration_ms` x2, `total_duration_ms` x1; all PASS | **tested** - `20261204-050027/llm.log` 344, 384, 424; `20261204-133615/llm.log` 344-345, 384-385, 424-425 |
| Text or name comparison would fail at least three of six | **derived** - from the alias counts |
| The grader does not check which column a value sits in | **derived** - `grade.sql` (`string_agg(v ... ORDER BY v)` per row) |

## The questions

| Claim | Status |
|---|---|
| Outcome table: S1, S2 sql; D1, D2 df; C1, C2, R1, R3 ch; R2, R4 refused | **tested** - `llm.log` 321-359 (yt1), same on yt2, yt3 |
| Two of ten correct answers are refusals | **tested** - same |
| Every question an aggregate with `GROUP BY` over one or two tables | **tested** - the statements in `llm.log`; `test.sh` 75-96 |
| Deterministic data; 50/400/20/997 whole; 900/600/600/300 a third per node; 30 000 page views in ClickHouse | **tested** - `llm.log` 278-294, 316-318; `README.md` §What up.sh configures |
| A question is worded so that one table answers it; the reason (ambiguous question, different reasonable answer) | **asserted** - `report.md` §Lessons (public, quoted) |
| `shop.web_events` has click events per page; `shop.clicks` one row per click with the button | **derived** - `data/pg.sql` 59-68, 136-146, 172 |
| R2 asks about buttons, answerable only from `shop.clicks` | **derived** - `test.sh` 91-92; `pg.sql` |
| The suite asks no vague question | **derived** - `test.sh` 75-96 |
| R4's table is on no list; the name is the model's guess | **asserted** - `README.md` §The questions, `results.md` §Also noted |
| R4's refusal named `shop.refunds` in all six asks | **tested** - `050027/llm.log` 359, 399, 439; `133615/llm.log` 359, 399, 439 |

## Paths and cases

| Claim | Status |
|---|---|
| Rule "every path needs a case" | **asserted** - `report.md` §Lessons (public, quoted) |
| R1: pinned shard, ClickHouse has it whole; ch model rewrites; written statement looked up among ClickHouse's tables, shadowed included | **shipped** - `route.rs` `decide_written` (chapter 20 status); `llm2.md` §9.1 |
| R1 engine, rows and note checked on every node | **tested** - `133615/llm.log` 348-353, 388-393, 428-433 |
| Two unit tests on the lookup passed | **tested** - `unit.log` 1366 `a_statement_written_for_clickhouse_runs_there`, 1368 `held_elsewhere_but_in_clickhouse_is_rewritten_for_clickhouse`, run `20261204-133615` |
| No question for `YT-E1405` | **derived** - `test.sh` 75-96 |
| No question for the one-engine path: the suite always configures `df` and `ch` | **derived** - `README.md` §What up.sh configures (`llm_df_tables`, `K clickhouse`) |
| A retry is not visible in the log | **derived** - `grade.sql` `ask` (prints the final `sql` only) |
| No question hits `llm_df_max_bytes`; no cancel in the suite | **derived** - `test.sh`; `agent.md` §Test status (cancel in lab scripts) |
| The suite asks as `postgres` | **derived** - `test.sh` 101 (`docker exec -u postgres ... psql`), `lib.sh` 98-101; no `CREATE ROLE` in `up.sh`, `data/*.sql` |

## Model quality and time

| Claim | Status |
|---|---|
| No run log compares the models; the design note's single calls have no log; none of their figures printed | **derived** - `llm2.md` §2.5 (one call each, no log); `agent.md` §Test status |
| 48 of 48 answered asks right, 12 of 12 refused asks refused, two runs | **tested** - both `llm.log` 321-439 |
| Time = `yt_llm_query` for the statement until statement or refusal | **tested** - `grade.sql` `ask` (`t0` to after `yt_llm_query(nl)`), `refused` |
| sql 9.2-15.8 s; df 10.4-17.8 s; ch 12.1-17.0 s; refused 8.1-11.8 s, six asks each | **tested** - `type`/`refused` lines of `20261204-133615` and `20261204-050027` `llm.log` |
| Conditions: three docker nodes, PostgreSQL 18, ClickHouse 26.9 three shards, three models on one host on the CPU, one question at a time | **tested** - `llm.log` 271-299 (setup); `README.md` §The model service (`-ngl 0`, **asserted**); `test.sh` 99-111 (sequential) |
| D1 8 partitions, D2 9, `shop.order_items` one partition | **tested** - `133615/llm.log` 330, 335-336; `050027/llm.log` 330, 336 |
| A page of rows costs a fraction of a second; kept statement | **tested** - chapter 20 (run `20261204-133615`, 0.1-0.4 s) |
| No source measures concurrency, a larger catalog, or a GPU in this configuration | **derived** - absence in every source read |

## Nondeterminism

| Claim | Status |
|---|---|
| Seven of eight answered questions: same statement text in all six asks; C2 three aliases; values matched | **tested** - the `type` lines of both runs |
| Six asks do not bound the rate | **derived** |
| Route answer held to a JSON schema of the lists' names; answers kept for `llm_cache_sec` | **shipped** - chapter 20 status |
| Key: question, db, role, `search_path` schemas, config generation; another role/db/schemas/question gives another key | **tested** - `unit.log` 1384 `a_question_is_kept_under_where_and_by_whom_it_was_asked`; `llm_test.rs` 873-895 |
| The route model chose differently between two similar tables on identical calls, on a lab set | **asserted** - `llm2.md` §9.1 |

## Statement checks

| Claim | Status |
|---|---|
| The checks per engine and the one retry | **shipped** - chapter 20 status |
| A correct statement passes each engine's check end to end | **tested** - every answered question, both runs |
| Planning in a read-only transaction under the caller's role and schemas | **tested** - `unit.log` 1390, `llm_test.rs` 772-795 (fake server) |
| ClickHouse AST parse of a read, a table function, an insert | **tested** - `unit.log` 1356, `ch.rs` 426-435 |
| The refusal on root and table function is code | **shipped** - `llm.rs` 1148-1155 `ch_ok` |
| A `DELETE` is refused with itself in the message | **tested** - `unit.log` 1412, `llm_test.rs` 757-767 |
| No end-to-end case of a statement that should fail a check | **derived** - `test.sh` |
| Caller's-role check exercised end to end only as the bootstrap role | **derived** - `test.sh`, `lib.sh` |

## Prompt

| Claim | Status |
|---|---|
| Table description fields (name, list, placement, comment, engine; column name, type, key, comment); no value field | **shipped** - `catalog.rs` `Table`, `Column` (as used in `llm_test.rs` 840-844, 145-149); **derived** |
| PostgreSQL side from the catalog, ClickHouse side from `system.tables`, `system.columns` | **shipped** - chapter 20 status (`catalog.rs` `postgres`, `ch.rs` `catalog`) |
| No test inspects a prompt; prompt unit tests build from constructed descriptions | **derived** - `catalog.rs` 534-546, `route.rs` 461-473, `llm_test.rs` 144-156; `test.sh` |
| Model-service checks are three `/health` and one refused connection | **tested** - `llm.log` 301-304 |
| Names, types and comments travel as written | **derived** - chapter 20 status |

## Refusals and shards

| Claim | Status |
|---|---|
| A refused question passes only with the expected reason; an answer instead fails | **tested** - `grade.sql` `refused` (substring of the error; `answered instead`); R2, R4 PASS lines |
| An answered question refused fails at the engine check; rows not read | **derived** - `grade.sql` `ask` (exception -> `FAIL .type`, `RETURN`) |
| 0 of 48 answered asks refused; 0 of 12 refusal asks answered | **tested** - both `llm.log` |
| "A refusal is a correct answer" | **asserted** - `report.md` §Lessons (public, quoted in substance) |
| No rate of wrong refusals beyond the ten questions | **derived** |
| Shard configuration: pinned `shard=owner; outer=pin`, ring-hash `shard=id; outer=reject`, a third per node; ClickHouse has `web_events`, `sessions` only | **tested** - `llm.log` 278-294; `README.md` §What up.sh configures |
| Pinned: `df` list, ClickHouse when whole (R1), refused otherwise (R2); ring-hash: no list, ClickHouse's own (R3), refused (R4) | **tested** - `llm.log` 348-359 per node, both runs |
| DataFusion on another holder, over shards of one table, and a ring version | **not built** - `llm2.md` §5 P4, P5; refusal text `llm.log` 354 |

## The guardrail

| Claim | Status |
|---|---|
| Statement checks, read-only path, refusals, caller's role and `search_path`, `EXECUTE` per role | **shipped** - chapter 20 status |
| One read-only ClickHouse user, `SELECT` only, shared by every caller | **shipped** - chapter 20 status; `data/ch.sql` 79-83 (the suite's `llm_ro`) |
| Subject-level guardrail (statement as the subject, LABAC predicate, tables limited) | **design** - `signon/README.md` §Architecture point 4; `arch1_22.md` (decision line, done-described line); `cap/p3/01`, `cap/p3/14` |
| No schema, interface or test for it in the sources read; nothing on composing with ClickHouse or a DataFusion script | **derived** - absence in `signon/README.md`, `arch1_22.md`, `llm2.md`, `agent.md` |
| Nothing on the path adds a row filter | **derived** - chapter 20 status (no labac reference in `llm.rs`, `ch.rs`) |

## The nightly

| Claim | Status |
|---|---|
| 96 `llm` entries, first 2026-10-11, latest 2026-12-05 | **tested** - `results.yaml` (parsed; first `20261011-050006`, last `20261205-042014`) |
| 95 at 101/0 in 7-22 min | **tested** - `results.yaml` |
| One entry 0/1 after 34 min; same-day rerun 101/0 | **tested** - `results.yaml` 2646-2714 (`20261129-062042`, `20261129-124450`) |
| Non-zero exit without a `FAIL` line counts one failure | **shipped** - `nightly.sh` 36-37 |
| A failed suite holds back the publish | **shipped** - `nightly.sh` 38-40; `results.yaml` note `not published: a suite failed` |
| One-token completion per model, up to 300 s, before building; `/health` is not enough | **shipped** - `probe.sh`; `nightly.sh` 842-861 |
| Exit 77 = skipped, not holding back the publish | **shipped** - `nightly.sh` 38-40; `probe.sh` 15 |
| After a failed run, probe again up to 60 s; skipped if not answering | **shipped** - `nightly.sh` 854, 866 |
| Coverage: run `20261205-042014`, 103 969 lines, `llm` 8.5 %, unit 80.2 %, e2e 35.8 % | **tested** - `coverage.yaml` 8-20 |
| The extension's C code is not in the coverage figure | **derived** - `coverage.yaml` header ("Rust workspace"), `crates` list |

## Where the argument fails

| Claim | Status |
|---|---|
| No three-table joins, windows, dates, `NULL`, subqueries, held-out questions | **derived** - `test.sh` 75-96 |
| Sample of a harder question wrong on GPU and CPU (reserved word alias, missing column, lines for orders) | **asserted** - `agent.md` §Model quality |
| No adversarial input; no threat model for text-to-SQL | **derived** - absence in `test.sh`, `README.md`, `report.md`, `llm2.md`, `agent.md` |
| One varying alias in 48 statements | **tested** - both `llm.log` |
| Every number holds for one model box, CPU only, one question at a time, three nodes | **derived** |
