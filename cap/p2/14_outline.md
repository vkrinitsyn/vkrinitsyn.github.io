---
published: false
---

# 2.14 Checking state, and recovering a halted roll - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **A node answers for itself, and for nothing else**
   Unchanged. There is no cluster-wide view of a roll: `sge_history` is local
   to each node, a node reads only rows naming itself, `sge info` answers for
   one node, and the cluster picture exists either over gRPC or as a
   comparison - so "checking state" is N per-node answers put side by side,
   never one status query. `yt-cluster/sge_worker.md` §7 opening and §5; the
   inventory of what an operator may look at is collected in
   `cap/p2/00_rollout.md` §What is shipped today (shipped).

2. **What a roll's row says, and what to do with a row that says nothing**
   Unchanged. The six `msg` values as the operator's whole vocabulary, the
   four states of `yt_info('E')`'s `sge` row, and the timing rules that decide
   whether a quiet row is work in progress or wreckage: a `yt:pending` row
   with no run is abandoned and a leader takes it up, a roll has no deadline,
   and `pg_terminate_backend` on `application_name = 'sge-roll'` is the only
   way to end a script that never returns. `yt-cluster/sge_worker.md` §7; the
   idle state asserted in `yt-cluster-lite/tests/topology/38_sge_worker.sh` W19e
   (shipped, tested).

3. **The check row: a read that applies nothing**
   Unchanged. The three `insert ... values ('check', 'Y', <version>, 'yt:plan'
   | 'yt:snapshot' | 'yt:dump') returning id` forms, the two tables the answer
   lands in, and the row ending `yt:same` or `yt:differs <nodes>; no answer:
   <nodes>; failed: <node> <why>` - with the proof that it applies nothing: no
   node grows a row of its own and `ok` stays false.
   `yt-cluster/sge_worker.md` §7 §Comparing every node; `38_sge_worker.sh`
   W18, W18d, W18e (shipped, tested).

4. **Three depths, and what each one cannot see**
   Unchanged, and still this chapter's by `cap/p2/00_outline.md`'s ruling
   (2.08 owns the snapshot's catalog limit, 2.14 the three depths): a plan
   compares what a roll would do to this node's database; a snapshot compares
   tables, columns, defaults, keys and owners only; a dump is `pg_dump
   --schema-only --no-subscriptions`, so an index, constraint, trigger,
   function, view, grant or policy made on one node alone finally shows.
   `yt-cluster/sge_worker.md` §7 and §12 gap 3; `sge/README.md` §Schema
   snapshot restriction notice; `38_sge_worker.sh` W19c-d, W20, W25c, W25e-i
   (shipped, tested).

5. **What is deliberately not compared, and the false alarm that settled it**
   Merge of the baseline's sections 5 and 6 - the list and its reason are one
   argument: out go the plan's DML row counts, its host-naming title and
   source folder, the cluster's own tables, pg_dump's comments and session
   `SET` lines and the random `\restrict` key, ytserv's own functions and
   grants, and every option whose name says it holds a secret (kept `'***'`,
   so never compared) - because sge's plan counts rows "in the database as it
   is now" and under writes every node read as `yt:differs` with identical
   statements, while comparing statements alone would have let a node where a
   versioned script does something else read as the same.
   `yt-cluster/sge_worker.md` §7, §12 gap 4 and design 3 and design 6;
   `38_sge_worker.sh` W24, W24b, W24d, W25c, W25d, W18c (shipped, tested;
   stated as a settled rule, never as §12's deliberation, per PLAN.md R4).

6. **The groups are what a reviewer reads**
   Unchanged (baseline 7). `<history>_check_groups`: one row per distinct md5,
   the nodes that have it, which one is the reference, one text, and `texts`
   for the case where one group holds per-node variants; the diff between
   groups is the reader's `diff -u`, which is why seven nodes and two plans is
   two texts to read rather than seven. `yt-cluster/sge_worker.md` §7 and §12
   gap 5 / design 5; `38_sge_worker.sh` W24c, W25g, W25h (shipped, tested).

7. **No answer is never the same**
   Unchanged (baseline 8). Silence is a result with its own name: no answer
   within 30 seconds is `no answer`, never `same`; a check that hangs ends
   failed after 10 minutes; a check during a roll, a halt or a pending node is
   refused outright with `refused` on record, because the nodes differ by
   design then; and a roll asked for during a check waits for it.
   `yt-cluster/sge_worker.md` §7; `38_sge_worker.sh` W21, W21b, W22, W22a
   (shipped, tested).

8. **A check stops nothing, and the node it names is a question, not an
   exception**
   Baseline 9, with the half-answer the new material supplies: `yt:differs`
   does not hold back a later `yt:roll`, the texts live on the node the row
   was written on, only the last 20 checks are kept, and the `yt:` rows are
   not versions - and when a check does name a node, the author's own answer
   is organisational before it is technical, "why did an unaccounted-for table
   appear?", not a mechanism for recording an accepted difference.
   `yt-cluster/sge_worker.md` §7 and §5 §A CI's plan, review and roll;
   `38_sge_worker.sh` W19f, W19g (shipped, tested);
   `cap/p4old/06-migrating-from-flyway-and-liquibase.md` §Сравнение с
   процессом деплоя (asserted - and it narrows the gap rather than closing it:
   no source gives a way to record an accepted exception).

9. **Why a roll halts: a lock, a constraint, a uniqueness violation**
   NEW, and the practice layer the recovery sections had none of: the author's
   own three causes of a halted database deploy, against what the code
   actually bounds - `with_ddl_retry` wraps each declared-table DDL in a DO
   block with `lock_timeout = '1000ms'`, 100 attempts, catching
   `lock_not_available` alone and raising "Failed to perform DDL" otherwise,
   settable on a cluster through the `C sg_migration` row but off by default
   and only for `S` files, so a `V` or `P` script run through psql gets
   nothing; the 10 s lock wait and 60 s statement timeout belong to the plan's
   READ ONLY read and the cluster dump, not to a roll, which has no deadline
   at all. `cap/p4old/04-from-pet-project-to-production.md` §Фаза 1 - Деплой
   базы (asserted, pre-cluster); `schema_guard/src/table.rs` RPT1/RPT2 and
   `append`, `sge/src/dbm_digest.rs:610`, `yt-cluster/sge_worker.md`
   §SchemaGuard options on a cluster and §7 (shipped). The one cause a named
   test exercises is none of the three: `38_sge_worker.sh` W4 halts a roll on
   a table that already exists on one node.

10. **The halt is a lock: what it blocks, and the two ways out**
    Merge of the baseline's 10 and 11, one argument and its exits: the failing
    node's row says why, every other row says `yt:failed halted <node>:
    <reason>`, a roll of another version is refused and the block survives the
    failed node going down - then either retry, by setting that node's row
    back to `yt:pending`, `ok = false`, which a leader takes up within 15
    seconds and which closes the `halted` rows as `yt:done`, or abandon on
    every node holding rows of that version and start a later one, deleting
    them being no abandon; plus the lost-message case, where a leader turns a
    stale `halted` row done within 15 seconds once every node's own row says
    done. `yt-cluster/sge_worker.md` §8 and §5 §A failure and §7;
    `38_sge_worker.sh` W4, W4b, W4d-h, W15, W15b, W16, W16c, W17, W27h-j
    (shipped, tested).

11. **Two edits on the ledger: the one the author endorses, and the one that
    is never made**
    Baseline 12 grown to both edges, which is the article's chief gain: the
    endorsed edit is clearing a repeatable's recorded checksum so it
    re-deploys and the previous function body goes back - which the code bears
    out, since `deploy` returns early only on an equal checksum and a
    differing one re-runs every type except `V` and `P`, those being refused
    with `checksum=true` and passed over without it, so clearing a `V`'s
    checksum achieves nothing and only deleting its row would, which is the
    forbidden edit; against the forbidden ones, a false `yt:done`, a
    `yt:failed` cleared to unblock a deploy, with deletion reserved for a node
    rebuilt from scratch; and neither edit has a command behind it, since
    sge's six subcommands (`migrate`, `prepare`, `plan`, `snapshot`, `info`,
    `diff`) touch the history as a ledger and not as an interface, so both are
    hand-written SQL against the same table the cluster starts rolls from.
    `cap/p4old/03-developing-and-deploying-code-in-the-database.md` §Но
    все-же: ролбак-лайк and its margin note (asserted); `sge/src/dbm_log.rs`
    `deploy` and the unit test
    `a_changed_version_script_is_refused_only_with_checksum_on`,
    `sge/src/main.rs` `act`, `sge/src/i18n/en_clc.yaml` (shipped, tested);
    `yt-cluster/sge_worker.md` §8 closing, §9 invariants 1-3 and §Reporting
    honestly. Two limits stated with it: the edit puts a file back, not a body
    - nothing records which function body a node runs - and an `S` schema
    changed in place without a version bump leaves nothing addressable to go
    back to.

12. **The fix is a forward script, rehearsed on a restored copy**
    NEW, and the owner `cap/p2/00_outline.md` records as missing ("No undo
    path ... no chapter takes that question, not even 2.14"): after a roll
    that applied and was wrong the answer is a new forward script, never a
    reversal - because the application deployed after the schema needs the new
    column, so reversing breaks it rather than slowing it; because rows
    written since the roll are destroyed by the reverse script; because a
    hand-run reversal can mistype the version boundary and drop tables holding
    data; and because an UNDO is itself a forward script to a state the
    developer only believes preceded the change, written and then never used
    on production - with dump, restore, obfuscate, propagate to a near-prod
    copy, sampled down for dev and local, plus a stress test and statistics
    compared, as what replaces it, and with the uniqueness halt repaired by
    hand once but preferably by a data-fix script written against that copy so
    the next environment does not hit it.
    `cap/p4old/06-migrating-from-flyway-and-liquibase.md` §Сравнение с
    процессом деплоя and §Имхо; `cap/p4old/03-...md` §Пару слов о Rollback;
    `cap/p4old/04-...md` §Фаза 1 (all asserted design position and worked
    single-database practice). It also fixes this chapter's boundary: a deploy
    refused because the object already existed - which is W4's own worked
    halt, recovered by dropping the blocking table and setting the row back -
    and a deploy interrupted mid-run have nothing to reverse, and are the
    halted-roll subject; the completed-but-wrong roll is the case the chapter
    would otherwise drop. Nothing in `sge` or the worker reverses an applied
    version (`yt-cluster/sge_worker.md` §10).

13. **Two signals, not one: the live gate against the check you ask for**
    Unchanged (baseline 13), and this chapter's alone by
    `cap/p2/00_outline.md`'s ruling against five claimants: `yt_info('W')` and
    `state/schema.rs` are continuous and narrow - the columns of synced
    tables, agreed before any checksum, a column one node still has held out
    of comparison until a contract has rolled everywhere - while the check
    rows are on demand, whole-schema, read-only and stop nothing; with the
    defect worth stating, `W` emitting invalid JSON since the gate was built
    because three fields were spliced into JSON hunks with a bare `%s`, fixed
    with an RFC 8259 escaper. `yt-cluster/topology-todo.md` §1.4;
    `yt-cluster/sge_worker.md` §12 and §6 §Expand / contract;
    `yt-cluster/df-todo.md` §Found while verifying (shipped; the fix needs a
    rebuilt `.so`).

14. **Where the argument fails**
    The baseline's concessions - equality of normalised text is not equality
    of schema in either direction, the reference group is whatever most nodes
    hold, the evidence is twenty checks deep on one node, a check holds
    nothing back, a dump needs a `pg_dump` of the server's major or newer and
    gives up on a lock in 10 s, and none of this orders a migration against
    in-flight DML - plus four the new material forces: the halt taxonomy is
    one pre-cluster article of the author's own, two of whose three causes
    appear in no test and no sample row; the lock remedy it gives targets the
    blocking backend or restarts the application, where the only kill the
    cluster documents ends the roll itself and a node's application is its
    membership; `with_ddl_retry` is off by default and covers declared tables
    only; and the endorsed edit restores a file, not an installed body, so a
    node whose function was hand-patched reads as matching at every depth but
    `pg_dump`. `yt-cluster/sge_worker.md` §7, §10, §11; `cap/p4old/04-...md`;
    `cap/p2/00_rollout.md` §What is shipped today.

15. **What follows**
    Chapter 15 takes the same history table to what a server function requires
    of a schema; chapter 16 asks what any of this means where `pg_dump` does
    not exist; chapter 17 collects what is verified against what is not wired
    - and three questions leave this chapter rather than stay in it:
    restricting a rollout, and node-and-version compatibility with the shipped
    `sge diff` verdict and the change request's forced and refused routes,
    belong to the two reserved chapters, and whether a `V` script interrupted
    partway (re-executed from the first line of the file, with its earlier
    statements committed) is this chapter's case or theirs is
    `cap/p2/00_rollout.md` ruling 4, unanswered. Mapping from `cap/PLAN.md` §4
    Part 2 rows 15-17 and its 2026-11-30 note; `sge/src/i18n/en_clc.yaml`
    §diff; `cap/p2/00_rollout.md` §Rulings the reserved chapters need.

## What no source provides

- No measured cost anywhere, unchanged: nothing says how long a `yt:plan`,
  `yt:snapshot` or `yt:dump` takes, how large the kept texts are, or what an
  N-node check costs. The only figures are the limits themselves (30 s no
  answer, 10 min check ceiling, 15 s leader pickup, 60 s for a node that
  cannot write its row, 10 s lock wait, 100 DDL retries at 1 s). No R3
  measurement table is possible, and the articles supply none - a screenshot
  in an article is not a benchmark.
- No transcript. The vocabulary and the SQL exist; the only real failure
  strings in any source are the test's `already exists` and `does not exist`.
  `cap/ex/p4/14-*/` does not exist yet (step 3).
- Two of the three halt causes are named and nothing more: a constraint
  violation and a uniqueness violation against existing rows appear in no
  test, no error code, no sample row and no worker document - only in
  `cap/p4old/04-...md`. The chapter can state the taxonomy as the author's own
  position and must not present it as the cluster's observed failure modes.
- The lock remedies are single-database practice carried onto a cluster
  without a source: nothing says what restarting ytserv does to a roll in
  flight, how an operator finds the blocking backend on a node, or whether the
  article's "one process dies, not the application" survives when the
  application is a cluster member.
- No source records a rehearsal ever run: dump - restore - obfuscate -
  propagate, the stress test and the statistics compared exist as the author's
  practice, and no script in `sge` or `yt-cluster` performs any of it.
  `cap/p2/00_rollout.md` also lists the same rehearsal as possible material
  for the reserved restriction chapter, so ownership of it needs a ruling.
- The endorsed checksum edit is tested only as single-database behaviour
  (`sge/src/dbm_log.rs` unit test), never as a cluster-wide repeatable
  re-deploy putting a previous body back node by node; and nothing anywhere
  records which function body a node is actually running, so the edit cannot
  be verified from the ledger it is made in.
- Still no policy for a legitimate difference. Article 06 narrows it - the
  author's answer is organisational, ask why an unaccounted-for object exists
  - but no source gives a mechanism for recording an accepted per-node
  exception, which is what the reader at that moment needs.
- Retention against CI frequency is unanalysed: 20 checks kept, a CI that may
  check on every merge to `db/**`, and no source on how fast that window
  closes or what to export first. Any arithmetic would be inference.
- The majority rule's failure mode is stated nowhere: the reference is what
  most nodes hold, the origin on a tie, and no source discusses a drift that
  reached a majority. Derived, and belongs in VERIFY.md.
- Nothing on the non-PostgreSQL case: `pg_dump` is PostgreSQL-only, and what
  "compared across every node" means on a MySQL or SQLite leaf (chapter 16)
  has no source.
- No field evidence of a recovery. Every recovery claim rests on
  `38_sge_worker.sh` and the procedure in §8; the status is tested, never
  measured or operated.
- Russian wording is now half-settled rather than absent: the articles fix
  «блокировка», «констрейнт», «уникальность», «ролбак-лайк» and «пере-деплой»
  in the author's own voice, but the `yt:` row vocabulary, «раскатка» and
  «группа проверки» are still editorial - PLAN.md §2 R8 fixes the status-tag
  and topology sets and says nothing about these.

## In the contract, in no source read

- "Checking state" still cannot be delivered as a status view. No source
  describes a single query, pane or endpoint reporting a roll's state across
  the cluster, and §10 records no HTTP way in; the honest shape is "here is
  how a node answers, and here is how you make the answers comparable".
- Chapter 13's plan wording must not be inherited: the table is `sge_history`,
  not `sg_history`, and no source describes a leader expanding a request into
  child rows or a scheduler executing them. PLAN.md row 13 still needs
  correcting, and the 2026-11-30 note makes row 13 provisional in any case.
- No source supports a claim that a comparison proves the nodes agree -
  secrets masked to `'***'` and never compared, a snapshot that sees no index,
  constraint or NOT NULL, a plan digest that drops zero-count lines. Only the
  absence of a difference these three instruments can see.
- Nothing supports treating `yt:differs` as a gate: the sources are explicit
  that it stops nothing, and no option, setting or practice makes a difference
  block a later roll.
- The nightly claim comes from `sge_worker.md` §Tested, not from a result
  file: the status is "covered by a named public check", not "observed passing
  in the nightly", unless the author confirms.
- The summary this pass was given says sge has five subcommands; the code has
  six. `sge/src/main.rs` `act` dispatches `migrate`, `prepare`, `plan`,
  `snapshot`, `info` and `diff`, and `diff` is a shipped command documented in
  `src/i18n/en_clc.yaml` that compares two snapshots and returns a
  backward-compatible verdict. The chapter must print six, and must not claim
  `diff` - it is the reserved compatibility chapter's.
- Article 06 does not supply a policy for a legitimate per-node difference, as
  the brief for this pass claimed. Its subject is reversal after a successful
  deploy; its only bearing on a named difference is the organisational
  question. Nothing supports printing a policy for an accepted exception.
- "Restart the application to release the lock" must not be printed as cluster
  guidance. On a cluster the application is ytserv, and no source says a
  restart releases a migration's lock or what it does to a roll in flight.
- Pushback / downpropagation of production data to test and dev with cleaning
  and obfuscation is the author's practice, not a capability: no command,
  script or setting in `sge` or `yt-cluster` does it, so it is asserted and
  never shipped.

## On the sources

The three articles were read in full and two of the three claimed gains are
real: `04-from-pet-project-to-production.md` §Фаза 1 supplies the halt
taxonomy the chapter had only as SQL state (lock, constraint, uniqueness) with
its operator actions, which I grounded against `schema_guard/src/table.rs`
(`with_ddl_retry` = 100 DO-block attempts at `lock_timeout='1000ms'`,
cluster-settable in the `C sg_migration` row, off by default, declared tables
only) and `sge/src/dbm_digest.rs:610`, and
`06-migrating-from-flyway-and-liquibase.md` gives the chapter the part-level
undo gap - forward script, rehearsed on a restored obfuscated copy, never a
reversal - plus the boundary that an already-existing object and an
interrupted run have nothing to reverse, which turns out to be exactly
`38_sge_worker.sh` W4's own worked halt;
`03-developing-and-deploying-code-in-the-database.md` gives the sanctioned
ledger edit, and `sge/src/dbm_log.rs` `deploy` confirms it precisely,
including the asymmetry the article does not state (a differing checksum
re-runs every type but `V` and `P`, so clearing a `V`'s checksum does nothing
and only deleting its row would - the forbidden edit). I refused three things:
the claim that article 06 supplies a policy for a legitimate per-node
difference, which it does not (it gives an organisational question, and the
gap stays open); the brief's \"five subcommands\", since `sge diff` is shipped
and makes six, and `diff` itself is handed to the reserved compatibility
chapter along with restricting a rollout and `cap/p2/00_rollout.md`'s
unanswered ruling 4 on a `V` script interrupted partway; and the article's
\"restart the application\" lock remedy as cluster guidance, which is kept as
pre-cluster asserted practice beside the opposite kill the worker actually
documents. Net effect: 15 sections still, two merges (the not-compared list
with the row-count false alarm; the halt's block with its two exits) paying
for two new sections and one enlarged, and the projection rises from 24 K to
27 K on practice-layer prose that is `asserted` throughout - no article claim
entered as measurement, and the old product name does not appear.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Узел отвечает только за себя
2. Что говорит строка раскатки - и что делать со строкой, которая молчит
3. Строка проверки: чтение, которое ничего не применяет
4. Три глубины сравнения, и что каждая не видит
5. Что не сравнивается намеренно, и ложная тревога, которая это решила
6. Группы - это то, что читает проверяющий
7. «Нет ответа» - это не «одинаково»
8. Проверка ничего не останавливает, а названный узел - это вопрос, а не
   исключение
9. Почему раскатка встаёт: блокировка, констрейнт, нарушение уникальности
10. Остановка - это замок: что она держит и два выхода из неё
11. Две правки журнала: та, которую автор разрешает, и та, которую нельзя
    никогда
12. Исправление - это новый скрипт вперёд, обкатанный на восстановленной копии
13. Два сигнала, а не один: живой schema gate и проверка по запросу
14. Где довод не работает
15. Что дальше
