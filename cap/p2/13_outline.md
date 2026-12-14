---
published: false
---

# 2.13 Rolling across the cluster - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **A roll starts as one row, and any node will do**
   The whole entry point: `insert into public.sge_history (source,
   source_type, version, msg) values ('roll','Y','1.4','yt:roll')` on any
   node, no leader required; the `yt_sge_roll` trigger wakes that node's
   ytserv on commit and each node also re-reads its rows every 5 s, so a row
   written while ytserv was down is still found; only a `yt:roll` row starts
   one, never a row written with `sge.rolling` set, and the rows sge writes
   per script never say `yt:roll`, so a roll cannot fan out; nothing happens
   at all until module `M` holds a row, when ytserv creates the history table
   and its trigger in every database on every node and `yt_info('E')` moves
   from `off` to `idle` - yt-cluster/sge_worker.md §5 "Starting one" and §2,
   tested by yt-cluster-lite/tests/topology/38_sge_worker.sh W1, W2, W3, W3g (a row
   targeting no node of the cluster starts nothing).

2. **Two workers: one watches the cluster, the other runs sge**
   The split that makes the rest readable: the cluster worker lives on one
   node (the origin, or the leader if the origin dies) and only watches,
   chooses the next node, tells it and notifies, while each node's local
   worker does the real `sge::migrate` against its own database on a thread of
   its own, because sge shells out to blocking `psql` and `git`; no node needs
   another's database credentials or sees another's rows - nodes ask each
   other over gRPC - and the connection is the one setting ytserv already
   connects by, so `psql` (and `git` for a git source) must exist on every
   node - yt-cluster/sge_worker.md §1 (table "cluster worker / local worker")
   and §5 "The move".

3. **The origin applies first, the leader last**
   The order and the reason for it: the origin always applies first, then the
   followers, the leader last; the next node is chosen at each move, so a
   leader change mid-roll puts the new leader last if it has not applied yet,
   and if the origin is the leader the roll starts on the leader; the reason
   is stated, not implied - a leader taking DDL locks is the most expensive
   stall and the node you least want broken, and by the time it is reached the
   change has been proven on every follower - yt-cluster/sge_worker.md §5 "The
   order"; measured by timestamp in 38_sge_worker.sh W3c/W3d (origin first,
   leader last) and W7b (the leader as origin starts there).

4. **One row per node, and no node reads another's**
   What the operator actually sees: the request row with an empty `target`,
   and beside it one row per node written by that node's own local worker when
   it is told - `yt:pending` with `target` naming the node, then `yt:done` -
   each node's `sge_history` holding that node's part only, because the
   history table is node-local and not synced; a node reads only rows naming
   itself, so the rows a physical copy brings from its source are not its own;
   the `msg` vocabulary (`yt:roll`, `yt:pending`, `yt:done`, `yt:failed`,
   `yt:failed halted <node>`, `yt:abandoned`) is introduced here and read back
   in chapter 14 - yt-cluster/sge_worker.md §5 "The move" and the `msg` table
   in §7.

5. **Serial, not parallel, on purpose**
   The design choice with its two payoffs: every node not currently migrating
   is up and serving, and a failure halts with a *known* number of nodes
   migrated rather than an arbitrary one - the sentence that makes the
   recovery procedure of chapter 14 possible at all; the price is that a
   roll's wall-clock cost is the sum of the nodes, not the maximum -
   yt-cluster/sge_worker.md §5 "Serial, not parallel, on purpose".

6. **A node that is away is waited thirty seconds, then taken later**
   Liveness without giving up correctness: the cluster worker waits 30 s for a
   quick restart, then takes another node and returns to this one later, and
   the roll is *not finished* until that node has it too, so the request row
   stays `yt:roll` with every other node done; a node brought back picks its
   part up, and nodes that disagree on the last version done are themselves a
   roll to finish - which is how a node that joined later catches up -
   yt-cluster/sge_worker.md §5 "A node that is away" and "A worker that dies";
   tested by 38_sge_worker.sh W6, W6b (not finished while it is away), W6c,
   W6d.

7. **A failure halts the roll, and the halt is written on every node**
   The halt is a recorded fact, not an in-memory one: the failed node's row
   says `yt:failed <reason>`, and the request row *plus a row on every other
   node* says `yt:failed halted <node>: <reason>`, specifically so that
   nothing moves on if the failed node then goes down and so a roll of another
   version is refused; a node that cannot even write its row answers with a
   failure for 60 s, which halts the roll in the database's own words -
   yt-cluster/sge_worker.md §5 "A failure" and §7; tested by 38_sge_worker.sh
   W4 (the leader is never reached), W4f/W4g (the failed node stopped, the
   leader still knows it is halted), W16/W16a/W16b. Recovery itself is chapter
   14.

8. **A worker that dies: the leader takes the roll over**
   The one place the leader enters: when the cluster worker's node dies the
   leader takes over, and a leader - also a new one after an election - asks
   every node whether a roll is **in progress** (held in memory) or
   **abandoned** (a row in the table never updated as completed), and takes
   over with itself as the origin; if the origin died before any other node
   was told, nothing else changed and its row is found when it returns -
   yt-cluster/sge_worker.md §5 "A worker that dies"; tested by
   38_sge_worker.sh W5 (origin killed mid-roll, the others finish; back, its
   own part stands and its request row closes) and the nemesis run W10 (a node
   killed, one paused, one cut off, two down together, writes going on: every
   node ends on one schema and no acknowledged write is lost).

9. **What keeps a script from running twice, and the one case where it runs
   again**
   The at-most-once story told honestly: a local run still going answers "in
   progress" and is not started again, sge's lock on its history row keeps a
   second run off the node, a ytserv killed under its `psql` leaves that
   script running and the next run ends it first by `application_name`
   `sge-roll`, and each script's row is committed as the script ends - so a
   node running again does not apply one twice; the exception is stated: a
   script that *ended* with no ytserv left to write its row has none and runs
   again, and if it cannot run twice the roll halts there for its operator -
   yt-cluster/sge_worker.md §5 "A worker that dies"; tested by
   38_sge_worker.sh W14 (ytserv killed between two scripts: each script
   applied exactly once on every node, the orphaned `psql` ended, no false
   failure).

10. **All at once shortens the mixed window; it does not remove it**
    The optional mode and its exact limits: `sge_all_at_once` as `*` or a list
    of tables in `yt_config` (so sge never sees it, and a roll names its table
    in the row's `source`); a failure here stops nothing - the other nodes
    finish and the worker notifies, leaving the operator a mixed state to
    resolve; and the concession in the source's own words: the schema is still
    mixed, only for a shorter time, every node takes the DDL locks together so
    none serves writes to that table meanwhile, and a bad migration reaches
    every node - yt-cluster/sge_worker.md §5 "All at once"; tested by
    38_sge_worker.sh W8 (together: a spread under 12 s with each node sleeping
    6 s), W8c-W8f (one node fails, the others finish), W9/W9b/W9d (a named
    table together, an unnamed one still in turn).

11. **What a roll row is refused for**
    The refusals, with the reason written on the row so a CI never waits for
    nothing and nothing is marked done that did not run: a roll while one is
    in progress, halted or abandoned (the worker asks every node over gRPC
    before it starts, and two rolls begun in the same moment are the
    operator's to avoid); a version already done on every node at another
    commit (name a later version; at the same commit, or with none named, the
    row is marked done); a new row of a halted version before it is retried or
    abandoned; another commit of a version some node runs or ran; a commit git
    cannot fetch or a version sge cannot read, caught on the origin before any
    node runs; and rows waiting their turn go oldest first, one that waits
    holding none behind it - yt-cluster/sge_worker.md §5 "Refused" bullet
    list; tested by 38_sge_worker.sh W4c, W22, W27. The plan/approval half of
    §5 is chapter 11's.

12. **One message at the end, and how a CI waits for it**
    The end of a roll as an interface: one JSON message on the
    `sge_notify_queue` etcd queue (`db`, `version`, `commit` - a whole commit
    or a `zip:<name>@<md5>` tag - `outcome` `finished` or `failed`, and the
    nodes with reasons), put there by the worker itself because `sge_history`
    is local and on-commit fires only for a synced table; the etcd bridge can
    send it on to Kafka or to a CI over HTTPS with its token in the secret
    store, delivery is at least once and the queue is memory only, so a
    receiver drops duplicates by version and outcome and keeps its own timeout
    - the rows stay the record; and the three-step contract for an outside CI:
    add the row before the app, wait on the message or poll `yt_info('E')` and
    the rows, then deploy, with only a backward-compatible change going before
    the app and the contract step as its own roll afterwards -
    yt-cluster/sge_worker.md §5 "Notifying" and "From an outside CI",
    corroborated for the queue's at-least-once memory-only nature by
    etcd/bridge.md.

13. **The schema gate while the schema is mixed**
    What the cluster's own consistency machinery does for the length of a
    roll: ytserv's schema gate holds a synced table whose columns differ
    between nodes out of row comparison and reports it through `yt_info('W')`,
    so a mixed window shows as one schema difference instead of N divergent
    rows, and it judges that difference by the same `C sg_migration` row sge
    applies `S` scripts under - the cluster applies and checks by one setting;
    a roll started from the leader runs the gate the other way round, with the
    nodes not yet migrated holding the table out of comparison until the roll
    is done - yt-cluster/sge_worker.md §2 "SchemaGuard options on a cluster"
    and §10 "Tested"; asserted in
    yt-cluster-lite/tests/topology/32_schema_change.sh S3, S5, S9, and connected
    back to Part 1 ch. 23's schema gate.

14. **Where the argument fails**
    Real concessions, each from a source that states it: the roll is **not**
    ordered against in-flight DML - sge_worker.md §10 says `rdbm.md` §3 is
    right that this is the real correctness problem and the current
    integration does not address it, and warns against rolling a change under
    heavy write load on the tables it touches; there is no HTTP way in, so
    starting a roll needs a database connection; no schema archives, deltas or
    promotion exist and the `mutate()` RPC was removed after a peer calling it
    crashed the node; nothing between a reviewed plan and the roll is tracked,
    so a database changed in between is simply rolled as any roll is (§12
    Design, decision 2); an all-at-once failure leaves an arbitrary mixed
    state by design; and a halted roll reaches no alert channel - alerts.md
    lists sge among the sources that do **not** reach `alert()`, with sge
    failures as item 4 of the order of work, so an operator who polls nothing
    learns of a halt only from the bridge.

15. **What follows**
    Hands off precisely: chapter 14 takes the same rows as a diagnostic
    surface - `yt_info('E')`'s `sge` line, the per-node `msg` vocabulary, the
    plan, snapshot and `pg_dump` comparisons across every node - and the
    retry-or-abandon procedure for a halted roll (sge_worker.md §§7, 8);
    chapter 15 is what a `rppd` function declares it needs of a schema;
    chapter 17 states what is verified by the nightly and what is not built,
    and §11's own framing closes the chapter: the worker is the pragmatic
    subset that rolls a compatible change across a running cluster safely, and
    `rdbm.md` remains the design for the part it does not solve.

## What no source provides

- No measured timing of a real roll anywhere: no per-node duration, no
  node-to-node handoff latency, no scaling by node count. The only numbers
  available are the nightly's own tolerances against pg_sleep scripts (an
  all-at-once spread under 12 s with a 6 s sleep; in-turn at least 9 s apart),
  which measure the mode, not the cost. A chapter that wants to say what a
  roll costs an operator has nothing to cite.
- The roll's state machine is drawn in no source. The msg transitions (yt:roll
  -> yt:pending -> yt:done, yt:failed -> halted on every node -> retried or
  abandoned) and who writes each row have to be derived from prose scattered
  over sge_worker.md §§5, 7, 8 before any figure can be placed.
- The intervals are scattered and nowhere collected: the 5 s row re-read, the
  30 s wait for an away node, the 30 s a zip sender may stall, the 60 s a node
  that cannot write its row keeps answering, the 15 s a leader takes to pick
  up a retry or close a halted row, the 10 s and 10 min looks at the CI role,
  the 10 min check limit. A table of them would be the most useful page in the
  chapter and no source has one.
- Nothing on a roll beside the cluster's other jobs. Only `a check during a
  roll is refused` is documented; what a roll does against a concurrent
  reshape or move job, a stage job copying a table, or an active recon repair
  is not stated anywhere.
- Several databases on one node: a roll is of the database the row was written
  in, and no source says how an operator sequences the same migration across
  several databases on the same cluster, or whether two rolls in two databases
  may run at once.
- No published transcript or operator log of a roll on a production-sized
  cluster. The end-to-end evidence is a docker fixture whose voter count the
  test takes from env.sh (a leader and four named followers at minimum); the
  chapter cannot say `on a seven-node cluster this looked like`.
- No observability beyond rows and logs: `91_otel.sh` exports no sge metric,
  and alerts.md places sge outside the alert sink, so there is no dashboard or
  alert surface for a roll to describe - only the gap.

## In the contract, in no source read

- `the leader expands`: no source says the leader expands anything. The roll
  is driven by the cluster worker on the **origin** - the node the row was
  written on, leader or not - and the leader enters only when that worker's
  node dies or after an election, taking over with itself as the origin
  (sge_worker.md §5 `A worker that dies`). The plan's thesis inverts who
  normally drives a roll.
- `the scheduler executes`: the word `scheduler` appears in neither
  sge_worker.md nor rdbm.md. What executes is the target node's own local
  worker calling `sge::migrate` inside ytserv on a thread of its own (§1).
  There is no scheduler component to publish a contract for.
- `one child row per node` as a fan-out written up front: not supported. Each
  node's local worker creates its **own** `yt:pending` row when it is told (§5
  `The move`); in turn, the rows therefore appear one at a time, and only
  `sge_all_at_once` tells every node together. A halt additionally writes a
  further row per node with source `halt`. The set of rows is grown by the
  nodes, not expanded by a coordinator.
- `sg_history`: not an identifier in any source. The table is `sge_history` -
  default `public.sge_history`, its name set by the `C sge_history` row, the
  same in every database. `sg_migration` is a different row (the cluster's
  SchemaGuard MigrationOptions). The plan entry should be corrected rather
  than quietly written around.
- `as the operator interface`, taken as the whole interface: the rows are the
  write side, but the read side an operator uses is `yt_info('E')`'s `sge`
  line, the `_check` tables and gRPC answers between nodes; and there is
  deliberately no HTTP way in (§10 `Not built`), so `the operator interface`
  is a database connection plus a queue message, which the chapter must say
  outright.

## On the sources

The one named source is yt-cluster/sge_worker.md (51.9 K, header status
`2026-11-04 - sge 2.3.0, ytserv 1.20`; the site copy under
vkrinitsyn.github.io has none). Its §5 runs lines 260-534, but roughly half of
that - `A CI's plan, review and roll` and the 90-line GitHub workflow - is
chapter 11's material, so §5's own share for this chapter is about 10 K of
source prose; I therefore also drew on §1 (the cluster-worker/local-worker
split, and `is not replication of DDL`), the `msg` table of §7 for the row
vocabulary only, §2 for the `C sg_migration` gate setting, and §§10-11 for the
concessions. Status tags available from the source: the worker, its trigger,
its gRPC calls and the archive transfer are **works** against
topology/38_sge_worker.sh; `yt_migrate()` as the planner is **dropped**;
`mutate()` is **removed** (ytserv 1.1.83); DML ordering, an HTTP entry point
and archives/deltas/promotion are **not built**. Second source, and the one
that carries most of the chapter's weight:
yt-cluster-lite/tests/topology/38_sge_worker.sh (979 lines, assertions W1-W27
listed in its header; W3-W10 and W14-W17 are this chapter's, W11-W13 are
chapter 10's and W18-W27 chapters 11 and 14's). It runs in the nightly and is
summarised at line 74 of yt-cluster-lite/tests/topology/README.md. Supporting:
yt-cluster-lite/tests/topology/32_schema_change.sh (header plus S3, S5, S9) for the
schema gate during the mixed window; yt-cluster/rdbm.md (8.9 K) for the design
the worker is a subset of; etcd/bridge.md for the queue's memory-only,
at-least-once character; yt-cluster/alerts.md (lines 34, 182, 201) for the
fact that sge failures do not reach the alert sink and are design work, not
shipped. Checked and found irrelevant: yt-cluster/migration.md (migrating an
existing database *into* the cluster, not rolling a schema change), and
yt/pillars.md (pillars 18 and 20 are schema management and declarative
adaptation; neither mentions rolling). Not verifiable from here: the gRPC
surface - sge_worker.md names the services `sge` and `sge_zip` in prose, and
the only checked-out cluster.proto in the tree (under a yt-cluster worktree)
contains no sge service, so wire-level naming must stay as the doc words it;
ytserv's `state/sge_worker.rs` and `state/schema.rs` are cited by the doc but
no source tree for them was found under M:/vk-home/git, so every code-level
claim is **derived from the doc**, not read. House style absorbed from
cap/p1/16-consistency-as-configuration.md (29.9 K, 13 content H2s plus the two
closers) and cap/p4/01-the-glue-moved-into-the-database.md (15.8 K), whose
`publish the subsystem's own contract first` discipline this skeleton follows;
the Russian closers are the edition's standard `Где довод не работает` and
`Что дальше`, and `ворота по схеме` is the Russian edition's existing
rendering of `schema gate` (ru/p1/23). The Russian chapter title already in
the tree is `Раскатка по кластеру`, so `раскатка` is the term used throughout
the Russian titles above.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Раскатка начинается с одной строки, и подойдёт любой узел
2. Два рабочих процесса: один следит за кластером, другой запускает sge
3. Первым применяет узел-источник, последним - лидер
4. По одной строке на узел, и чужих строк узел не читает
5. Последовательно, а не параллельно - намеренно
6. Недоступный узел ждут тридцать секунд, а возвращаются к нему позже
7. Сбой останавливает раскатку, и об остановке написано на каждом узле
8. Умер рабочий процесс - раскатку перехватывает лидер
9. Что не даёт скрипту примениться дважды - и единственный случай, когда он
   выполняется снова
10. «Все сразу» сокращает окно смешанной схемы, но не убирает его
11. За что строке раскатки отказывают
12. Одно сообщение в конце, и как его ждёт внешний CI
13. Ворота по схеме, пока схема смешанная
14. Где довод не работает
15. Что дальше
