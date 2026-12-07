---
published: false
---

# 5.13 Audit in the interface - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" as defined in `01_status.md`. "In the tree" = in `f1f521f`, not
compiled into 0.4.1.

| Claim | Status |
|---|---|
| The five questions a record answers | **derived** - the book's standard |
| `yui` logs to stdout/stderr | **shipped** - `println!`/`eprintln!` throughout `src/` |
| The tabled log lines and whether they name the person | **shipped** - `auth.rs` `new_token` ("registered {src}: {login}"), DPoP refusals (`verify_dpop_key`); `tabl.rs` `upsert_table_config`; `purge_api.rs` (`[pause]`, `[purge]` lines); `config.rs` `discover` ("init:"); `db.rs` `store_config` ("stored to db") |
| Jobs, single SQL, shell commands, provisioning, triggers, a node removed, user changes leave no line | **derived** - no `println!` in `job.rs`; `node_exec_api.rs` only sudo-check lines; `tabl.rs` trigger handlers; `auth.rs` user handlers. Corrected 2026-12-06 (step 3): a node added or changed does leave a line, `add node at cluster: <cid>` and `update node at cluster: <cid>/<node>` (`node_api.rs`), naming no person - seen in the lab run's S7a log of `yui` (`ex/p5/13-what-the-log-says/`); the chapter's table now carries them |
| The log is plain text in the host's hands | **derived** |
| Config row version raised per save, older copy refused; no history table | **shipped** - `config.rs` `[ytcc2]` (`ytcc2_seen`), `db.rs` `store_config`; `src/schema.yaml` (one table) |
| Jobs and diffs in memory, 200 finished kept, lost at restart | **shipped** - ch01 rows |
| A host-key accept leaves a line with the fingerprint, not the Admin | **shipped** - `node_api.rs` `accept_ssh_key` (`[node <id>] SSH host key accepted by an Admin: <fp>`), `node.rs` (`SSH host key pinned`). Corrected 2026-12-06 (step 3) from "not recorded" |
| Activity is a snapshot | **shipped** - `api/cluster.rs` |
| No route or page reads an audit table | **derived** - route table; no `yt_audit` in `src/` or `web/src/` |
| History table found by option, `schema_guard` key, or convention (`_history`, `_hist`, `_log`, key columns plus a timestamp) | **in the tree** - `sg.rs` module doc, `HISTORY_SUFFIXES` |
| Read by key, parameters, 200 rows, newest first; panel orders `changed_at`, `changed_by`, `op` first | **in the tree** - `runner.rs` `history`; `HistoryPanel.vue` `columns` |
| `yui` writes no history row | **derived** - `runner.rs` writes the base table only |
| Ordering uses the first timestamp column of the form's own table | **derived** - `runner.rs` `history` (`gen.columns ... contains("timestamp")`) |
| `yt_nc_form` keeps every version, published never changed, `created_by`/`created_at`; flows with a history table; `yt_nc_signoff` with a hash | **in the tree** - `yt_nc.yaml`, `store.rs` |
| The plan says each table gets a history table; the form table has none | **design** - `nocode.md` §6.1; **derived** - `yt_nc.yaml` |
| What an operator must put around `yui` | **derived** - the book's reading |
| No suite checks any record | **not built** - `tests/SUITES.md` |

## Notes for the editor

- Scope: the outline is built on the extension's `yt_audit` table, its
  triggers, its control-channel use, `sge_history` read by `ytctl`, and the
  etcd approval record - all `yt-cluster`/`ytctl`/`etcd` internals. Dropped:
  sections 2-7, 9-11. Kept from `yui`'s side: 1 (what audit means), 8 ("no
  screen reads it" - true of `yui`), 12 (the designed history and
  sign-offs - now partly in the tree), 13 (activity is not audit), 14. The
  section on what `yui` logs is new, read from the code.
- One open finding of `yui`'s own suite notes about a log line was left out
  of the chapter and this file under R4 (an unpatched weakness); it is
  reported to the author directly.
- Open items: whether `yui` will write an operation record (none planned in
  `TODO.md`, `tasks.md`, `nocode.md`); the form table's missing history.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/13-what-the-log-says/` - `yui`'s log lines from the run | **Verified** example; **shipped** for the lines (their sources in `src/ytc/` at `f1f521f`); the lines themselves read in the lab run's `target/suites/s7a.log`, where the runner appended `yui`'s log to the failed suite's |
| `ex/p5/13-a-rows-history/` - the history lookup and its query | **Illustrative** example; **in the tree** - `src/nocode/sg.rs`, `runner.rs` `history` at `f1f521f`, not compiled |
| Figure 5.13.1 `img/p5-13-who-is-recorded.svg` | **shipped** for the lines (`println!`/`eprintln!` in `src/ytc/`); "no line" **derived** from their absence; the dashed band **in the tree** / **design** |

Corrected in the chapter (2026-12-06, step 3), found while reading the log
for the example and the code for the figure: a node added or changed, and
a host key pinned or accepted, each leave a line naming no person; the
chapter had them under "no line" and the accept as "not recorded". The
table, the list after it and the *Pinned host keys* paragraph are
corrected, with their rows above.

Open (steps 3 and 4):

- The history read orders by "the first timestamp column" of the form's
  generated columns; those are kept in a sorted map (`gen.columns`), so
  "first" is first by column name, not by position in the table. The
  chapter's wording does not say which; left as written.
