---
published: false
---

# 4.12 MPP: DataFusion against a declared topology - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read: internal, for mechanism only (`yt-cluster` at `bf4978a`, deb
1.21.11): `ytserv/src/state/placement.rs` in full, `ytserv/src/state/mod.rs`
1684-1760 (`process_call`), `ytserv/src/state/mod_test.rs` 785-815,
`ytserv/src/state/partition.rs` 60-160 and 215-310, `ytserv/src/state/recon.rs`
100-140 and 1495-1510, `ytserv/src/dbreg.rs` 879-882, `ytserv/src/rmc.rs`
290-303, 740-747, 940-950, 1060, 1365, 2290-2320, `ytserv/src/llm/df.rs`
1-420, `ytserv/Cargo.toml` features, `Cargo.lock` (grep for `datafusion`,
`ballista`, `arrow`: none), `ytcluster-types/protos/cluster.proto` (grep),
`df-todo.md` in full. Public: `yt-cluster-lite/tests/topology/95_partition.sh`,
`97_mpp.sh`, `98_mpp_df.sh`, `98_mpp_df.py` in full;
`yt-cluster-lite/tests/nightly/logs/20261204-175924/suites.tsv`, `topology-3.log`
323-357, `topology-py.log` 316-347; `nightly/logs/20261204-133615/topology-1.log`
573-595, `unit.log` (grep `placement::tests`, `partition::tests`),
`llm.log` (grep); `rppd/README.md` §DataFusion / Ballista client;
`dbinvent.github.io/where-rows-live.md` 314-400. External: PyPI
`https://pypi.org/pypi/ballista/json` (fetched 2026-12-04); DataFusion
library guide "Custom Table Provider"; Ballista user guide "Extensions
Example".

Run provenance: run `20261204-175924` ran `topology-3` and `topology-py`
itself and carried `unit`, `topology-1` and `llm` from run `20261204-133615`
(its `suites.tsv` points at `../20261204-133615/*.log`). The unit suite is
`cargo test` of the default build; `placement`, `partition` and `mod_test` are
not behind a feature gate (`state/mod.rs` lines 62-68), so default-feature
results count. `95_partition.sh` also passed in run `20261204-050027`
(`topology-1.log` 571-593).

| Claim | Status |
|---|---|
| `datafusion_url` is Cluster scope, default empty, handed to rppd as `df_url`; empty -> rppd never binds `DF` | **shipped** - `ytserv/src/rmc.rs` 293-302 (doc), 946 (default), 1373 (scope), 2310-2318 (`From<SmCfg>`) |
| A `datafusion_url` with a password is not handed over | **shipped** - `rmc.rs` 2311-2312 (`has_password` -> None) |
| `datafusion_url` mirrors `clickhouse_url` -> `ch_url` | **shipped** - `rmc.rs` 2298-2318 |
| No `datafusion`, `ballista` or `arrow` crate in ytserv's lock; nothing in the product starts a scheduler or executor | **shipped** (absence) - `yt-cluster/Cargo.lock` grep; `97_mpp.sh` §5 output "neither of which ytserv ships"; `df-todo.md` §1 |
| rppd needs the `datafusion` feature, `pip install ballista`, a scheduler address | **shipped** - `rppd/README.md` §DataFusion / Ballista client |
| The language-model `df` target runs the `datafusion` package in a subprocess over copied files and reads `yt_info('p:')`; one node | **shipped** - `ytserv/src/llm/df.rs` module doc, `partitions()`, `python()`; scope in llm suite output "DataFusion on another holder or over shards is not built yet" |
| Placement row fields `holds{node,az,host}`, `writable_az`, `shard{column,strategy,outer,redundancy}`, `disjoint`, `filter`, `ignore`, `db_source`, `stable{}`, `complete` | **shipped** - `placement.rs` `row_json` |
| Each field's rendering fixed by a unit test that passed | **tested** - run `20261204-133615` `unit.log` 11244-11268: `a_flat_table_reports_every_node_and_no_shard`, `a_routed_table_reports_only_the_holders`, `a_shard_policy_is_rendered_for_a_planner`, `ring_hash_is_named_...`, `filter_and_ignore_travel_...`, `a_planner_is_told_where_stable_data_ends`, `without_a_ts_column_...`, `incomplete_is_reported_rather_than_guessed`, `a_mirror_shard_row_is_not_disjoint_...`, all `ok` (carried by `20261204-175924`) |
| `host` is there because an address lives in the node rows, not the zone map | **shipped** - `placement.rs` `placement_report` (`sm.bind:port`, `g.host`); `df-todo.md` §0.10 |
| `holds` answers by zone routing, not shard ownership: a pin-sharded table on 7 nodes lists 7 holders with `disjoint:true` | **tested** (output) - run `20261204-175924` `topology-3.log` 333 (`yt_info('P') ->` line); **derived** reading - `placement_report` uses `az_role` / `peer_az_role` `.holds` |
| `complete` false for a peer with no address, or a routing rule with no zone map; flat cluster -> true | **shipped** - `placement.rs` `placement_report` (comments and the two `complete = false` sites) |
| A scan of a non-holder reads zero as "no matching rows" | **shipped** (rationale) - `placement.rs` module doc; already in Part 1 ch 28 |
| A DataFusion `TableProvider` declares a schema and builds a scan from projection, filters, limit | **asserted** (external) - DataFusion library guide "Custom Table Provider" |
| `filter` ignored -> over-report; `ignore_col` ignored -> projects uncompared columns; `db_source` -> rows in another database | **shipped** - `placement.rs` test comment; `df-todo.md` §0.5 |
| The layout resolves its connection against `db_source` and reports it as header `db` | **shipped** - `placement.rs` `partition_layout` (`let db = ...db_source...`; header `"db"`) |
| `filter` folded into every partition `where`; `ignore` left to the caller | **shipped** - `layout_json` (`filter_and`) |
| Unit tests `filter_and_ignore_travel_so_a_scan_matches_what_replicates`, `a_table_filter_is_carried_into_every_partition_predicate` passed | **tested** - `unit.log` 11255, 11252, run `20261204-133615` |
| `stable_window_sec` and `stable.window_sec` resolved by the repair's rule: `recon_stabilize_sec` > 0, else 10x table timeout, else 10x database default, else node `def_sql_timeout_sec` | **shipped** - `placement.rs` `stabilize_window_for` and `placement_report`; `recon.rs` `stabilize_window`, `DEF_RECON_TIMEOUT_MULT = 10` (105), caller 1500-1508; `dbreg.rs` `table_timeout_default`; `rmc.rs` 742-747 |
| `recon_stabilize_sec` is Cluster scope | **shipped** - `rmc.rs` 1365 |
| The rule is stated only in code comments, in no document read | **derived** - `grep -rl recon_stabilize_sec --include=*.md` over `yt-cluster` returns nothing; the rule is in `rmc.rs` 742-746 and `recon.rs` 122-130 comments |
| Rows inside the window may differ between holders; two executors disagree; an inconsistent cut | **shipped** (rationale) - `placement.rs` [mpp] comment in `row_json` |
| Fixture header reports `stable_window_sec:10` | **tested** - run `20261204-133615` `topology-1.log` 577 |
| With a last-update column the renderer emits `ts_col` and `stable_before = now() - interval 'N seconds'`; without, two nulls | **tested** - `a_planner_is_told_where_stable_data_ends`, `without_a_ts_column_the_cut_is_not_claimed`, `unit.log` 11249, 11268 |
| The only production call passes `ts_col = ""`, so live rows always have null `ts_col` and `stable_before` | **derived** - `placement.rs` `placement_report` (`row_json(..., window, "")`); seen in `topology-3.log` 333 (`"ts_col":null,"stable_before":null`) |
| `stable_before` as behaviour: nothing configures a last-update column | **not built** - no caller passes a column |
| Nothing in the cluster applies the window to a scan | **derived** - no use of the window outside rendering in `placement.rs`; `98_mpp_df.py`, `llm/df.rs` do not read it |
| `ring_hash` ring is the node plus members answering Good or Leader | **shipped** - `partition.rs` `shard_ring` |
| Removal remaps only the removed node's keys | **tested** - `state::partition::tests::removing_a_node_moves_only_the_keys_it_owned`, `unit.log` 10581 |
| `az_node_uuid`: the column value names the owner (az, node, cluster) | **shipped** - `partition.rs` `names_identity` |
| The row names the strategy; test `ring_hash_is_named_so_a_planner_can_refuse_to_slice_on_it` | **tested** - `unit.log` 11265 |
| The header carries only `sharded` | **shipped** - `partition_layout` header format |
| A ring version pinned at reshape boundaries | **not designed** - `df-todo.md` §0.3 ("not yet designed") |
| `redundancy` always 0 on a running cluster | **derived** - `partition.rs` `ShardPolicy::of` (both branches `redundancy: 0`); `topology-3.log` 333 |
| Consumer strictly serial with default `parallel_save <= 1`; layout runs an `ntile` full index scan; the arm spawns; caller waits | **shipped** - `state/mod.rs` 1696-1714 |
| Unit test: the layout request (with other spawned requests) is answered on its channel | **tested** - `state/mod_test.rs` `every_question_to_the_state_machine_is_answered`; `unit.log` of run `20261204-133615`, line `state::mod_test::every_question_to_the_state_machine_is_answered ... ok` |
| CopyPosition, Effective, Recovery arms are also spawned; Save and Commit are inline | **shipped** - `state/mod.rs` 1686-1760 |
| Layout cost = the repair frame sweep without the per-row hash; cache per query | **shipped** (stated) - `placement.rs` `partition_layout` doc §Cost |
| No source measures the layout's cost | **derived** - absence across all sources read |
| No integer PK -> refusal naming `abs(hashtext(<pk>::text)) % n = i`, the major-version caveat, or one node | **shipped** - `placement.rs` 244-252 |
| Unsynced table -> refusal pointing at `yt_info('P')` | **shipped** - `placement.rs` `partition_layout` `None =>` arm |
| Tail match; default parts = known peers + 1, clamp 1..4096, <= rows, empty table -> 1 | **shipped** - `partition_layout` |
| `95_partition.sh` asserts both refusals on text, including `hashtext` | **tested** - run `20261204-133615` `topology-1.log` 591-593 |
| The `hashtext` fallback itself | **not tested** - no source runs it |
| llm `df` target reads a composite-key table as one partition, refusal text in its notes | **tested** - run `20261204-133615` `llm.log` 335, 375, 415 (`D2.notes`), `D2.plan` PASS 336 |
| 95: 50 rows `i*i*7`, four partitions 13/13/12/12, sum 50, union 50, within one; 12 passed | **tested** - `95_partition.sh`; run `20261204-133615` `topology-1.log` 573-595 (carried by `20261204-175924`) |
| 97: `shard=owner; outer=pin`, 2000 rows, `complete:true`, shard column, 4 ranges, parallel partials = whole sum; 13 passed | **tested** - `97_mpp.sh`; run `20261204-175924` `topology-3.log` 323-357 |
| 97: every partial runs on the leader | **shipped** - `97_mpp.sh` §4 (`q "$L" ...`) |
| 98: wheel from PyPI on every node, `BallistaScheduler` :50050 and `BallistaExecutor` on loopback per container, `select 41+1` probe, `datafusion_url` read from live config, function reads `p:public.mp_t/4`; 14 passed | **tested** - `98_mpp_df.sh` §§1-5; run `20261204-175924` `topology-py.log` 316-347 |
| 98 reads `p:` only, uses only `where`, never `P`; executors on the function's node | **shipped** - `98_mpp_df.py`; `98_mpp_df.sh` (scheduler per container, `df://localhost:50050`) |
| `ctx.from_pydict` fails: "LogicalExtensionCodec is not provided"; each partition copied to CSV with `copy_expert` and registered | **shipped** - `98_mpp_df.py` comment and code |
| A Ballista plan travels serialised; an unknown node needs its own codec | **asserted** (external) - Ballista user guide "Extensions Example" |
| No `TableProvider` over the cluster's PostgreSQL, no shared file location, no codec | **not built** - absence in `ytserv` and `rppd` sources read; `df-todo.md` §3 names `datafusion-table-providers` as unused |
| The deb cannot declare a PyPI dependency; 58 MB wheel per node | **shipped** - `98_mpp_df.sh` check message and log line 318 |
| `ballista` 54.1.0 on PyPI, "Development Status :: 2 - Pre-Alpha" | **asserted** (external) - PyPI JSON, fetched 2026-12-04 (54.1.0 released 2026-08-09) |
| No partition-reference / partition-key messages in the protocol; shard config in two spellings normalised once into `ShardPolicy` | **shipped** - `cluster.proto` grep (no `PartitionRef`, `PartitionKey`, `OwnerPartition`; `AzShardCfgTabl` 693, `oneof asz` 610); `partition.rs` `ShardPolicy::of` |
| The write gate, apply path and placement surface read the same policy | **derived** - `partition.rs` `shard_policy`/`shard_owns` callers; `placement.rs` `ShardPolicy::of`; `df-todo.md` §0.1 table |
| Automatic registration of synced tables in an engine catalog | **not built** - no code; `df-todo.md` §4 |
| Auto-expose vs opt-in | **design** question, open - `df-todo.md` §0.8, §8.1 |
| Slicing by `az_node_uuid` | **not built** - `df-todo.md` §0.7 step 3; no code in `placement.rs` |
| 97 and 98 seed out of band with the trigger off, owner values `own-N` name no node | **shipped** - `97_mpp.sh` §1, `98_mpp_df.sh` §3; the header note on a probe row "refused - correctly" |
| `complete` checks a peer's address, not liveness | **derived** - `placement_report` iterates `self.peers` with no state filter; only `host` empty sets `complete = false` |
| No measurement of the MPP path | **derived** - the three tests assert sums only |
| No role or RLS story for a provider | **design** question, open - `df-todo.md` §8.3 |

Notes for the author, not in the chapter:

- The `[mpp]` comment above `SMInputRequest::Partitions` in
  `ytserv/src/state/mod.rs` says "SPAWNED, unlike every other arm here"; three
  other arms beside it are spawned. *Where Rows Live* Part 07 says the same
  ("the only one of its kind that does").
- `ytserv/src/rmc.rs` 293: the `#[cfg(feature = "clickhouse")]` written for the
  ClickHouse field sits above the `datafusion_url` doc comment, so it gates
  `datafusion_url` and leaves `serve_clickhouse` ungated. `clickhouse` is a
  default feature, so the default build is unaffected. Not stated in the
  chapter.
- `placement.rs` module doc says `complete` is false when "the az map is empty,
  or a peer is unreachable"; the code keeps it true for an empty map with no
  routing rule, and tests an address rather than reachability.
- `97_mpp.sh` header says the check fails if partitions "point at nodes that do
  not hold the rows"; the script runs every partial on the leader and does not
  test that.
- `yt/pillars.md` pillar 16 claims "up to 4x faster than Spark"; no source read
  for this chapter measures the MPP path.
