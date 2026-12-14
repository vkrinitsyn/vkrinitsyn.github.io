---
published: false
---

# 4.02 Server functions: Python next to the data - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| rppd's state is five tables: `rppd_config`, `rppd_function`, `rppd_function_log`, `rppd_cron`, `rppd_function_state`, with the roles in the chapter's table | **shipped** - `rppd/rppd/rppd.yaml`, the five table blocks and their descriptions |
| `rppd.yaml` is the one definition; at startup SchemaGuard adds missing tables and columns, drops nothing, leaves triggers to the extension, skips a destructive difference; absence means unchanged; no hand-written CREATE or ALTER | **shipped** - `rppd/README.md` §Schema; `rppd/rppd/rppd.yaml` header comment |
| With `serve_rppd` on, ytserv creates the tables from `rppd.yaml` in the database rppd uses, tables and columns, never a trigger | **shipped** - `yt-cluster-lite/tests/topology/92_rppd.sh` header §Requirements; `yt-cluster/combined-config.md` (who creates the tables) - internal, mechanism only |
| `serve_rppd` is off by default, deliberately | **shipped** - `92_rppd.sh` header (quoting `rmc.rs`); quote paraphrased in prose |
| The five tables exist on all seven nodes, `secret_names` as the witness | **tested** - `92_rppd.sh` R0; nightly run `20261204-175924`, suite `topology-py`, `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log`, OK line R0; 11 passed, 0 failed |
| Standalone: `rppd-pg-c` provides `rppd_event()` and `rppd_info()`; the operator creates the row trigger; `rppd.node = 'local'` turns trigger processing off | **shipped** - `rppd/rppd-pg-c/README.md` §Usage, §Configuration; trigger DDL from `rppd/README.md` §test example |
| The trigger runs inside the writing transaction and sends the event over gRPC to the master | **shipped** - `rppd-pg-c/README.md` §Files (`grpc_client.c`); `rppd/release-notes/0.2.23.md` (the trigger sends each change to the master). In-transaction timing is **derived** from it being an AFTER ... FOR EACH ROW trigger |
| rppd's own four tables carry the `rppd_event()` trigger, which is how a change is seen within seconds | **shipped** - `rppd.yaml` trigger blocks on `rppd_config`, `rppd_function`, `rppd_function_log`, `rppd_cron`; `rppd/README.md` §Test a function, closing paragraph |
| A function fired by the trigger, with the extension and two rppd processes | **tested** - `rppd/e2e/run.sh` R2; `rppd` `e2e` workflow run 47383768464, 2026-12-04, 13 passed, 0 failed (`gh run view --log`) |
| When the master cannot be reached, the trigger fails the statement; `rppd_config`'s events are a WARNING only, so a node can take over | **shipped** - `rppd/release-notes/0.2.23.md` §Fixed, last item |
| A write to a table with the trigger is only as available as the rppd master | **derived** - from the row above |
| YT Cluster's `ytpgc` exports no `rppd_event`: `yt_complete`, `yt_info`, `yt_synchronize`, `yt_diff_apply` and companions | **shipped** - `92_rppd.sh` header §Which of the two dispatch paths (`nm -D` on the shipped .so); grep of `yt-cluster/ytpgc` for `rppd_event`: no match |
| The event comes from the table flag `on_commit_python`; the quoted comment | **shipped** - `yt-cluster/ytserv/src/state/rppd_etcd.rs` comment above `send_to_rppd` (internal; the line is also quoted in public `92_rppd.sh`) |
| After the cluster commit ytserv sends the table, operation, row columns and traceparent to the embedded rppd | **shipped** - `rppd_etcd.rs::send_to_rppd` (`DbEventRequest` fields); file not named in prose |
| The commit does not wait for the function | **derived** - the event is sent on a channel after the commit (`send_to_rppd`) |
| A committed row on an `on_commit_python` table runs the function; flag encoded with `ytctl --encode-table-cfg` | **tested** - `92_rppd.sh`; nightly run `20261204-175924`, suite `topology-py`, `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log`: `on_commit_python encodes to a config (CgJAAQ==)`, `the python function ran and wrote to the sink` |
| Ch. 01's 'extension puts a trigger on the target table' is false of the cluster product | **derived** - from the two dispatch rows; correction of `cap/p4/01-the-glue-moved-into-the-database.md` §What actually moved inside, which ch. 01 may need to qualify |
| README warns that selecting the row by id in an INSERT trigger can find nothing; workaround a one-second sleep | **shipped** - `rppd/README.md` §Usage, NOTE |
| On-commit: on the committing node the row is there; the function runs on the master (leader), which need not be the origin; a node whose apply has not landed finds nothing | **shipped** - `92_rppd.sh` comments (functions run on the rppd master; a non-master hands the event to it); `pipeline/fn1_src_to_queue.py` (the quoted check) |
| A failing function cannot roll back the write; its own writes are a separate transaction | **derived** - from dispatch after commit. No source states it |
| A call's code runs as a module body: the names are its globals, its defs see them, the namespace is cleared after | **shipped** - `rppd/rppd/src/py.rs` `PyContext::invoke` (comment 'one namespace, as a module's', `clear(&locals)`) |
| The locals table: `DB`, `TOPIC`, `TABLE`, `TRIG` (0/1/2/3), upper-cased columns from `trig_value`, `VALUE`, `ETCD`, `CH`, `DF` (feature `datafusion`), `TRACE`, `SECRET` (with `secret_names`), with their conditions | **derived** - from `py.rs` `invoke` (lines binding each name); `rppd/README.md` §variables - kwargs omits `VALUE` and `TRACE`, §Tracing documents `TRACE`, §Secrets `SECRET` |
| `RPPD_RUNTIME` in the environment, `CPython` | **shipped** - `py.rs` (`os.environ` set_item); `rppd/README.md` §Runtime |
| `print` reaches `rppd_function_log.output` only with `fn_logging` | **shipped** - `py.rs` `invoke` (stdout capture only when `fc.fn_logging`) |
| No source covers composite or non-integer key names; TRUNCATE reaching a function is shown nowhere | **not built** as documentation - gap carried from `02_outline.md` §What no source provides; to VERIFY |
| `schema_table`, `topic`, `queue` (default true), `priority` (default 1) semantics; leading `/` makes an etcd watcher | **shipped** - `rppd.yaml` `rppd_function` column descriptions and defaults |
| Pipeline registration of `public.bench_src` with `.id` and `/q/analytics` with '' | **shipped** - `yt-cluster-lite/tests/pipeline/02_register.sh` (quoted) |
| `.id` orders per row; empty serialises the table; a shared name serialises its users; too wide is slow, too narrow runs two at once | **derived** - from the `topic` and `queue` descriptions |
| rppd elects nothing; master is whichever node marks itself in the table | **shipped** - `rppd/README.md` §Overall architecture (last bullet) |
| `master` is true or NULL with a unique index; a second true is a constraint violation | **shipped** - `rppd.yaml` `rppd_config.master` (index unique, 'Used values: true or null'); `92_rppd.sh` comment |
| Only the master runs jobs; others keep schedules moving; a new master does not fire missed jobs | **shipped** - `rppd/README.md` §Overall architecture |
| Standalone master runs or forwards an event | **shipped** - `rppd/README.md` §Overall architecture, second bullet |
| A second node joins; the master stops; the second takes over and runs a write | **tested** - `rppd/e2e/run.sh` R5; `rppd` `e2e` workflow run 47383768464, 2026-12-04, 13 passed, 0 failed (`gh run view --log`) |
| Embedded: ytserv mirrors the roster each heartbeat, one row per node keyed by host and named by UUID, master on the leader, `set_master` on each tick | **shipped** - `pipeline/README.md` §Three traps, 1; `yt-cluster/ytserv/src/state/mod.rs` `sync_rppd_config` (internal) |
| A forever spare is left out of the roster and consumes no queue, because it writes nothing | **shipped** - `92_rppd.sh` comment ([rppd-spare]); `sync_rppd_config` (internal) |
| Six roster rows for six non-spare nodes, spare absent, exactly one master | **tested** - `92_rppd.sh`; nightly run `20261204-175924`, suite `topology-py`, `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log` |
| A forced leadership change moved `master` within 15 s | **asserted** - one observation recorded in `pipeline/README.md` §Three traps, 1; no log read |
| A node not in `rppd_config` or a table with no master refuses every event with RPPD-E122 (message quoted) | **shipped** - `rppd/rppd/locales/en.yml` `rpc.not_started`; `rppd/examples/README.md` §Three things |
| One rppd per database with rppd tables, its queues under `/q/<database>/` for a non-default database, the leader master of each | **shipped** - `yt-cluster/combined-config.md` D11 (internal); `25_cross_db.sh` header check 13; `sync_rppd_config` ('the leader runs every database's functions') |
| `yt_info('U')` names per database the master its instance runs on | **shipped** - `yt-cluster/combined-config.md` (yt_info('U') row, `rppd=<master uuid8>`) - internal |
| Tables created in a users database on every node, an instance started on every node, its function run once on the leader in its own instance, the other instance ran nothing | **tested** - `yt-cluster-lite/tests/topology/25_cross_db.sh` checks 13a-13c; nightly run `20261204-175924`, suite `topology-py`, `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log`, 185 passed, 0 failed |
| `code` NOT NULL so not-fetched and deliberately-empty differ; `checksum` sha256, cache refreshed on change | **shipped** - `rppd.yaml` `code`, `checksum` descriptions |
| rppd notices changes within seconds via the extension's triggers and reloads every table whole every minute, incl. under YT Cluster | **shipped** - `rppd/README.md` §Test a function closing paragraph; `release-notes/0.2.19.md` §Changed |
| The nightly restarts every node after registering | **shipped** - `92_rppd.sh` (`restart_all` after insert). Its comment says ytserv caches `rppd_function` at startup; the README's per-minute reload disagrees - prose follows the README; to VERIFY |
| `source_git*`, `source_secret_name` (name only, table replicates), `script_tag` declared; nothing in rppd or ytserv reads them | **design** - declared in `rppd.yaml` [rppd-git]; grep of `rppd/rppd/src` and `yt-cluster/ytserv/src` for `source_git_file`, `script_tag` on `rppd_function`, `min_schema_version`: no reader (ytserv's `script_tag` hits are sge's history table) |
| `required_version` values NULL, V, R, B and the R rationale | **shipped** - `rppd/README.md` §What a function requires of the schema; `rppd.yaml` `required_version` |
| A tag is identity, not ordering | **shipped** - `rppd.yaml` `schema_git_tag` description |
| rppd keeps the columns and reads none; no component in the sources read checks them | **shipped** as storage - `rppd/README.md` same §; `release-notes/0.2.19.md` ('stored only'); grep as above |
| An unmet `min_schema_version` means not installed with the reason in `error` | **design** - `rppd.yaml` `min_schema_version` description; no implementation found. Enforcement deferred to Part 2 ch. 15 |
| `fn_logging` off by default; log columns; `took_ms` NULL until the call ends | **shipped** - `rppd.yaml` `rppd_function.fn_logging` default, `rppd_function_log` columns; `rd_fn.rs` `INSERT_LOG` (no `took_ms`) - NULL-until-end **derived** |
| `cleanup_logs_min` purges after N minutes, only with `fn_logging`, 0 keeps | **shipped** - `rppd.yaml` description; `rppd/rppd/src/rd_fn.rs` `DELETE_LOG` (`cleanup_logs_min > 0`) |
| A logged event with `took_ms` NULL held by the breaker is run again after a restart | **shipped** - `rppd/README.md` §Circuit breaker ('a restart has both again') |
| A log row with no error after the commit | **tested** - `92_rppd.sh`; nightly run `20261204-175924`, suite `topology-py`, `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log`: `the execution log records a run with no error` |
| CPython via pyo3, full language, host version, stdlib and pip; no sandbox; runs as the rppd process; no per-call limit | **shipped** - `rppd/monty.md` §CPython (pyo3) and Monty side by side |
| Embedded, the process is `ytserv-all` | **shipped** - `yt-cluster/ytserv/Cargo.toml` (`ytserv-all`, `required-features = ["rppd"]`) - internal; `topology/README.md` (only ytserv-all has rppd) |
| Packages installed system-wide, not a venv | **shipped** - `pipeline/README.md` §Running it |
| No source says how packages are kept in step or what a missing package does | **not built** as documentation - gap; to VERIFY |
| GRANTs on `rppd_function` are the boundary of what code runs | **derived** - from `rppd/README.md` §Secrets ('its GRANTs are the boundary', said of `secret_names`) applied to `code` |
| Signing, approving and verifying a body on call is planned work; `sign` has no description and no reader | **not built** - `rppd/README.md` §TODO; `rppd.yaml` `sign` (json, no description) |
| `RustSandbox`: Monty, Python 3.14 subset, worker processes, feature `monty` off by default, in rppd 0.2.22 on crates.io | **shipped** - `rppd/release-notes/0.2.22.md` §New; `rppd/rppd/Cargo.toml` [features]; crates.io API: 0.2.22 published 2026-12-01, 0.2.23 2026-12-02 |
| Same names; `DB`, `ETCD`, `CH`, `DF` as Rust objects for the common part; other OS calls refused; limits from `RPPD_MONTY_*`, 30 s and 256 MB default; worker as rppd's user, environment cleared | **shipped** - `rppd/monty.md` §Built, §The sandbox at run time |
| A sandboxed function runs on an INSERT through the trigger | **tested** - `rppd/e2e/run.sh` R3; `rppd` `e2e` workflow run 47383768464, 2026-12-04, 13 passed, 0 failed (`gh run view --log`) |
| Monty loads no pip packages; psycopg2 extras, etcd3 watch, ballista DataFrame stay CPython | **shipped** - `rppd/monty.md` §Monty as checked, §The same services ('Stays CPython-only') |
| The column decides; an unknown or unbuilt runtime holds the row back with RPPD-E175/E176 | **shipped** - `rppd.yaml` `runtime`; `release-notes/0.2.22.md`; `locales/en.yml` `engine.none`, `engine.unknown` |
| `ytserv-all` builds rppd with CPython and without `monty`, so a RustSandbox row there is held back | **derived** - `yt-cluster/ytserv/Cargo.toml` (rppd `default-features = false`, features `etcd-provided`, `lib-embedded`) with `rppd/rppd/Cargo.toml` (`lib-embedded = ["python"]`) |
| Worker packaging and embedded master choice by runtime are open | **not built** - `rppd/TODO.md` items 2-3; `rppd/monty.md` §Open |
| A call needs a context; at `max_db_connections` (default 10) with none free the event is re-queued and driven later; concurrent calls bounded by it | **derived** - `rppd/rppd/src/rd_config.rs` (executor: `pop_context`, re-queue, `respawn_drive`); default from `rppd.yaml` |
| From outside it looks like a slow queue and is not a queue problem | **shipped** - `rppd/examples/README.md` §Executor notes, last paragraph |
| One interpreter; calls queue on the GIL | **shipped** - `rppd/monty.md` side-by-side table, Concurrency row |
| The call runs under `block_in_place`, so a one-core node keeps answering gRPC, pings and applies | **shipped** - `rd_config.rs` comment at `block_in_place`; `rppd/examples/README.md` §Executor notes |
| A read-only function must end its transaction or holds ACCESS SHARE idle in transaction, blocking TRUNCATE and DDL | **shipped** - `rppd/examples/README.md` §Three things; `pipeline/README.md` §Three traps, 3; `fn1_src_to_queue.py` comment |
| Tested-table row 1 (rppd e2e R1-R5) | **tested** - `rppd` `e2e` workflow run 47383768464, 2026-12-04, 13 passed, 0 failed (`gh run view --log`) |
| Tested-table rows 2-3 (92_rppd, 25_cross_db), YT Cluster 1.21.11 for PostgreSQL 18, seven nodes | **tested** - nightly run `20261204-175924`, suite `topology-py`, `yt-cluster-lite/tests/nightly/logs/20261204-175924/topology-py.log` (`Using yt-cluster_1.21.11_amd64-pg18.deb`); fixture A seven nodes, n7 spare per `topology/README.md` |
| ytserv-all links a vendored `libpython3.12`; `Py_Initialize` needs the stdlib; the check finds it on the fixture's image | **tested** - `92_rppd.sh` last check, log lines `lib: libpython3.12.so.1.0`, `stdlib: /usr/lib/python3.12` (image from ubuntu:24.04); vendoring is **shipped** per the script's comment |
| Nothing times commit-to-function dispatch or call overhead; no nightly check counts dispatches against commits | **derived** - absence across the suites read (`92*`, `25_cross_db`, `pipeline/`) |
| 13 of 20 committed rows fired `on_commit_python` under `pgbench -c 2 -j 2 -t 10`, 2026-09-15, ytserv 0.14.0, three-node lab, cc=half; the 13 all reached ClickHouse; serial inserts do not show it; listed open | **asserted** - recorded in `pipeline/README.md` §Results, §Verified lossless, §Still open; no run log read. The same document's results table says 'fires for every row' (30/26/20) - tension to VERIFY |
| On-commit events are sent from the apply step, which returns early when no node is outside the commit party | **derived** - code reading: `yt-cluster/llm/llm2.md` §8 item 2 (internal), re-read in `ytserv/src/state/cluster.rs` `apply_all` (early `return true` before `notify_data`). Not run |
| Handover window: missed jobs are not fired; its length unmeasured | **derived** - from the master rows; window not measured |
| With `max_attempts`, retried; a message acknowledged only after success or DLQ; retries need idempotence | **shipped** - `rppd.yaml` `max_attempts` description; `rppd/README.md` §Circuit breaker |
| A CPython function can read files, open sockets, hold memory and stop the node | **derived** - from 'a function runs as the rppd process' (`monty.md`) |
| Chapter hand-offs (03, 04, 05, 08, Part 2 ch. 15) | **derived** - `cap/PLAN.md` §4 Part 4 table |
