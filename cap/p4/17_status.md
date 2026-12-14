---
published: false
---

# 4.17 Documents: MongoDB API, `jsonb`, and commuting patches - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read. Public: `yt-cluster-lite/tests/topology/96_jsonb_merge.sh` 1-240,
353-400; `96b_merge_more.sh` 1-60; `29j_bson.sh` in full;
`nightly/logs/20261204-133615/topology-1.log` 595-701 (96 PASS 28, 96b PASS
50), `topology-4.log` 668-676 (29j PASS 4, "19 of them"), `unit.log`
(`ycluster::merge::tests`, `state::async_merge::tests`,
`state::checkin::tests`; ytserv 1897 passed; `bson v3.1.0` compiled, i.e.
feature `documentdb` on), `build.log` (ytserv 1.21.11);
`nightly/logs/20261204-050027/topology-1.log` (96, 96b PASS),
`topology-4.log` 670-676 (29j PASS); `suites.tsv` of all four runs (96/96b/29j
appear only in `133615` and `050027`; `175924` and `080407` reuse them);
`mongodb/README.md`, `run.sh` (grep), `writer/doc.py` 1-90,
`results.yaml` runs `024939`, `025732`, `130933`, `132954`, `003001`;
`mongodb/logs/<run>/run.log` and `result.yaml` of `20261029-132954`,
`20261029-130933`, `20261029-024939`, `20261029-025732`, `20261130-003001`
(local logs, not committed); release notes 0.18.81, 1.19.0, 1.20.2, 1.20.6,
1.20.7, 1.21.9 (grep). `yt-cluster-lite/ytpgc/test_bson.sql` (19 `AS bson_`
assertions), `yt_cluster--1.21.sql` 243-267. `diff-doc-rs` CI
`46789997666` job `c` (`45 passed, 0 failed` BSON) and e2e `47387410075`
job `c` (`45 passed` plain and with `-fsanitize=address,undefined`), via
`gh run view --log`, 2026-12-04. `vkrinitsyn.github.io/yt/pillars.md` item
28. Internal, mechanism only: `yt-cluster/ytserv/merge.md` in full;
`yt-cluster/bson.md` in full; `yt-cluster/mongo-document.md` in full;
`ytserv/src/ycluster/merge.rs` (grep `BSONHEX`, `nowait`);
`ytctl/src/tui/model.rs` 585-595 (spec keys). External: MongoDB docs
"hello", "Retryable Writes", "Write Concern"; DocumentDB README on GitHub
(all read 2026-12-04).

## Surface and configuration

| Claim | Status |
|---|---|
| Three ways in: `jsonb`, `documentdb_core.bson`, MongoDB wire protocol through DocumentDB's gateway | **shipped** - `ytserv/merge.md` 2, 2.4; release notes 1.20.6 "DocumentDB: BSON columns ... replicate and merge" |
| DocumentDB: MIT, MongoDB-compatible on PostgreSQL; core BSON extension, API extension, gateway converting MongoDB APIs to PostgreSQL queries | **asserted** (product docs) - github.com/documentdb/documentdb README |
| Gateway not bundled | **shipped** - release notes 1.20.6 |
| Receiver turns old/new images into changed paths; patch and precondition address paths only | **tested** - `unit.log` run `20261204-133615` `ycluster::merge::tests::*`; `ytserv/merge.md` 1 |
| jsonb merge in 0.18.81; keyed arrays and word-level text in 1.19.0 | **shipped** - release notes 0.18.81 "jsonb merge", 1.19.0 "Merge: merge_inc ... word by word; keyed and positional JSON array merge (merge_key)" |
| BSON merge in 1.20.6, feature `documentdb` in default ytserv | **shipped** - release notes 1.20.6; `ytserv/merge.md` 2.4; `unit.log` compiles `bson v3.1.0` |
| DocumentDB catalog (collections, indexes, users, jobs) not replicated | **shipped** (behaviour, read from source) - `mongo-document.md` 1, 3, 6, 7 |
| Config table: `merge`, `merge_all_fields`, `merge_inc`, `merge_text`, `merge_key`, `merge_async` | **shipped** - `ytserv/merge.md` head, 2.5, 5; `ytctl/src/tui/model.rs` 585-595; release notes 1.19.0, 1.20.6 |
| `merge_all_fields`, `merge_inc`, `merge_text`, `merge_async` imply `merge` | **shipped** - `ytserv/merge.md` head, 2.5 |
| `yt_info('a:<table>')` shows loaded merge config; 96 asserts it in band first, because later checks pass with merge off on a lucky order | **tested** - run `20261204-133615` 96 "merge is on for jm_t"; script section 0 comment |
| Without merge: whole-column CAS, disjoint writers fail each other, a patch lost on some nodes | **shipped** (behaviour) - `ytserv/merge.md` 1 |
| Nothing on the wire changes; WAL, relay, sinks, recon get whole documents; every receiver computes the same paths | **shipped** (behaviour) - `ytserv/merge.md` 1 |

## Paths, arrays, numbers

| Claim | Status |
|---|---|
| Path rules: recurse objects, arrays by position, Set/Remove, root `[]`, prefix-free sorted, fallback `[]` | **tested** - `unit.log` `a_new_subtree_is_one_path_and_the_set_is_prefix_free`, `fallback_is_the_whole_value`, `a_root_change_is_the_whole_value_cas`, `removal`; `ytserv/merge.md` 2 |
| `json` and NULL sides whole-value CAS; other columns column by column | **tested** - `unit.log` `json_and_null_sides_are_not_merged`, `other_changed_columns_stay_column_level` |
| Statement form; parent-is-object clause; shape independent of values and key names | **tested** - `unit.log` `the_shape_does_not_depend_on_values_or_key_names`, `removal_and_set_fold_in_path_order`; `ytserv/merge.md` 3 |
| Same-length arrays element-wise with parent-is-array precondition | **tested** - `unit.log` `a_same_length_array_is_addressed_element_by_element`, `an_element_update_is_preconditioned_on_that_element_only`; 96b (c) run `20261204-133615` |
| Pure append with length precondition; two appends would diverge in order | **tested** - `unit.log` `a_pure_append_is_one_append`, `an_append_needs_the_length_the_writer_read`; 96b "an append onto an array that grew elsewhere is refused with 55409"; reason from `ytserv/merge.md` 2.1 |
| Other changes (middle insert, shrink, prepend, move, >64) three-way via diff-doc-rs over tokens | **tested** - `unit.log` `any_other_array_change_is_merged_by_position`, `an_unkeyed_array_merges_by_position_or_refuses`; 96b middle insert refused; threshold 64 from `ytserv/merge.md` 2.1 |
| Keyed arrays: `merge_key` or all objects with unique `id`; by key, field by field, removal vs change intersects; tokens only, numbers keep text | **tested** - `unit.log` `a_keyed_array_merges_its_elements_by_key`, `a_keyed_merge_keeps_every_number_as_written`, `merge_key_names_a_columns_arrays`; 96b keyed cases run `20261204-133615` |
| Unkeyed: identity is index; duplicate value composes onto shifted element | **shipped** (behaviour) - `ytserv/merge.md` 2.1 |
| 96b (c) staged under `cluster_commit=all`; six outcomes; refusals left no trace | **tested** - run `20261204-133615` `topology-1` 96b; also PASS `20261204-050027` |
| Increments: SET forms and preconditions; numeric/float8 arithmetic | **tested** - `unit.log` `all_fields_increments_a_numeric_column_with_no_precondition`, `inc_col_increments_the_listed_columns_only`, `increments_use_numeric_for_integers_and_numeric_and_float8_for_floats` |
| Four limits (all numbers counters, float rounding, not idempotent, out of range aborts) | **shipped** (behaviour) - `ytserv/merge.md` 2.2 |
| BSON: leader compares with no increments | **shipped** (behaviour) - `ytserv/merge.md` 2.4 |
| 96b (a): staged increment, n4 added delta; 9 of 9 raced, 1 retry on 40001, no 55409, 7 identical rows | **tested** - run `20261204-133615` `topology-1` 96b |

## DocumentDB documents and BSON functions

| Claim | Status |
|---|---|
| Oid differs per node; trigger sends `BSONHEX` + hex; ytserv recognises by prefix | **tested** - `unit.log` `a_documentdb_document_is_known_by_its_bsonhex`; `merge.rs` `BSONHEX` |
| Receiver reads `for update` (`nowait` in party), merges with diff-doc-rs BSON, writes `decode($m,'hex')` with read value as precondition; three outcomes | **tested** (unit) - `unit.log` `a_documentdb_document_merges_by_its_paths`, `a_documentdb_documents_merge_statement`; `ytserv/merge.md` 2.4; `merge.rs` `nowait` |
| No nightly script stages a BSON intersection on real nodes | **not built** (no source) |
| Leader compares BSON paths as jsonb via extended JSON | **shipped** (behaviour) - `ytserv/merge.md` 2.4 |
| Three SQL functions and signatures | **tested** - `yt-cluster-lite/ytpgc/yt_cluster--1.21.sql` 243-267; 29j B1 run `20261204-133615` |
| No cast for DocumentDB's type; C from `c/bson_doc.c`, no libbson | **shipped** - `yt-cluster/bson.md` head, 6 |
| Mapping, patch paths (`$date`, `$numberLong`, `$numberDecimal`), keys sorted `_id` first | **tested** - `test_bson.sql` `bson_to_json`, `bson_number_types`, `bson_id_first_int64_kept`; 29j run `20261204-133615`; `bson.md` 2 |
| Refusals: `DD-E502`, `DD-E501`, bad extended JSON, unparsable BSON, NUL, invalid UTF-8 | **tested** for truncated, unknown type, not a document, past int64, bad ObjectId, bad date, missing path (`test_bson.sql` `bson_err_*`, 29j); NUL and UTF-8 **shipped** per `bson.md` 2 |
| Decimal must travel as protobuf | **shipped** (behaviour) - `bson.md` 2 |
| `test_bson.sql` has 19 assertions; 29j all true on a node | **tested** - runs `20261204-133615` and `20261204-050027` `topology-4` 29j "every assertion is true (19 of them)" |
| C side 45 BSON checks; also under ASan/UBSan | **tested** - CI `46789997666` (2026-12-02) job `c`; e2e `47387410075` (2026-12-04) job `c` |
| 200,000-iteration memory loop, RSS flat | **asserted** - `yt-cluster/bson.md` 4 (no run log) |

## Refusal and wait-die

| Claim | Status |
|---|---|
| Zero-rows table (party refused 55409 / absent `[cas-miss]`; apply divergent + `[merge-miss]`) | **shipped** (behaviour) - `ytserv/merge.md` 4; 55409 path **tested** run `20261204-133615` 96 |
| Class 55, not 40; extension puts code in SQLSTATE field | **tested** - run `20261204-133615` 96 (code read from SQLSTATE field, `sqlstate_of`); reason `ytserv/merge.md` 4.1 |
| Verdict rule: SQLSTATE at position 0 from optional member is fatal; whole party rolls back | **shipped** (behaviour) - `ytserv/merge.md` 4.2 |
| `merge_refused` in `yt_info('E')` | **shipped** - release notes 0.18.81 |
| Refusal party-scoped; `all` for strict refusal; staged test uses `all` | **shipped** (behaviour) - `ytserv/merge.md` 4.3; `96_jsonb_merge.sh` 353-375 |
| Staged rather than raced: window tens of ms | **asserted** (test comment) - `96_jsonb_merge.sh` 353-362 |
| 96 section 3 outcomes (disjoint commits, n4 keeps k, 55409, no trace) | **tested** - run `20261204-133615` `topology-1` 96 |
| No staged refusal through BSON or the gateway | **not built** (no source) |
| Pillar 28 wording ("neither waits on the other") | **asserted** - `yt/pillars.md` 28 |
| Row lock held through 2PC; no cross-node cycle detector | **shipped** (behaviour) - `ytserv/merge.md` 4.5 |
| Wait-die: holders recorded; disjoint party outside holders else refused; anything else refused at once | **tested** - `unit.log` `a_merge_table_refuses_a_row_another_origin_has_in_flight_and_takes_another`, `a_merge_update_of_other_columns_is_admitted_but_never_in_the_party_of_the_row_lock_holders`; `ytserv/merge.md` 4.5 |
| 40001 only when retry merges; else 55409 | **tested** - `unit.log` `a_conflict_asks_for_a_retry_only_when_one_merges`; release notes 1.20.2 |
| `yt_cluster.delta` turns 55409 into 40001 | **shipped** - release notes 1.20.2 |
| Under half/all parties share a node; small `nodes>=N` can avoid holders | **derived** - `ytserv/merge.md` 4.5 |
| 3 concurrent writers committed, 1 retry on 40001, 7 identical | **tested** - run `20261204-133615` 96 |
| Older write may wait on the younger until aborted; cross-row cycles time out | **shipped** (behaviour) - `ytserv/merge.md` 4.5 "Not covered" |

## Measurements

| Claim | Status |
|---|---|
| Harness: one doc, per-node pymongo writer, `$inc` own path, 4 threads, 120 s, own gateway, `retryWrites=false`, own retry; convergence check ~90 s | **shipped** (public harness) - `mongodb/README.md`; `writer/doc.py` 34, 62-80 |
| Conditions table (nodes, 2 CPU / 2 GB, Mongo 4-node 3 GB, writer 1 CPU, 1.20.6, PG 18, DocumentDB pg18-1.0.0, Mongo 7.0 w=majority j=true) | **tested** - run logs `20261029-132954`, `130933`, `024939`, `025732` ("2 cpu and 3g each", "2 cpu and 2g each") and `result.yaml` |
| RTT and host CPU not recorded; capacity index not computable | **derived** - absence in `results.yaml` and run logs |
| 4-node: 30.6 / 114.1 / 793.5 ops/s; converged 8 / 68 / 9 s; p99 ranges | **tested** - run `20261029-132954` (2026-10-29) `run.log`, `result.yaml`, `*.converged_s` |
| 6-node: 35.2 / 120.2 / 980.1 ops/s; converged 12 / 489 / 13 s; p99 ranges | **tested** - run `20261029-130933` (2026-10-29) `result.yaml`, `yt1.converged_s` = 489 |
| Mongo baseline 1870.1 (4 nodes, 3g) and 1748.3 (6 nodes, 2g) | **tested** - runs `20261029-024939`, `20261029-025732` `run.log` totals |
| All YT phases counters match; 2PC no retries; `nodes>=1` 166 / 365 retries, code 91, none abandoned | **tested** - same runs' `result.yaml` |
| 1.21.8 repeat: 31.7 and 799.0 ops/s, converged 8 and 9 s | **tested** - run `20261130-003001` (2026-11-30) `run.log` |
| Harness hand-run, not in the nightly | **shipped** - `mongodb/README.md`; `suites.tsv` (no mongodb suite) |
| 6-node Mongo `counters_match: no`; counter lists hold 4 of 6 paths; unexplained | **tested** (observation) - `results.yaml` run `025732` |
| Replica set writes at one primary vs YT per-node per-path writes | **asserted** - `mongodb/README.md` phase table; MongoDB "Write Concern" doc |

## `merge_async`

| Claim | Status |
|---|---|
| Under `nodes>=1`, keyed-row UPDATE not checked in during the transaction | **tested** - `unit.log` `only_an_update_of_a_merge_async_table_under_nodes_1_is_set_aside`; release notes 1.20.6 |
| Origin: set aside, single queue, coalesce (first old, last new, own paths only), check in committed | **tested** - `unit.log` `a_rows_writes_coalesce_into_its_net_change`, `an_origins_changes_chain_into_its_own_paths_only`; `ytserv/merge.md` 2.5 |
| Leader: orders, not refused by other in-flight writes, blocked row refuses, no party; refused check-in retried ~1 min then critical alert | **shipped** (behaviour) - `ytserv/merge.md` 2.5 |
| Member: overlay by path, no precondition; newest value per path; late change never stale | **tested** - `unit.log` `a_merge_async_change_is_laid_over_whatever_is_here`, `a_change_less_the_paths_a_newer_one_carries`, `an_older_change_gives_way_to_a_parent_and_takes_a_newer_sub_path_along` |
| Safe only with one source per path; same-path writes: higher subterm wins, row blocks, same term resolved by hand | **shipped** (behaviour) - `ytserv/merge.md` 2.5; `mongodb/README.md` |
| Nothing in configuration enforces one writer per path | **derived** - no such check in `merge.md` 2.5 or the config table |

## MongoDB surface gaps

| Claim | Status |
|---|---|
| Index per node; others scan; unique on one node: others accept duplicates, apply fails there | **shipped** (behaviour, read from source, never run) - `mongo-document.md` 3 |
| Unique on every node: exclusion constraint, opaque; merge collection not probed, both admitted; plain probed, 40001 | **shipped** (behaviour, read from source) - `mongo-document.md` 3 |
| Warning alert for merge table with unique key beside PK | **shipped** - release notes 1.20.7 |
| Refuse unique index on merge collection | **design** - `mongo-document.md` 3 |
| Workaround: plain rule or one writing node | **asserted** - `mongo-document.md` 3 |
| What runs: document via any gateway reaches every node, paths merge, under 2PC/nodes>=1/merge_async | **tested** - mongodb runs above (counters match) |
| Eight items and severities; all proposed changes design | **design** - `mongo-document.md` Priority table and items 1-8 |
| Item 1 detail: implicit create on one node; drop/rename/collMod local; collection id per-node sequence, harness stops if ids differ | **shipped** (behaviour, read from source) - `mongo-document.md` 1 |
| Item 2: triggers + A row needed per node; without merge whole value | **shipped** (behaviour, run) - `mongo-document.md` 2; `run.sh` 227-228 |
| Item 4: only hand-run `run.sh` | **shipped** - `mongodb/README.md`; `suites.tsv` |
| `hello` `msg: isdbgrid` means mongos | **asserted** (product docs) - MongoDB "hello" |
| Drivers for 4.2+ retry writes by default, once | **asserted** (product docs) - MongoDB "Retryable Writes" |
| Gateway answers `isdbgrid`; retry record in unsynced per-collection table; `$inc` can count twice | **shipped** (behaviour, read from source) - `mongo-document.md` 5 |
| Harness uses `directConnection=true`, `retryWrites=false` | **shipped** - `mongodb/run.sh` 175, 258; `writer/doc.py` 34 |
| Users and roles per node | **shipped** (behaviour, read from source) - `mongo-document.md` 6 |
| TTL job on every node, delete per node | **shipped** (behaviour, read from source) - `mongo-document.md` 7 |
| Not looked at: change streams, writeConcern/readConcern, read-your-writes | **not built** - `mongo-document.md` Not looked at |
| No cluster-support claim until items 1-4 pass | **design** - `mongo-document.md` Priority |

## Where it fails

| Claim | Status |
|---|---|
| A driver that does not retry turns a mergeable write into an error | **derived** - from wait-die 40001 |
| Convergence windows (9-13 s async, 68/489 s nodes>=1) | **tested** - runs `20261029-132954`, `20261029-130933` |
| Load never exercises 55409 through DocumentDB | **derived** - `mongodb/README.md` (one writer per path) |
| No document-level same-path merge; numeric only, not BSON | **shipped** (behaviour) - `ytserv/merge.md` 2.2, 2.4 |
| No stage accounting, no merge-cost or document-size figure; 2PC p99 7-42 s unexplained | **not built** (no source); p99 **tested** in the runs above |
| Frequency of real intersecting writes unmeasured | **not built** (no source) |

## Outline points dropped or changed

- Section 2: `merge_key` and `merge_async` added to the config table (from
  `merge.md` 2.5 and 5, `ytctl` spec keys, release notes 1.20.6).
- Section 3: the `GenericValue` reason dropped - stale against `diff_doc`
  1.2.0, as chapter 16 already noted.
- Section 4: the outline says keyed cases c4 and c5 were not run; they ran
  and passed in nightly `20261204-133615` and `20261204-050027`
  (`96b_merge_more.sh` header still says "not run yet").
- Section 7: the outline says `29j_bson.sh` was never run; it passed in
  `20261204-133615` and `20261204-050027`. Assertion count is 19 (public
  `test_bson.sql`), not the 20 `bson.md` states. Memory loop kept as
  asserted.
- Section 9: the pre-wait-die measurements (0 of 3, 0 of 9) dropped as
  history; the mechanism is stated in the present tense.
- Section 10: added the code-91 retries of the `nodes>=1` phases and the
  2PC p99 tail; chapter treats the run logs as tested (local logs read).
- Section 11: the six non-converging `merge_async` runs dropped as history.
  The outline's "refuses it over any other in-flight write" is inverted:
  `merge.md` 2.5 says the leader refuses it over no other write (a blocked
  row still refuses) - followed the source.
- Section 12: release-note 1.20.7 warning alert added.
- Section 13: users-and-roles security consequence omitted under R4; the
  MongoDB `isdbgrid` and retryable-writes facts taken from MongoDB's docs;
  the decision log, owner questions and blockers not reproduced.
- Section 14: history items (the declared-but-unread merge, failed runs,
  `topology/PLAN.md` findings) dropped; c4/c5 and 29j items dropped because
  they ran.
- `bson.md` section 6 ("BSON columns are not wired into the merge yet") is
  stale against `merge.md` 2.4, release notes 1.20.6 and the nightly unit
  tests; followed those.

## Earlier chapters: sentences the code contradicts

- (corrected in the English edition 2026-12-05) `cap/p1/16-consistency-as-configuration.md` lines 185-187: the merge path
  applies "if the level is below half". The merge runs under `half` and
  `all` too: `96_jsonb_merge.sh` section 2 runs it under the default `half`
  and section 3 under `all`, both passing in run `20261204-133615`;
  `merge.md` sets no level condition (only `merge_async` requires
  `nodes>=1`).
- Same file, lines 173, 190, 201, 275 (`40409`) and 192 / 194 ("chapter 23
  describes the merge", "the merge's mechanism is a published library") -
  already reported in `16_status.md`.
