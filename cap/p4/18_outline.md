---
published: false
---

# 4.18 Data placement: PostgreSQL, ClickHouse, Mongo, S3 - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 24 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **What Part 1 settled, and what a placement decision still needs**
   Part 1 ch. 28 (`cap/p1/28-data-flow-sources-and-destinations.md`) already
   published the five-mode table, the one-way rule, the `quick` loss risk and
   the orphan check, so this chapter does not repeat them; it adds the
   operating rules and the method. Status comes straight off the source:
   `yt-cluster/s3.md` line 3 says built (`ytserv/src/state/s3.rs`,
   `yt_s3_blob` in `ytpgc`), tested on RustFS by
   `yt-cluster-lite/tests/topology/39_s3_blob.sh` (29 asserted cases, 44.8 K).

2. **Four stores, four different questions, asked in four different places**
   The granularity of the decision differs per store and that is the chapter's
   frame: a blob's destination is a per-column mode in `cfgtbl` module `A`, an
   S3 store is one per database in that database's own `yt_config` module `B`
   (`yt-cluster/s3_dm.md` decision 21; `yt-cluster/combined-config.md` line 95
   and line 232 confirm the scope and the refusals), a ClickHouse destination
   is a queue-name prefix (`etcd/clickhouse.md`), and a Mongo document has no
   destination at all because it is BSON bytes in a PostgreSQL column
   (`yt-cluster/bson.md`). Distinguish this from the intra-cluster placement
   catalog `yt_info('P')` (`yt-cluster/df-todo.md` §0.10), which answers which
   nodes hold a table, not which store holds the bytes.

3. **The object key is computed from the row, and that is the whole read API**
   `<database>/<schema>/<table>/<column>/<pk>` with the pk URL-encoded,
   composite keys in the table's column order, and a key text that does not
   depend on the session (ISO, UTC) - plus the refusals that follow from it:
   no primary key, a partitioned table, a key column of a type outside
   `pg_catalog`, a generated column, and a later BEFORE trigger that sets the
   key. `yt-cluster/s3.md` §Upload; `yt-cluster/s3_dm.md` decisions 12 and
   17c, including the advised alternative not taken (checksum in the key plus
   a lookup table).

4. **After a `move` the column holds a marker, so a dump is not a backup**
   `NULL`, or a single zero byte when the column is `NOT NULL`; the app reads
   S3, not the column; `pg_dump` and a new node's copy carry only the marker,
   so a backup must include the bucket. The pointer option (`s3://bucket/key`
   as the column's bytes) was advised and refused: `yt-cluster/s3_dm.md`
   decision 13, `yt-cluster/s3.md` §Upload.

5. **The lifecycle rules are mostly rules about what is *not* sent**
   DELETE and TRUNCATE are not sent, as with the ClickHouse sink, so a deleted
   row's blob stays in the bucket - the source names erasure-on-request as the
   consequence and leaves it there. A row's key changing does not move its
   object. Writing `NULL` over a moved blob looks like no change, so emptying
   a blob takes `''`. A moved row written back from a dump leaves the object
   alone. `yt-cluster/s3.md` §Upload; `yt-cluster/s3_dm.md` decisions 14, 16,
   17b.

6. **One bucket rule to set, and one that would delete live data**
   Set a lifecycle rule for incomplete multipart uploads, because a statement
   cancelled during a large `move` leaves parts behind. Do not set an age
   rule: it was first agreed and then dropped, because the object's path is
   its live path, so an age rule removes live objects. `yt-cluster/s3.md`
   §Upload (last bullets); `yt-cluster/s3_dm.md` decision 6.

7. **Backfill: turning a mode on when the rows are already there**
   Small batches, no row lock (the first version's lock stopped writers and
   did not stop a writer on another node), `If-None-Match` so a newer object
   is never replaced, and an object of other content left alone until the same
   version has stood past a write's time plus the table's timeout plus 30 s
   with every member's row still holding the value, then `If-Match`. Backoff 1
   s doubling to 60 s, rescan 30 s doubling to 1 h, a mode turned off leaves
   those rows as they are, and `yt_info('E')` says why. The stated risk: a
   store that ignores the headers, or a transaction held open, can lose the
   newer blob. `yt-cluster/s3.md` §Upload; `yt-cluster/s3_dm.md` decisions 17
   and 17d.

8. **Size: four ceilings for one `bytea`**
   1 GB for `move` and `quick` (PostgreSQL's own limit, decision 7, with the
   cluster's own refusal advised and not taken); about 512 MB for `sync` and
   `copy`, because a replicated row travels as hex at twice its bytes and the
   hex text is itself held to 1 GB; the tonic message cap raised from 4 MB to
   5 GB rather than removed, so nobody reaching the peer port can make a node
   buffer without end; tested to 10 MB and untested above; `RETAIN_MAX` 20,000
   counts records, not bytes; and a mixed-version cluster caps at about 2 MB
   while it upgrades. `yt-cluster/s3.md` §Upload; `yt-cluster/s3_dm.md`
   decisions 7 and 8.

9. **Tickets are the only report, and they are off by default**
   The ticket's JSON on `/q/s3:database.schema.table/p/<key>`: one `complete`
   for `copy` and `move`, `received` then `complete` for `quick`; `identical`
   decided by SHA-256 computed as ytserv sends, not by ETag, because an ETag
   is the content's MD5 only for a single-part upload without KMS and
   S3-compatible stores vary. Off until a setting turns them on, delivery at
   least once, and the queue is memory-only - so a missing `complete` can also
   be a lost ticket, and a consumer that must be sure asks S3 for the object.
   `yt-cluster/s3.md` §Ticket; `yt-cluster/s3_dm.md` decisions 18 and 19;
   `etcd/queue.md` for the queue's own contract.

10. **ClickHouse: the placement decision is a queue name**
    A queue named `ch:` or `clickhouse:` is inserted by the etcd server itself
    over HTTP as `JSONEachRow`, with no consumer, watcher or database in
    between; `ch:analytics.events` names the database and table. Built behind
    a cargo feature that is off by default. The contract to publish: the
    dispatcher is the node of the first producer that found the queue
    unclaimed and moves only when that node goes away; one bad row refuses the
    whole batch and every later batch carries it; queued rows are memory only;
    there is no retry timer, so a failed batch waits for the next put; at
    least once, which `ReplacingMergeTree` ordered by a message id makes
    harmless; no size limit, so a long outage makes one large request.
    `etcd/clickhouse.md`; the cluster definition as a `yt_config` row is
    `yt-cluster/clickhouse-cluster.md`.

11. **Mongo: the document lives in PostgreSQL, and the collection lives on one
    node**
    A document is a `bytea` of BSON bytes in a PostgreSQL column, patched in
    the extension by `yt_diff_apply_bson` with `yt_bson_to_json` and
    `yt_bson_from_json` around it, mapped as relaxed extended JSON so a
    patch's paths run through it (`["at", "$date"]`, `["qty",
    "$numberLong"]`), and written back with keys sorted and `_id` first so
    every node writes the same bytes. The one measured number in the chapter's
    own sources: 200,000 patch-and-round-trip iterations left the backend's
    RSS flat at 25.4 to 25.6 MB, about 26,000 patched documents a second.
    Against that, the cluster-level Mongo story is not a placement choice at
    all - a collection is created on one node only, severe, and
    `yt-cluster/mongo-document.md` states plainly that every design in it is a
    proposal and nothing is built. `yt-cluster/bson.md`;
    `yt-cluster/mongo-document.md` items 1-4;
    `yt-cluster-lite/tests/topology/29j_bson.sh`.

12. **The decision method, in one table**
    **Derived**, and labelled as derived: four rows - a row that must be
    consistent, a blob, an analytic fact, a document - against the question
    each one actually answers (which mode, which queue name, which column
    type), the setting that decides it, and what is given up. Every cell
    traces to a section above; nothing in the table is a measurement, because
    no source compares the stores on cost or latency.

13. **Where the argument fails**
    The concessions the sources force: no source compares the four stores on
    cost or latency, so the method is qualitative and there is no size or age
    threshold at which a blob *should* leave PostgreSQL; nothing moves data
    between stores on a schedule, and the age-based bucket rule is the one
    rule explicitly rejected (`s3_dm.md` decision 6), so there is no tiering
    here; nothing flows back from S3, so there is no documented way off it;
    erasure on request is named and not answered (`s3.md`); `ignore` mode,
    mount-s3 and installing RustFS from `ytctl` are all deferred (`s3_dm.md`
    decisions 22, 23, 20); the Mongo cluster path is proposals only; and the
    plan's "watermark" has no data-placement source behind it, which this
    section says rather than quietly dropping.

14. **What follows**
    Chapter 19 is what the cluster expects of DNS; chapters 20 and 21 are the
    consumer of this chapter's answer, since `yt_llm()` chooses PostgreSQL
    SQL, ClickHouse SQL or a DataFusion script by where the data lives
    (`cap/PLAN.md` §4 Part 4 rows 19-21), and a wrong placement decision shows
    up there as a wrong dialect. Part 2 takes the tables that stay.

## What no source provides

- No source compares the four stores on cost, latency or throughput.
  `39_s3_blob.sh` asserts behaviour across 29 cases but reports no timings, so
  the chapter cannot say what a `move` costs against a plain insert, or what
  S3 saves against keeping the blob in the row.
- No source names a size or an age at which a blob should go to S3. The
  'decision method' the thesis asks for can therefore only be qualitative -
  which setting, and what you give up - never a threshold.
- No tiering or archival mechanism exists. Nothing moves data between stores
  on a schedule or by age, and `s3_dm.md` decision 6 rejects the one bucket
  rule that would have done it by age.
- No path back. `s3.md` states nothing flows back from S3 into PostgreSQL, and
  no source documents how to undo a `move` or migrate off a store.
- Erasure on request is flagged and unanswered: `s3.md` says DELETE and
  TRUNCATE are not sent and that this matters if data must be erased, and
  gives no procedure.
- No source compares `jsonb` against BSON as a document placement choice.
  `bson.md` gives the BSON surface and `mongo-document.md` the Mongo gaps, but
  nothing weighs one against the other for a new table.
- Nothing on S3 server-side encryption, object versioning, or choosing a
  region or bucket layout. KMS appears only as a reason the ETag is unreliable
  (`s3.md` §identical).
- No measured ClickHouse ingest numbers in this chapter's own sources;
  `etcd/clickhouse.md` cites `pipeline/etcd_ch_queue_test.py` as a count of
  200 messages, not a rate.
- `yt-cluster/osi_watermark.md`, named in the plan as a source, contains
  nothing about data placement (see source_notes), so one of the chapter's
  four named sources contributes zero content.

## In the contract, in no source read

- "the watermark" in the thesis. No data-placement watermark exists in any
  source. `osi_watermark.md` is about watermarking a source-code review copy
  under NDA; the only other watermark in the repository is the timestamp
  watermark for incremental node catch-up in `yt-cluster/topology-todo.md`,
  which that file lists as **not built** and which belongs to Part 1's
  topology story, not to store placement. The chapter must say this rather
  than invent a watermark.
- "lifecycle rules" in the sense of rules the cluster manages. What the
  sources support is narrower: one bucket rule the operator should set
  (incomplete multipart uploads), one explicitly rejected (an age rule), and a
  set of rules about what the cluster does not send. No object lifecycle is
  managed by the cluster.
- Four stores at equal depth. PostgreSQL and S3 are abundantly sourced;
  ClickHouse is owned by chapter 11 and contributes a contract summary here;
  Mongo as a *store you place data in* is not supported at all -
  `mongo-document.md` states every cluster-level design in it is a proposal
  and nothing is built.
- Any quantitative decision rule. The thesis's "decision method" can be
  published only as a derived qualitative table, labelled derived, because no
  source supplies the numbers a cost-based rule would need.

## On the sources

Read in full: yt-cluster/s3.md (15.3 K), yt-cluster/s3_dm.md (8.9 K),
yt-cluster/osi_watermark.md (7.0 K), yt-cluster/bson.md (6.0 K),
yt-cluster/mongo-document.md (18.5 K), etcd/clickhouse.md (6.5 K),
yt-cluster/clickhouse-cluster.md (4.8 K). Skimmed: yt-cluster/df-todo.md
(§0.4, §0.10 placement catalog), yt-cluster/combined-config.md (module B
scope, lines 39/95/232), yt-cluster/resilience.md (F4, the sink's missing
timeout, fixed 2026-10-13), vkrinitsyn.github.io/yt/pillars.md (p17, p28),
cap/p4/00-part.md, cap/p4/01-the-glue-moved-into-the-database.md,
cap/p1/16-consistency-as-configuration.md and the Russian mirror of both for
heading style.  TWO FINDINGS THE PLAN ENTRY NEEDS.  (1) A named source is
wrong, not missing. yt-cluster/osi_watermark.md exists but is "Source review
for a customer, under NDA" - per-customer watermarks in code comments, an
open-source comparison tool, reproducible-build goals, NDA terms. It has no
bearing on data placement. The plan's phrase "with the watermark and lifecycle
rules" appears to have been built from that filename. The chapter cannot
deliver a watermark rule, and the plan row should be corrected rather than
widened.  (2) Overlap already published.
cap/p1/28-data-flow-sources-and-destinations.md §"Blobs leave, and nothing
comes back" already published the five-mode table, the one-way rule, the
`quick` committed-loss risk, the orphan-deletion check with its three
conditions, the spill-directory handling and the secret-names-a-setting point
- roughly 4 K of this chapter's 24 K of S3 source. The skeleton above
therefore opens by naming what Part 1 settled and spends its length on the
parts Part 1 did not take: the computed key and its refusals, the marker left
in the column, the lifecycle rules, the backfill worker's conditional-header
protocol, the four size ceilings, the ticket contract, and the derived
decision table. Figure 1.28.3 already carries the mode matrix, so this chapter
should not redraw it.  Status of the material, per the book's R2 vocabulary:
S3 is **shipped and tested** (s3.md line 3, and
`yt-cluster-lite/tests/topology/39_s3_blob.sh` asserts 29 cases S1-S29, listed in
its header and summarised in `yt-cluster-lite/tests/topology/README.md` line 75),
with `ignore` mode, mount-s3 and `ytctl`-installed RustFS all **not built**.
BSON apply is **shipped and tested** (`yt-cluster-lite/tests/topology/29j_bson.sh`,
written 2026-10-29 without a run, first run the next nightly;
`ytpgc/test_bson.sql` 20 assertions, diff-doc-rs C side 45 checks ASan/UBSan
clean and fuzzed) with one **measured** number (RSS 25.4 to 25.6 MB over
200,000 iterations, about 26,000 patched documents a second) and two **open**
items (no DocumentDB `bson` column type; BSON columns not wired into the merge
path). ClickHouse queues are **shipped behind a cargo feature off by
default**. The cluster-level Mongo work is **design/not built** by its own
words. The decision table in section 12 is **derived** and must be labelled
so.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Что уже решено в части 1 и чего ещё требует решение о размещении
2. Четыре хранилища - четыре разных вопроса, которые задают в четырёх разных
   местах
3. Ключ объекта вычисляется из строки - и это весь интерфейс чтения
4. После `move` в столбце остаётся метка, и дамп - это не резервная копия
5. Правила жизненного цикла - в основном о том, что не отправляется
6. Одно правило для бакета нужно, другое удалит живые данные
7. Обратное заполнение: включение режима на таблице, в которой уже есть строки
8. Размер: четыре предела для одного `bytea`
9. Талоны - единственный отчёт, и по умолчанию они выключены
10. ClickHouse: решение о размещении - это имя очереди
11. Mongo: документ живёт в PostgreSQL, а коллекция - на одном узле
12. Метод решения в одной таблице
13. Где довод не работает
14. Что дальше
