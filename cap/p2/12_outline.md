---
published: false
---

# 2.12 Why schema is the hard part of high availability - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 24 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **A rolling migration means the cluster serves two schemas at once**
   Settles the part's premise in its strongest form: while node 3 of 6
   migrates, three nodes have the new schema, three the old, and application
   traffic is served by both; there is no window in which this is untrue and
   shortening it does not make it safe - yt-cluster/sge_worker.md §0 ("The one
   rule") and the opening of §6.

2. **DDL does not travel on the replication path, and must not**
   Settles why Part 1's write path cannot be borrowed: replication carries row
   changes between nodes that already agree on a schema, and a DDL statement
   pushed down that path arrives as data, not as structure - so a migration is
   a second distributed protocol rather than a cluster write.
   yt-cluster/sge_worker.md §1 ("Is not"), restated in the header of
   yt-cluster-lite/tests/topology/32_schema_change.sh.

3. **A roll is a row, a worker, and one ordinary sge run per node**
   Settles the shape of the answer in one page, so the rest of the chapter can
   argue about consequences: a yt:roll row in sge_history wakes the origin's
   ytserv, the cluster worker chooses the next node over gRPC, followers go
   before the leader, serially, and each node applies to its own database with
   an ordinary sge run keeping only its own history rows; scripts travel as a
   zip or folder carried from the origin, or as one git commit cloned per node
   - yt-cluster/sge_worker.md §1 and §5. Mechanism detail is ch13's.

4. **Backward compatible is a statement about reading; replication is
   stricter**
   Settles the fact that makes a cluster different from a single database: a
   member never drops a column it does not have (decided 2026-10-12), so once
   a node has the new column a write there names a column the unmigrated
   members lack, they refuse it, and the write fails (party short / no
   response from any nodes); writes originated on not-yet-migrated nodes
   commit and replicate fine, a failed write leaves nothing behind on any
   node, and nothing fails once every node has the change -
   yt-cluster/sge_worker.md §6 "Writes to the changing table, while it rolls",
   asserted as S2 in yt-cluster-lite/tests/topology/32_schema_change.sh.

5. **Two categories are safe; the third breaks both halves of the cluster**
   Settles the classification every rolled migration must fall into: (1)
   backward compatible - a nullable column, a new table, index or view, a
   widened type, an optional function parameter; (2) schema-adaptive code,
   deployed before the migration and never with it; anything else - dropping a
   column still read, renaming in place, NOT NULL without a default, narrowing
   a type or tightening a constraint, changing a function signature - breaks
   the nodes that have not migrated and equally the ones that have -
   yt-cluster/sge_worker.md §6 and "What breaks".

6. **The tool cannot classify your migration, because the question is about
   code**
   Settles where the obligation sits: whether a column is still read is a fact
   about application code, not about the database, so sge cannot detect an
   unsafe change and the classification has to be stated by a human or an
   agent before the roll starts - yt-cluster/sge_worker.md §6 ("sge cannot
   detect this for you"), §9 invariant 4 and its reporting rule, and §12 gap
   7, which records that the review path has no classification step either.

7. **Expand and contract is three rolls, and a rename is never a rename**
   Settles the standard way out and the one rule it carries: add alongside,
   deploy code that writes both and reads new-with-fallback then backfill,
   drop the old column once nothing reads it - and the contract step is always
   an explicit V…sql script, never a YAML schema, because SchemaGuard YAML
   only adds and amends and the schema gate holds a column one node still has
   out of comparison until the drop has rolled everywhere -
   yt-cluster/sge_worker.md §6 "Expand / contract". The long version is ch12.

8. **A table whose nodes disagree is held out of comparison, and that is the
   consistency you lose**
   Settles the thesis in the only form the sources support: the shipped S0
   schema gate compares columns and the primary key before any checksum, so a
   column skew reports as one schema difference instead of N divergent rows;
   the verdict is three-valued - Clear, Covered (every differing column
   already in ignore_col), Differs - with Unknown explicitly not a block,
   because a gate failing closed would stop recon cluster-wide on every leader
   restart; yt_info('W') names the table, the differing column and a usable
   ignore_col suggestion; while the gate holds a table, recon neither compares
   nor repairs its rows, converging the schema clears the gate on its own, and
   writes are not refused by it - yt-cluster/rdbm.md §2,
   yt-cluster/topology-todo.md §1.4 and its S0 row,
   yt-cluster-lite/tests/topology/86_schema_block.sh assertions 1-5,
   32_schema_change.sh S3/S5, and cap/p1/23 where the gate was first named.

9. **The one problem a cluster has that a single database does not: ordering
   against writes**
   Settles what the hard part actually is and that it is not solved: a
   migration landing on the wrong side of a subterm does not corrupt rows, it
   corrupts their meaning, on some nodes and not others; the cluster has
   exactly one total order and a schema change belongs in it rather than in a
   side channel; the current integration does not address this, and the
   operating instruction is not to roll a schema change under heavy write load
   on the tables the migration touches - yt-cluster/rdbm.md §3 and
   yt-cluster/sge_worker.md §10. Status: not built.

10. **Pillar 19 promises more than is wired, and this is where that is said**
    Settles a contradiction between the product claim and the subsystem's own
    doc: pillar 19 says each migration is ordered against ordinary writes on
    every node of the cluster, while sge_worker.md §10 and §11 say that is
    precisely the part the worker does not do and the part rdbm.md exists to
    solve - vkrinitsyn.github.io/yt/pillars.md p19 against
    yt-cluster/sge_worker.md §§10-11. Marketing claim versus stated status,
    resolved in favour of the doc.

11. **Starting a roll takes a database connection, and the history is the only
    record**
    Settles the operating surface and its scoping: there is no HTTP way in, a
    yt:roll row is the whole interface, each node's sge_history holds that
    node's part only and no node sees another's rows or needs another's
    credentials, target scopes history per database and environment so
    promotion is already in the data model, and checksum is what makes a
    version immutable - yt-cluster/sge_worker.md §§1, 5, 7, 10 and
    yt-cluster/rdbm.md §1.

12. **What the nightly actually proves**
    Settles the evidence line for the part: 38_sge_worker.sh rolls end to end
    with the origin killed and the leader taking over, nodes killed, paused,
    cut off and two down together, writes going on beside it, scripts from a
    zip, a folder or one git commit; 32_schema_change.sh rolls a change under
    writes and compares every node's columns, types, nullability, defaults,
    positions, constraints and named indexes before and after, then an index,
    a NOT NULL column with a default and the contract step; 86_schema_block.sh
    covers the gate's five assertions - yt-cluster-lite/tests/topology/README.md
    rows for 32, 38 and 86, the three scripts themselves, and
    yt-cluster/sge_worker.md §10 "Tested". Status: tested, in the nightly.

13. **Where the argument fails**
    Concedes, from the sources: ytserv shells out to psql and git on every
    node, which rdbm.md §2 says it must not do, and the local worker needs a
    thread of its own because that call blocks; the cross-node snapshot
    compare sees only column names, types and the primary key, so NOT NULL,
    foreign keys, unique and check constraints, indexes, triggers, functions,
    views, sequences, grants and policies are where a hand-made change hides;
    a plan is not tied to the roll that follows it, and a branch that moved in
    between rolls scripts nobody reviewed; sge_all_at_once deliberately widens
    the mixed window; two rolls started in the same moment are the operator's
    to avoid; and nothing undoes an applied version - sge has transactional
    rollback inside a script, not a down migration - yt-cluster/sge_worker.md
    §§2, 5 "All at once", 10, 12 gaps 1-3 and 6, yt-cluster/rdbm.md §§2, 6,
    sge/README.md "Key features".

14. **What follows**
    Hands the reader forward: ch02-03 the kept standard and the three script
    types, ch05 what the generator refuses to do, ch12 §6 at full length, ch13
    sg_history as the operator interface, ch14 checking state and recovering a
    halted roll, ch15 how rppd functions declare the schema they need, ch17
    what is verified and what is not wired - cap/PLAN.md §4 Part 2 chapter
    table.

## What no source provides

- No timing anywhere: no source states how long a roll takes on a real
  cluster, so the chapter cannot say how long the mixed window actually is for
  a 6-node cluster, nor how it scales with node count.
- No rates or counts for the failing writes of the mixed window.
  32_schema_change.sh asserts the behaviour (a failed write leaves nothing
  behind, nothing fails after) but publishes no numbers, and there is no run
  log with pass counts for the topology suite of the kind Part 1 ch25 had (231
  tests, nine defects).
- No cluster-supported way to quiesce writes to one table for the length of a
  roll. sge_worker.md §6 tells the application to pause writes or retry; no
  feature in any source does it, and the chapter has to say the operator owns
  that.
- No undo path. Nothing in sge or the worker reverses an applied version
  (sge/README.md offers transactional rollback inside a script only), so the
  chapter cannot tell a reader what to do after a bad but successful roll
  except issue a new forward version.
- No industry background in the sources. The opening comparison a working
  engineer expects - Flyway and Liquibase, gh-ost and pt-online-schema-change,
  PostgreSQL's ALTER TABLE lock levels and what an online DDL actually costs
  on a single primary - must come from standards knowledge and be labelled as
  such; the plan anticipates this for Parts 3-5.
- Nothing on non-table objects in the mixed window. Views, triggers, sequences
  and rppd functions are named only as things the snapshot compare does not
  see; no source says how a function or view deploy is ordered against a roll
  (ch15's rppd/README.md covers what a function requires, not the ordering).
- No worked example for this chapter. cap/ex/ holds p1 only, and sge/examples'
  16 directories are all single-database (baseline, createdb, dryrun, env,
  etl, logdb, s1etl, s2etl, s3etl, schemas, simple, sp, sql-and-yaml, tag,
  url, versions) - none rolls anything across a cluster, so step 3 must derive
  this chapter's examples from the three topology scripts.
- No statement of how the gate judges a type widening versus a rename at the
  recon layer beyond one line of assertion S9 in 32_schema_change.sh ("the
  gate judging a widened column by SchemaGuard's rules, defaults and
  sg_migration=with_size_cut"); the rule behind it is not written down in
  prose anywhere I found.

## In the contract, in no source read

- The thesis's phrase "has no consistency to defend" is stronger than the
  sources. What the shipped system does when nodes disagree about a column is
  suspend comparison and repair for that table (86_schema_block.sh,
  32_schema_change.sh S5); it does not refuse writes to it - S5 explicitly
  asserts no row ends up blocked for writes. The chapter can settle "the
  consistency check stops", not "consistency is gone", unless the author
  states the wider claim as his position.
- "Each migration is ordered against ordinary writes on every node"
  (yt/pillars.md pillar 19) is not supported by any source and is denied by
  sge_worker.md §10. It is a Design goal in rdbm.md §3, not a built property.
- The plan's part-level framing that a schema change "has to be ordered
  against ordinary writes on every node" (cap/p2/00-part.md) is likewise
  Design. The sources support the opposite operating instruction: do not roll
  under heavy write load on the tables touched.
- Any claim that the cluster's consensus or total order covers schema.
  sge_worker.md §1 and §11 and rdbm.md §3 all say a roll is a delayed sync
  over gRPC outside the WAL; the WAL-ordered migration is unimplemented
  analysis dated 2026-09-19.
- Content addressing, archives, deltas and dev-to-prod promotion as working
  features: rdbm.md §§4-5 design them and §6 lists them as gaps; mutate() was
  declared, was todo!() (a peer calling it crashed the node) and is removed
  (ytserv 1.1.83); config module 'W' is reserved with no row schema. All of
  this is "not built" and belongs to ch17 as status rather than to ch01 as
  mechanism.

## On the sources

The plan names only sge_worker.md §0 and §6 for this chapter. I read the whole
file (yt-cluster/sge_worker.md, 51,918 bytes: §0 the one rule, §1 what the
integration is and is not, §2 config and the psql dependency, §5 rolling, §6
backward compatibility, §7 checking state, §9 the agent invariants, §10 not
built and tested, §11 relationship to rdbm.md, §12's gap table) because §0 and
§6 alone are about 4 KB of prose and would support a 10 K chapter at most,
while the part's opening chapter has to publish the subsystem's real contract
the way cap/p4/01 does. Added, all inside the corpus the plan assigns to Part
4 ("everything else -> yt-cluster/"): yt-cluster/rdbm.md (8,856 bytes, headed
"Analysis only - nothing here is implemented", written 2026-09-19 - the source
for the DML-ordering argument and for every not-built item);
yt-cluster/topology-todo.md §1.4 and its S0 row (the schema gate is shipped,
state/schema.rs); yt-cluster-lite/tests/topology/32_schema_change.sh (its header is
the clearest written statement of the mixed-window write rule, with assertions
S1-S6 and S9), 86_schema_block.sh (the gate's three-valued verdict, Unknown
never blocks, five assertions) and yt-cluster-lite/tests/topology/README.md rows
for 32, 38 and 86; vkrinitsyn.github.io/yt/pillars.md pillars 18-20 for the
claim side; sge/README.md head for what sge is and for the rollback limit.
Read for continuity, not cited as evidence:
cap/p1/07-the-schema-is-not-a-suggestion.md (which this chapter extends from a
single node to a cluster, and whose "What follows" does not reach schema
deployment), cap/p1/23-divergence-and-how-a-copy-is-repaired.md (where the
gate first appears), cap/p4/01-the-glue-moved-into-the-database.md (the
pattern for publishing a contract rather than inheriting Part 1's),
cap/p2/00-part.md, cap/p1/16 for section shape. yt-cluster/migration.md was
read and is not this chapter's: it is migrating a running PostgreSQL into the
cluster, a different subject. Version skew to date-stamp when writing:
sge_worker.md's status header says sge 2.3.0 / ytserv 1.20 as of 2026-11-04,
while sge/README.md already documents 2.4.0 (sge-sqlite, sge-mysql, library
without default features) - so the integration doc and the tool doc are not on
the same release. One more thing the chapter should carry from the status
header: the yt_migrate() planner and sge-as-a-driver-over-psql were dropped in
favour of the worker, and the licence key, activation and expiry were removed,
so older text about either is stale. No named source was missing; everything
in the plan's source table for Part 2 exists where it says.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Накатываемая миграция означает, что кластер работает сразу на двух схемах
2. DDL не идёт по пути репликации - и не должен
3. Накат - это строка в таблице, воркер и обычный прогон sge на каждом узле
4. Обратная совместимость - про чтение; репликация строже
5. Две категории безопасны, третья ломает обе половины кластера
6. Инструмент не может классифицировать вашу миграцию: вопрос - про код
   приложения
7. Expand/contract - это три наката, а переименование - никогда не
   переименование
8. Таблицу, о форме которой узлы не договорились, исключают из сверки - вот
   какая согласованность теряется
9. Единственная задача, которой нет у одиночной базы: упорядочить миграцию
   относительно записей
10. Девятнадцатый пункт обещает больше, чем собрано, и сказать об этом нужно
    здесь
11. Накат начинается с подключения к базе, а история - единственная запись о
    том, что где применено
12. Что действительно доказывает ночной прогон
13. В чём аргумент не выдерживает
14. Что дальше
