---
published: false
---

# 4.02 Server functions: Python next to the data - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 32 K characters across 14 sections; the sources carry more than the
chapter needs.

## The sections

1. **A function is a row, and its tables come from one file**
   Settles that the whole runtime's state is five tables - rppd_config,
   rppd_function, rppd_function_log, rppd_cron, rppd_function_state - and that
   rppd.yaml is their only definition, applied by SchemaGuard at startup with
   absence meaning unchanged and no DROP and no hand-written CREATE or ALTER;
   backed by rppd/README.md §Schema, rppd/rppd/rppd.yaml (header comment plus
   the five table blocks), and asserted on every node by check R0 in
   yt-cluster-lite/tests/topology/92_rppd.sh, which uses the secret_names column as
   the witness that the yaml and not old DDL made the tables.

2. **Two dispatch paths, and the cluster build has only one**
   The chapter's contract correction: the README's mechanism is a per-row
   rppd_event() trigger from rppd's own C extension (rppd-pg-c/README.md:
   rppd_event(), rppd_info(), rppd.node = 'local' to switch trigger processing
   off), while the shipped cluster has no rppd_event at all - ytpgc exports
   yt_complete, yt_info, yt_synchronize, yt_diff_apply and nothing else, the
   trigger form being pgrx-era and gone since 2026-10-16 - and dispatches
   instead from CfgTabl.on_commit_python after the cluster commit; source: the
   header of yt-cluster-lite/tests/topology/92_rppd.sh, rppd/README.md §Overall
   architecture, yt-cluster-lite/tests/pipeline/02_register.sh (the A-row
   CgoSAhABGgIQAUAB and the yt_synchronize trigger, not an rppd one).

3. **The row is visible, because the commit already happened**
   Settles what chapter 01 handed here: the README's own caveat that selecting
   the row by id inside an INSERT trigger can find nothing and its workaround
   of sleeping a second (rppd/README.md §Usage note) is answered by the
   on-commit path - "use this flag instead of RPPD trigger for every row, so
   data will be available" (quoted in 92_rppd.sh) - and that the race is only
   narrowed, not removed, because a non-origin node may not have materialised
   the row yet, which is why yt-cluster-lite/tests/pipeline/fn1_src_to_queue.py
   still prints "no row for ID" rather than assuming one.

4. **What a call is handed, and what it is not**
   The complete locals list with its origin: DB, TOPIC, TABLE, TRIG (UPDATE 0,
   INSERT 1, DELETE 2, TRUNCATE 3) and one upper-cased local per key column
   from rppd/README.md §variables - kwargs, plus VALUE and TRACE which that
   list omits and which rppd/rppd/src/py.rs:252-295 shows bound beside them
   (VALUE from the event's value, TRACE only when the committing transaction
   carried a traceparent - yt-cluster/resilience.md §Pipeline trace, built in
   part 2026-10-13); CH, DF and SECRET are named here and handed to chapter
   03, and print reaches rppd_function_log.output only with fn_logging on
   (py.rs stdout capture).

5. **`schema_table` decides what fires a function, `topic` decides what queues
   behind it**
   Settles the registration semantics from the column descriptions in
   rppd/rppd/rppd.yaml: schema_table is the table whose event fires the
   function and a leading slash makes the row an etcd watcher instead; topic
   empty means per table, `.column` per value, any other name a shared global
   queue; queue = true runs consecutive events of one topic in order; priority
   orders the rest - with both forms side by side in
   yt-cluster-lite/tests/pipeline/02_register.sh ('public.bench_src' with topic
   '.id', and '/q/analytics' with topic '').

6. **Where it runs: one instance per database, and a master that is a row**
   Settles placement and mastership: rppd elects nothing - "whoever be able to
   safe and undoubted updated self as master on configuration table"
   (rppd/README.md §Overall architecture), master is a UNIQUE bool so a second
   true is a constraint violation rather than a contest (92_rppd.sh), only the
   master runs scheduled jobs while the others keep their schedules moving;
   embedded, ytserv's sync_rppd_config mirrors the cluster roster into
   rppd_config each heartbeat and moves master to the elected leader within 15
   s by set_master() without a restart (yt-cluster-lite/tests/pipeline/README.md
   trap 1, rppd/examples/README.md), a non-master hands the event to the
   master, and since 2026-10-16 every database with rppd tables runs its own
   instance with its own pool and master (yt-cluster/combined-config.md, D11;
   serve_rppd is node scope, rppd_schema cluster scope, yt_info('U') shows
   each).

7. **Deploying a function: paste the code, or name a commit**
   Settles how a body gets into the row and when the runtime notices: checksum
   is the sha256 that refreshes the cache and code stays NOT NULL so "not
   fetched yet" and "deliberately empty" cannot be the same state; the opt-in
   source_git, source_git_ref (NULL is a moving HEAD), source_git_dir,
   source_git_file, source_git_depth, source_secret_name (a name, never a
   value, because the table replicates) and script_tag written by the cluster
   - all from rppd/rppd/rppd.yaml [rppd-git]; reload is within seconds by the
   extension's own triggers and whole-table every minute (rppd/README.md §Test
   a function, closing paragraph), while under the cluster 92_rppd.sh has to
   restart every node because ytserv caches rppd_function at startup.

8. **`required_version`: what a function demands of the schema**
   Settles the four values and the division of labour: NULL, V against
   min_schema_version, R against schema_git_tag because repeatable scripts
   differ inside one version so a tag is identity and not ordering, B for both
   (rppd/README.md §What a function requires of the schema); and states the
   open seam - the README says rppd only keeps these columns and reads none of
   them, while rppd/rppd/rppd.yaml says an unmet min_schema_version means not
   installed with the reason in error - handing enforcement to Part 2 chapter
   15.

9. **The execution log, and the error it reported instead**
   Settles the operator's only window into a call and the two ways it misled:
   rppd_function_log is one row per call only when fn_logging is on, purged
   after cleanup_logs_min, carrying trig_value, trig_type, started_at,
   took_ms, output, error_msg and a NULL test_level for a real call
   (rppd/rppd/rppd.yaml); a node that cannot find itself in rppd_config gets
   id = 0 and refuses every event with RPPD-E122 not started - older builds
   said "not a master" - and a SELECT_LOG that omitted output made any log row
   break startup into the same misleading message
   (yt-cluster-lite/tests/pipeline/README.md traps 1-2, rppd/examples/README.md).

10. **The interpreter is the process: no sandbox yet**
    States plainly what runs the code today - full CPython via pyo3, no
    sandbox, no per-call limit, "a function runs as the rppd process"
    (rppd/monty.md, the side-by-side table) - that signing, approving and
    verifying a body on call is a TODO line and not a feature (rppd/TODO.md,
    README §TODO), and what is actually built of the replacement: the engine
    split and rppd_function.runtime (CPython | RustSandbox) in 0.2.21, with a
    row of an unknown runtime held back and the reason in error (RPPD-E175,
    E176), the Monty interpreter itself still design - and that it cannot load
    psycopg2, etcd3, clickhouse_connect or ballista, so it runs beside CPython
    rather than replacing it.

11. **The ceiling is `max_db_connections`, and the GIL sits under it**
    Settles the cost model of putting Python inside the node: throughput
    tracks rppd_config.max_db_connections (default 10) and then stops, which
    reads from outside as a queue or delivery problem and is not one
    (rppd/examples/README.md, Executor notes); one interpreter means calls
    queue on the GIL (rppd/monty.md); and two defects that made this concrete
    - a drive-token leak that silently retired one executor token per shelved
    event until the node stopped executing with work still queued, and a
    synchronous invoke() on an async task that blocked the only worker on a
    one-core node, starving the gRPC server and the cluster's ping and apply
    loops (yt-cluster-lite/tests/pipeline/README.md root cause 3, both fixed with
    respawn_drive() and block_in_place); plus the rule a reader will break
    first - a read-only function must still end its transaction or the reused
    connection sits idle in transaction holding ACCESS SHARE and blocks DDL
    and TRUNCATE.

12. **What is tested, and what the tests had to fix first**
    The evidence, with its conditions: yt-cluster-lite/tests/topology/92_rppd.sh on
    the seven-node docker cluster asserts the yaml-made tables on every node,
    the roster ytserv wrote, exactly one master, a committed row on the leader
    producing a sink row and a log row with no error, and - because a shared
    library is not an interpreter - that a python 3.12 standard library is
    present at all beside the vendored libpython3.12 the deb ships;
    yt-cluster-lite/tests/pipeline/README.md gives the end-to-end run of 2026-09-15
    (ytserv 0.14.0, ClickHouse 26.8.4.11, three-node lab, cc=half, pgbench -c
    2 -j 2): 13 queue puts, 13 dispatched, 13 acknowledged, 13 executed, 13
    ClickHouse rows, after three fixed defects in the dispatcher, the
    acknowledge path and the executor; rppd's own problems.md R1 (a cancelled
    queue watch never re-watched, fixed in 0.2.17) is the one defect of its
    own it lists.

13. **Where the argument fails**
    Concedes the real things: on_commit_python fired for only 13 of 20
    committed rows under two concurrent pgbench clients and serial inserts do
    not show it - still open, upstream of the queue, in ytserv's notify path,
    not in rppd (yt-cluster-lite/tests/pipeline/README.md §Still open); a reading
    of the code says on_commit_* may not fire at all when the commit party is
    every holder, since the event is sent from apply_all which returns early
    with no holder left to apply (yt-cluster/llm/llm2.md, finding 2, code
    reading not a run); a function dispatched to a forever spare was lost
    because a spare writes nothing, which is why the roster excludes it
    (ytserv P18, 2026-10-29, 92_rppd.sh); mastership by row leaves a handover
    window in which a scheduled job does not run at all rather than twice;
    delivery is at least once so a function with retries must be idempotent
    (chapter 01's table, rppd/rppd/rppd.yaml max_attempts); and a deb that
    vendors libpython without a standard library cannot run a server function
    at all, which is a packaging property and not a design one.

14. **What follows**
    Hands off exactly as the plan divides it: chapter 03 for what a call can
    reach (DB, CH, SECRET, DataFusion) and what it must not, chapter 04 for
    test(level) and the definitions-only check, chapter 05 for cadence,
    circuit breaker and traffic shaper around a pipeline that keeps failing,
    chapter 08 for the latency claim this chapter asserts and does not
    measure, and Part 2 chapter 15 for who enforces required_version.

## What no source provides

- No measurement of the thing the chapter is about: nothing times a
  commit-to-function dispatch, or a call's own overhead. The only throughput
  statement is qualitative ("throughput tracks max_db_connections and then
  stops"), and chapter 08's measured claim is about the queue path, not the
  on-commit path.
- No source says how many key columns become locals, or what a composite or
  non-integer key does to their names. `rppd/src/py.rs` loops over whatever
  `trig_value` holds; chapter 01's "up to three trigger columns by name" is in
  no source read for this chapter.
- `TRIG = 3` is TRUNCATE in the kwargs list, but no source shows a truncate
  reaching a function - a FOR EACH ROW trigger cannot fire on TRUNCATE and the
  on-commit path is per row. Whether the value is reachable at all is
  unsettled.
- Nothing states what a failing function does to the transaction that fired
  it. That dispatch is strictly after commit and cannot roll it back follows
  from the mechanism's name and from `apply_all` being post-commit, but no
  document says it in a sentence, and a reader will want that sentence.
- `rppd_function.env` and `rppd_function.sign` are declared as `json` in
  `rppd.yaml` with no description, and no document defines either. `sign` is
  presumably the unbuilt code-signing column named in TODO.md, which is an
  inference.
- No measured figure for the mastership handover window. One observation
  exists (`rppd_config.master` moved within 15 s when leadership was forced)
  and the cron-miss window it implies is not measured at all.
- Python dependency management across nodes is undocumented: the interpreter
  is the embedded, system-wide one (`sudo python3 -m pip install
  psycopg2-binary etcd3 clickhouse_connect`, not a venv), and no source says
  how a cluster keeps packages in step, or what a node with a missing package
  does to a function that is registered everywhere.
- The Russian counterpart of chapter 4.01 is still a stub, so the RU register
  for "server function", "dispatch" and "runtime" has no precedent chapter in
  this part to inherit from; this chapter's RU titles set it.

## In the contract, in no source read

- The plan's "triggers on insert, update, delete" is not the shipped cluster's
  mechanism. `92_rppd.sh` records that the C extension exports no `rppd_event`
  - the trigger form is pgrx-era and gone since 2026-10-16 - and that dispatch
  comes from `CfgTabl.on_commit_python` after the cluster commit. The row
  trigger exists only for standalone rppd with its own extension
  (`rppd-pg-c`). The chapter must publish both paths and say which is which;
  written as the plan words it, it would be false of the product.
- A complete "kwargs" list cannot be cited to a document. `rppd/README.md`
  omits `VALUE` entirely and documents `TRACE` in a different section; the
  full set is only visible in `rppd/rppd/src/py.rs`. Any list the chapter
  prints is partly derived from code reading and has to say so.
- "What a function requires of the schema" has two sources that disagree on
  who enforces it: `rppd/README.md` says rppd keeps the columns and reads none
  of them, `rppd/rppd/rppd.yaml` says an unmet `min_schema_version` means the
  function is not installed with the reason in `error`. Which component
  refuses a mismatch is an author question, not something either source
  settles.
- Nothing supports presenting "Python next to the data" as safe for code the
  operator does not trust. There is no sandbox (a function runs as the rppd
  process), no per-call limit, and signing, approving and verifying a body on
  call is a TODO line; of the replacement only the engine split and the
  `runtime` column are built, the sandbox itself is design.
- The plan's thesis does not mention the firing gap, and a chapter that
  delivers the contract without it would mislead: under two concurrent clients
  `on_commit_python` fired for 13 of 20 committed rows, and that is still
  open.

## On the sources

Read in full: rppd/README.md (20,624 bytes - the real one, not the 4.2 K
abridged copy on the site), rppd/rppd/rppd.yaml (585 lines, the canonical
table definition and the richest single source for this chapter),
rppd/monty.md, TODO.md, problems.md, examples/README.md, test_fn.py,
test_health_fn.py, rppd-pg-c/README.md, and rppd/src/py.rs:240-300 plus the
locals constants in monty_rt.rs. Test evidence:
yt-cluster-lite/tests/topology/92_rppd.sh (read whole - its header carries the
dispatch-path correction) and yt-cluster-lite/tests/pipeline/README.md,
02_register.sh, fn1_src_to_queue.py. Also vkrinitsyn.github.io/yt/pillars.md
(pillars 10-13), cap/p4/00-part.md,
cap/p4/01-the-glue-moved-into-the-database.md, cap/p1/16 (English headings and
opening) and cap/ru/p1/16 (RU heading register, including the fixed «Где довод
не работает» and «Что дальше»). Three notes. (1) yt-cluster/rppd/ is a second
checkout of the rppd repository; everything above is cited from rppd/ per the
plan's source table. (2) Internal sources under R4 -
yt-cluster/combined-config.md (D11, one rppd per database, serve_rppd and
rppd_schema scopes, yt_info('U')), yt-cluster/resilience.md (the
on_commit_python trace route, built in part 2026-10-13) and
yt-cluster/llm/llm2.md (the apply_all early-return finding) - are used for
shipped behaviour and for one named gap only; no decision log, owner name or
TODO list from them is reproduced, and the llm2.md item is a code reading and
would be tagged as one. (3) One tension to resolve with the author rather than
paper over: pipeline/README.md says in its results table that on_commit_python
\"fires for every row\" (30/0, 26/0, 20/0 across runs) and then, in §Still
open, that only 13 of 20 committed rows fired it under concurrency. Both are
dated 2026-09-15 in the same document. The chapter should carry the
pessimistic statement with its conditions and flag the per-run rows as the
serial case, and the VERIFY queue should ask which run is which.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Функция - это строка, а её таблицы берутся из одного файла
2. Два пути доставки события, в кластерной сборке работает только один
3. Строка видна, потому что транзакция уже зафиксирована
4. Что получает вызов - и чего не получает
5. `schema_table` решает, что запускает функцию, `topic` - что встаёт за ней в
   очередь
6. Где это выполняется: по экземпляру на базу данных и master как строка
7. Развёртывание функции: вставить код или указать коммит
8. `required_version`: что функция требует от схемы
9. Журнал выполнения и ошибка, которую он сообщал вместо настоящей
10. Интерпретатор - это сам процесс: песочницы пока нет
11. Потолок - это `max_db_connections`, а под ним GIL
12. Что проверено - и что пришлось исправить, прежде чем проверять
13. Где довод не работает
14. Что дальше
