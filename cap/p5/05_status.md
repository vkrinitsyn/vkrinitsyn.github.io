---
published: false
---

# 5.05 Configuration as rows, edited safely - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`.

| Claim | Status |
|---|---|
| `yui` writes module `A` rows only (plus `node_run`); no general editor, no cluster/node setting route, no effective-value read | **derived** - route table; `tabl.rs`, `purge_api.rs` |
| `/c/tables/{cid}` runs on the leader (leader row of `yt_info('e')`, else the first node) | **shipped** - `tabl.rs` `leader_of`, `get_tables`; `[leader]` row in `tests/SUITES.md` |
| Lists base tables outside system schemas with columns, a `yt_synchronize` trigger flag, the decoded `A` row, a status of four | **shipped** - `get_tables`; **tested** - S14 `a1_a_new_table_is_listed_with_its_columns_and_status` |
| Any reader lists; an Oper does not change; an Admin does | **tested** - S14 `e1_a_user_reads_an_oper_does_not_change_an_admin_does` |
| The ten fields, defaults and mapping as tabled | **shipped** - `TableConfigRequest`, `default_timeout`, `default_true`, `ClusterCommit`, `to_db_json` |
| `shard`/`az` refused with the advice to use `ytctl` | **shipped** - `to_db_json`; **tested** - S14 `f1_a_shard_or_az_flag_is_refused` |
| Written with `yt_ct_encode($2)` on the leader, UPDATE or INSERT, parameters; DELETE removes | **shipped** - `upsert_table_config`, `delete_table_config`; **tested** - S14 `b1_a_tables_config_is_put_and_deleted` |
| A hostile table name changes nothing | **tested** - S14 `e2_a_hostile_table_name_changes_nothing` (not stated in prose beyond "parameters") |
| Every other field of a table's settings is written with its default; the stored row is not read first | **derived** - `to_db_json` writes the full object (`wal`, `recon`, `ignore_col`, `filter`, `db_source`, `az_routing`, `shard_cfg`, `parallel_apply`, `ts_col`, `blob`, `cluster_sequence`, `asz`, `on_commit_clickhouse`); `upsert_table_config` reads only existence |
| A save through `yui` resets settings made another way | **derived** - from the row above; no run shows it |
| Plain UPDATE, last writer wins; `yui`'s own row uses compare-and-swap | **derived** - `upsert_table_config`; `db.rs` `store_config` |
| config-all and wipe-all statements; skip unreachable nodes, ignore refusals, answer `true` | **shipped** - `add_config_all_nodes`, `wipe_table_all_nodes`; good case **tested** - S14 `b3`, `c1_wipe_drops_the_trigger_and_the_config_wipe_all_on_every_node`; partial failure as success **derived** |
| Followers may refuse a config row; `yui` would not say | **derived** - `leader_of` doc (YT-E1823) and the ignored errors |
| `/c/help` returns help from `yt_info('h')` of `yui`'s own database, filtered by names | **shipped** - `node_api.rs` `help_info`, `db.rs` `help` |
| No type, range or choices published; `yui` validates by its request's shape | **derived** - `help`, `get_tables`; `nocode.md` §1 (no type, minimum, maximum or choices) |
| `src/nocode` not compiled, pages not routed | **in the tree** - `src/main.rs`, `web/src/router.ts` |
| Form bases table, function, `config:<module>` | **in the tree** - `src/nocode/model.rs` `Base::parse` |
| Metadata sources: inline, one read-only SELECT with named columns, comments; first wins | **in the tree** - `src/nocode/meta.rs` module doc |
| The table's cluster settings and the notes; first blocking note refuses a write | **in the tree** - `src/nocode/tblcfg.rs` docs; `ClusterConfigNote.vue` |
| Cell renderers: JSON as table, encrypted masked and revealed by level on the server, blob by first bytes | **in the tree** - `web/src/nocode/renderers/`, `src/nocode/cells.rs`; `tests/SUITES.md` S7d (not built) |
| S7a failed 11 of 13 because the module is not mounted | **tested (failing)** - lab run `s7a FAIL`, `s7a.log` "2 passed; 11 failed" |
| No measurement | **open** - absence |

## Notes for the editor

- Scope: the outline is about `ytctl`'s terminal editor (`config_table.rs`,
  `json_value.rs`, `openssl_enc.rs`) and the cluster's scope rules. Dropped as
  `ytctl`/`yt-cluster` internals: sections 1 (module letters, name width), 3
  (the TUI's refusals), 4 and 5 (scope, `--config-lint`, `ytserv`'s refusal),
  6 and 7 (the TUI's JSON popup and its two refusals), 8 (module K sealing),
  9 (the write's travel past the leader), 10 (effective values,
  `yt_config_effective`). Section 13 (the shared row) is owned by ch02.
  Kept and rewritten from `yui`'s side: 2 (no types), 11 (what `yui` edits -
  corrected), 12 (the planned cell views - now in the tree), 14.
- Outline corrections: "yui writes exactly eleven fields of one table's sync
  config while reading none of them back" - `yui` now reads them back
  (`get_tables` decodes the `A` row) and writes the full configuration object
  (`[cfgtabl]`), ten request fields of which two are refused when true; the
  planned cell views are now code in `src/nocode` and `web/src/nocode`, not
  compiled.
- New from the code: a `yui` save replaces the table's whole settings with
  defaults for every field it does not expose, without reading the row; no
  compare-and-swap on a table's settings.
- Open items: whether a follower refuses a config-all row (`yui` hides it);
  whether the full-replacement save is intended; no measurement.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/05-the-table-list/` - the list's entry, statuses, a put and a delete, who may | **Verified** example; **tested** - lab run, `target/suites/s14.log` (`a1`, `b1`, `e1`, `f1` of 10 passed); shape and SQL from `src/ytc/tabl.rs` at `f1f521f` |
| `ex/p5/05-a-save-writes-the-whole-value/` - `model.py`, a copy of `to_db_json`, run 2026-12-06 | **Simulated** example - evidence about the argument; the behaviour stays **derived** from `TableConfigRequest::to_db_json` |
| Figure 5.05.1 `img/p5-05-table-status.svg` | **tested** - S14 `a1`, `b1`, `b3`; the leader lookup **shipped**, `leader_of` |
| Figure 5.05.2 `img/p5-05-whole-value.svg` | **derived** - `to_db_json`, `upsert_table_config`; the stored row's fields are illustrative; the dashed panel is the chapter's own suggestion, **not built** |

Open (steps 3 and 4):

- No test asserts what a save keeps or resets of a stored value; the
  central finding stays **derived**, with a simulation beside it.
