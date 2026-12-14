---
published: false
---

# 4.15 Hybrid clusters: PostgreSQL, MySQL, SQLite - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **The engine boundary is the commit, not the dialect**
   Settles what actually changes when a non-PostgreSQL engine joins: on a full
   node the C extension's transaction callback asks its ytserv to prepare,
   commit or roll back, so the cluster can refuse a commit; on every lite form
   there is no such callback - the local commit is the commit and nothing
   above takes part. yt-cluster/yt-lite.md §8.1 table and §15 ("a commit the
   cluster can refuse ... no longer fits"); yt-cluster-lite/yt-core/README.md
   §yt-lite "Commits".

2. **Four forms of one node, one store trait**
   Publishes the inventory that the rest of the chapter is read against:
   yt-lite beside one PostgreSQL database over the extension's unix socket;
   yt-lite-mysql on sqlx; the Turso library inside an application; yt-sqlite
   as a SQLite loadable extension - plus an in-memory store when there is no
   database. All of them are one node for one database behind `src/db.rs`,
   with `src/lite.rs` shared by SQLite and Turso. yt-cluster-lite/README.md
   §Modules; yt-cluster-lite/yt-core/README.md head and §The link.

3. **Capture is a trigger and an outbox everywhere except PostgreSQL**
   Settles how rows are taken on each engine and how each one keeps an applied
   row from going back up: PostgreSQL by the C extension with `yt.node =
   'local'` as the guard; MySQL and SQLite/Turso by three triggers per table
   writing the row as JSON into `yt_outbox`, with `@yt_apply` on the session
   (MySQL) or deleting its own outbox rows inside the apply transaction
   (SQLite/Turso). yt-cluster/yt-lite.md §§8.1, 8.3;
   yt-cluster-lite/yt-core/README.md §§Beside MySQL, Inside an application;
   yt-cluster-lite/agent.md §The cluster OFF switch.

4. **Types cross as PostgreSQL's, declared in the foreign engine's DDL**
   Settles the shipped rule - declare each column with its PostgreSQL type,
   the value goes up with that type's id, `yt_columns` keeps it, a
   `timestamptz` is a `datetime(6)` in UTC and a boolean a `tinyint(1)` on
   MySQL, a value that will not read as its column's type refuses the batch
   (YT-E081) - and records that it replaced the four-type subset sqlite.md
   proposed. yt-cluster-lite/yt-core/README.md §§Beside MySQL "Types", Turso
   "Types", "Down"; yt-cluster-lite/yt-sqlite/README.md §Tables and names;
   superseded design in yt-cluster/sqlite.md §8.6 and gap U2 in
   yt-cluster/yt-lite.md §9.

5. **Below PostgreSQL there are no schemas, so the schema name joins the table
   name**
   Settles naming across the boundary: a cluster table `schema.table` becomes
   one quoted identifier in SQLite and Turso and a dotted table name inside
   the MySQL URL's database, `public` goes by its table alone, columns match
   by name - and two tables of the same name in different schemas above cannot
   both come down. yt-cluster-lite/yt-core/README.md §§Turso "Names", Beside
   MySQL "Names"; yt-cluster-lite/yt-sqlite/README.md §Tables and names;
   yt-cluster/yt-lite.md §16.4.

6. **A table with no primary key does not cross**
   Settles the one schema requirement that is absolute in every form: every
   table that goes up needs a key (YT-E080); a keyless table that comes down
   is applied by every column of the old row, one of equal rows; `migrate`
   says, and does not sync, a table the schemas name without one; and `INSERT
   OR REPLACE` of a present row is seen as an insert that the cluster then
   refuses on the key. yt-cluster/yt-lite.md §8.3;
   yt-cluster-lite/yt-core/README.md §§Migrate then sync, Turso "Down";
   yt-cluster-lite/yt-sqlite/README.md §Limits.

7. **One schema, mapped at apply, with the custom SQL dropped**
   Settles how the schema itself crosses: the `migrate` setting names a
   directory of sge's files applied in sge's order and recorded in
   `yt_migrations` by MD5; on the Turso, SQLite and MySQL forms the cluster's
   PostgreSQL schema is mapped for the target first and its custom SQL left
   out; schema_guard_tokio carries the built-in mappings each way between
   `postgres`, `mysql` and `sqlite` with a note per thing dropped, and a
   schema with no `source` is PostgreSQL's. yt-cluster-lite/yt-core/README.md
   §Migrate, then sync; schema_guard/agent.md §Source and mapping;
   sge/README.md §Features: a database each. Cross-reference to Part 2's own
   chapter on this.

8. **One database per node, and why that limit is the line to the full
   version**
   Settles the hard limit every form shares and the form the refusal takes:
   one database name and one config table; a write from another database
   refused at `modify` with SQLSTATE `0A000` naming the full version rather
   than skipped silently; the reasons it holds (one name mapping
   `A.<db>.<schema>.<table>`, one service per instance at `.s.YT.<port>`, a
   SQLite trigger reaching only its own database, atomic commit of outbox,
   cursor and data) and the admission that it is held by a stub, not
   protected. yt-cluster/yt-lite.md §§16.2-16.6;
   yt-cluster-lite/yt-core/README.md §§yt-lite "Another database", Limits.

9. **What the single writer costs, engine by engine**
   Settles the concurrency price at each boundary: SQLite and Turso have one
   writer, `yt_link` puts the file in WAL so the application can read while
   the link writes, the apply takes the write lock with BEGIN IMMEDIATE and
   the application needs its own `busy_timeout`; MySQL commits each DDL by
   itself so every refusal has to be found while planning; on PostgreSQL the
   transaction's rows wait until its prepare and an end that never came is
   settled by `pg_xact_status`. yt-cluster-lite/yt-sqlite/README.md §Tables
   and names; yt-cluster-lite/yt-core/README.md §§yt-lite "Commits", Turso
   "Down"; schema_guard/agent.md §MySQL; yt-cluster/sqlite.md §§8.7, 9.2.

10. **What no engine boundary carries: conflicts, a second hop, a read-only
    guard**
    Settles the three absences a reader will otherwise assume away. One
    writing az per table and no conflict handling across a link. One hop: rows
    a cluster itself took over a link are not in its log, so two leaves of one
    cluster never see each other's rows, and the cluster sends a leaf every
    routed table of its az with nothing filtering at the source. And the
    read-only guard trigger that the design describes is not in the shipped
    SQLite and Turso forms - a local write to a table that comes down is not
    refused. yt-cluster/yt-lite.md §§6.1, 6.3, 8.3; yt-cluster/TODO.md item
    16; yt-cluster-lite/yt-core/README.md §Limits;
    yt-cluster-lite/yt-sqlite/README.md §Limits.

11. **MySQL under a regular node is a different design, and it is not built**
    Settles the distinction the chapter's title invites a reader to collapse:
    yt-lite-mysql puts MySQL under a leaf, while MySQL as a regular node's own
    database would need `ytmyc` beside `ytpgc` - a transaction observer's
    before_commit reading the transaction's binlog cache at
    `binlog_format=ROW`, because a trigger's UDF sees no commit and so could
    not commit to the cluster before the local commit - in C++ against MySQL's
    8.0 plugin API, with MariaDB apart, that binary shipped GPL-2.0 while
    everything else stays as it is, and a MySQL dialect and driver added to an
    apply path that writes PostgreSQL's SQL today. Status: design, owner-dated
    2026-11-17/18, nothing built. yt-cluster/TODO.md "MySQL under a regular
    node".

12. **The four contracts, side by side**
    The keep-this table, in the shape Part 4 chapter 01 established: for a
    full PostgreSQL node, yt-lite beside PostgreSQL, yt-lite-mysql, and
    SQLite/Turso - what captures a row, what the local commit means, whether
    the cluster can refuse it, how types travel, how names travel, whether a
    down-table is guarded, how the schema arrives, what happens on a conflict,
    and whether it is shipped. Derived from the sections above; no new claims.

13. **Status: tested, run by hand, and not covered**
    Settles what is actually verified. `hier/87_load.sh` runs three cluster
    nodes under pgbench with three leaves joining during the load and six
    dumps compared - 98 checks for each of the pg, Turso and SQLite leaf
    kinds; `hier/85_lite.sh` asserts L1-L9 for the PostgreSQL leaf; neither is
    in `hier/run_all.sh`'s sequence, so no nightly runs them. The MySQL form
    has unit tests of its type mapping and SQL plus one live run by hand
    against a throwaway MySQL 8.0; it has no end-to-end leaf in the suite.
    yt-cluster-lite/tests/hier/87_load.sh header, yt-cluster-lite/tests/hier/85_lite.sh
    header, yt-cluster-lite/tests/hier/run_all.sh,
    yt-cluster-lite/tests/release-notes/1.21.8.md;
    yt-cluster-lite/yt-core/src/mysql_test.rs header; yt-cluster/TODO.md item
    16.

14. **Where the argument fails**
    Concedes the real things: the topology is not several engines but one
    engine with several kinds of leaf, since only PostgreSQL can be a regular
    node; nothing below PostgreSQL has a measured latency or throughput figure
    in any source; the one-database line is a stub anyone with the open code
    can patch; the mapping engine's `apply` is documented as not yet called on
    a deploy while the lite node's `migrate` is documented as mapping, which
    is a discrepancy the chapter must show rather than resolve; and an
    approved leaf that stays off holds back its cluster's CA rotation for
    good. yt-cluster/TODO.md item 16; schema_guard/agent.md §Source and
    mapping; yt-cluster/yt-lite.md §16.6.

15. **What follows**
    Hands off: the commuting-patch theory of chapter 16 is what a boundary
    with two writers would need and does not have; Part 2's chapter on one
    schema for several engines owns the mapping matrix this chapter only used;
    and Part 1's commit levels stay where they were - on tables of a full
    node, never on a leaf. Derived from cap/PLAN.md §4 Parts 2 and 4.

## What no source provides

- No measured numbers for any non-PostgreSQL form. hier/87_load.sh runs a
  pgbench-like load against Turso and SQLite leaves, but the only published
  figure is a check count (98 per leaf kind) - no latency, no throughput, no
  catch-up time. The chapter cannot say what a hybrid boundary costs in
  milliseconds.
- No end-to-end test with a MySQL leaf. The MySQL form has unit tests and one
  hand-run live test; there is no `YX_LOAD_LEAF=mysql` and no 85_lite
  equivalent, so the up-and-down path on MySQL is asserted by its README and
  its unit tests only.
- No test at all of two leaves on different engines writing the same table.
  yt-lite.md states one writing az per table and no conflict handling across a
  link, but nothing exercises the case, so the chapter can state the rule and
  not its behaviour under violation.
- The schema-mapping path has a documentation discrepancy no source resolves:
  schema_guard/agent.md says "Nothing calls `apply` on a deploy yet: the
  per-database binaries will", while yt-core/README.md says the cluster's
  PostgreSQL schema is mapped for the node's database at `migrate`. Which code
  path performs the mapping for a lite node needs an answer from the source
  tree before the chapter asserts either.
- Nothing on the operational cost of a hybrid cluster: backup, restore,
  point-in-time recovery, monitoring or upgrade per engine. No source covers a
  leaf's own durability story at all.
- No statement of behaviour for a column whose foreign-engine type has no
  declared PostgreSQL type - only that a value which will not read as its
  column's type refuses the batch (YT-E081). The failure mode at `yt_setup` or
  `migrate` time is undocumented.
- Oracle is named as a future sge target (schema_guard and sge agent.md) but
  has no data-path story anywhere, so the chapter cannot say whether a fourth
  engine is reachable by the same shape.

## In the contract, in no source read

- "One topology, several engines" as the thesis states it. The sources support
  one engine for a regular node - PostgreSQL - and three engines for a leaf.
  MySQL as a regular node's own database exists only as a dated TODO design
  (`ytmyc`, before_commit observer, GPL-2.0 binary). The chapter has to narrow
  the contract to "one topology, several kinds of leaf" or the plan entry is
  wrong.
- Any claim that a non-PostgreSQL engine participates in a commit level, a
  quorum, an election or the commit party. Every source is explicit that it
  does not: a leaf is never master, never a party, outside the parent's
  quorum, and its local commit is final.
- Any claim that Part 1's per-table commit levels, SQL-state refusals or split
  behaviour reach a hybrid boundary. They stop at the full node.
- sqlite.md's engine recommendation as a live decision. yt-lite.md §15 marks
  sqlite.md §§3, 5, 6, 8.1, 8.4, 8.5, 9.3 as replaced or wrong, and both
  SQLite and Turso shipped, so sqlite.md §9.2's "stock SQLite is the better
  host" cannot be presented as the choice the system made. Only §§9.1 and
  9.2's comparison material survives, as background.
- A read-only guard on tables that come down to a SQLite or Turso node.
  Designed in yt-lite.md §8.3, explicitly absent in the shipped READMEs.
- Durability or recovery guarantees for a leaf's own store beyond "the outbox
  keeps rows until the cluster above has them".

## On the sources

Read in full or in the relevant part: cap/PLAN.md §§3 \"Where the source
material is\", 4 Part 4 and Part 2; yt-cluster/yt-lite.md (44.8K, all of §§2,
6, 8, 9, 10, 15, 16 and the \"Applied (2026-11-13)\" block);
yt-cluster/sqlite.md (44.7K, §§8.6, 8.7, 9.1-9.4); yt-cluster/TODO.md items
\"MySQL under a regular node\" and 16; yt-cluster/ytlt.md; cap/p4/00-part.md
and p4/01-the-glue-moved-into-the-database.md;
cap/p1/16-consistency-as-configuration.md and its Russian twin for the house
section titles.  Two notes on the plan's source line for this row. (1) It
names \"Part 2 ch. 15\", but Part 2 ch. 15 in the current table is \"Server
functions and schema version requirements\"; the multi-engine schema chapter
is Part 2 ch. 16, \"One schema, several engines\". The cross-reference is off
by one and should be corrected in PLAN.md. (2) The two named design docs are
2026-11-12/13 plans, and yt-lite.md's own §15 lists parts of sqlite.md as
superseded or wrong. The shipped contract now lives in the public repo, which
the plan names for ch. 14 but not for ch. 15: yt-cluster-lite/README.md,
yt-core/README.md (16.3K - §§yt-lite, Settings, Tables, yt_info, Limits,
\"Migrate, then sync\", \"Beside MySQL\", \"Inside an application: Turso\",
The link, Tests), yt-sqlite/README.md (7.2K), agent.md, and
yt-core/src/mysql_test.rs. I used these as the primary ground truth for every
\"shipped\" claim and the design docs for intent and for the gap lists, and
the chapter's Sources block should name them. Status evidence:
yt-cluster-lite/tests/hier/85_lite.sh and 87_load.sh headers, hier/run_all.sh
(85/86/87 are not in its sequence), release-notes/1.21.8.md. Also read for the
schema boundary: sge/README.md, sge/agent.md, sge/TODO.md,
schema_guard/README.md and agent.md.  Nothing named by the plan was missing.
vkrinitsyn.github.io/yt/pillars.md has no pillar specific to the embedded or
multi-engine story, so no pillar is cited for this chapter. hier/86_mixed.sh
turned out to be a version-mix test (1.20 beside 1.21), not an engine-mix
test, and is cited nowhere in the skeleton.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Граница движка - это коммит, а не диалект
2. Четыре формы одного узла и один трейт хранилища
3. Захват строк - триггер и outbox всюду, кроме PostgreSQL
4. Типы едут как PostgreSQL-овы, объявленные в чужом DDL
5. Ниже PostgreSQL схем нет: имя схемы прирастает к имени таблицы
6. Таблица без первичного ключа через границу не едет
7. Одна схема, отображённая при применении, с отброшенным собственным SQL
8. Одна база на узел - и почему это и есть граница полной версии
9. Чего стоит единственный писатель - на каждом движке
10. Чего не переносит ни одна граница: конфликты, второй переход, защиту от
    записи
11. MySQL под обычным узлом - другая конструкция, и она не построена
12. Четыре контракта рядом
13. Статус: протестировано, прогнано вручную, не покрыто
14. Где довод не работает
15. Что дальше
