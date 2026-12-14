---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "18"
order: 418
title: "Data placement: PostgreSQL, ClickHouse, Mongo, S3"
permalink: /cap/4/18-data-placement-postgresql-clickhouse-mongo-s3/
---

# 18. Data placement: PostgreSQL, ClickHouse, Mongo, S3

> Where a piece of data lives is a setting in this cluster, and each store
> asks for it in a different place: a mode on a `bytea` column sends a blob
> to S3, a queue name or a table flag sends a row to ClickHouse, and a
> document is a column type in PostgreSQL. This chapter takes Part 1's blob
> modes as given and adds what an operator needs to run them: how an
> object's key is computed from its row, what is left in the column, what
> the cluster never sends, the one bucket rule to set and the one never to
> set, how rows already in a table go out, four size ceilings for one
> column, and the tickets that are the only report. It ends in a decision
> table that is derived, not measured. The reader should finish able to
> choose a store for each kind of data, set it, and say what that choice
> gives up - and why no age, size or cost threshold appears anywhere in it.

## What Part 1 settled, and what a placement decision still needs

Part 1 chapter 28 published the five blob modes - `ignore`, `sync`, `copy`,
`move`, `quick` - as a matrix of who holds the bytes when, the one-way rule
(blobs go out, nothing comes back), the committed blob that `quick` can
lose, the orphan object a rolled-back `move` leaves and the check that
removes it, the credentials that are a secret rather than a setting, and
the spill directory. None of that is repeated here. What a placement
decision still needs is the operating rules underneath the matrix, and a
way to choose between stores.

The status of the S3 path is plain. Blob offload is **shipped** in YT
Cluster 1.20.11, with `sync`, `copy`, `move` and `quick`; `ignore` is **not
built**, because the sync trigger sends the whole row and leaving a column
out needs its own change in the extension. The store is any S3 endpoint the
settings name, with the cluster only its client. The public topology test
`39_s3_blob.sh` in `yt-cluster-lite/tests` runs 29 cases, S1 to S29, against
RustFS (`rustfs/rustfs:1.0.2`) on a multi-node cluster. In nightly run
`20261204-133615`, suite `topology-2`, build 1.21.11, it passed with 192
checks and none failed; the same run's `unit` suite passed all 79 of the
server's S3 unit tests. **Tested**, and every "tested" below names its case
in that run. The next run of the same build, `20261204-175924`, failed the
script: after the case that puts the right keys back (S4f) the store still
answered `403 InvalidAccessKeyId`, the upload cases after it failed, and
the suite was stopped at an hour while in S24. The book counts that run as
a failure of the test that is not explained, not as a pass.

## Four stores, four different questions, asked in four different places

The granularity of the decision differs per store, and that difference is
the frame for the rest of the chapter:

| store | what is decided | where it is set | granularity |
|---|---|---|---|
| PostgreSQL | nothing: a synced table's rows are on every node by default | the table's module-`A` row (Part 1) | table |
| S3 | a mode per blob column | the `blob` field of the table's module-`A` row | column |
| S3, the store | endpoint, bucket, region, secret | module-`B` rows in `yt_config` | database |
| ClickHouse | whether committed rows, or queued messages, are inserted | a table flag, or a queue name | table or queue |
| Mongo | nothing: a document is bytes in a column | the column's type | column |

A column's mode is part of the same encoded value as the rest of the
table's configuration, built from a spec:

```bash
ytctl --encode-table-cfg 'blob=photo:move,scan:copy'
```

The column name may be left out when the table has only one `bytea`
column (case S2g). A table with no `blob` setting keeps `sync`.

The store is module `B`, one row per setting: `endpoint`, `bucket`,
`region` (`us-east-1` by default), `secret`, `tmp_dir` (`/tmp`),
`tmp_limit_mb` (4096) and `tickets`. The catalog database's rows are the
default for every database; a users database with any `B` rows of its own
has its own store, whole, with nothing inherited row by row. Each row is
checked at the statement that writes it, and a change takes effect within
two seconds. A setting that holds a key is refused without echoing the
value, an endpoint with a login in it is refused, an UPDATE of a row's name
is refused, a write of the rows from a node other than the leader is
refused, and a store missing a required row says which in `yt_info('E')`.
**Tested**, cases S1 to S1p.

One thing this table is not: `yt_info('P')`, chapter 12's placement
catalog, says which *nodes* hold a table. The settings above say which
*store* holds a column's bytes. The two are independent, and a table can be
on three nodes with its blobs in one bucket.

## The object key is computed from the row, and that is the whole read API

There is no lookup table and no pointer. An application finds a blob by
building its key from the row it already has:

```
<database>/<schema>/<table>/<column>/<pk>
```

The primary key is URL-encoded. A composite key's values go in the table's
column order, each URL-encoded, with a `/` between them. The key's text
does not depend on the session that wrote the row: the server reads it with
the date style set to ISO and the time zone to UTC, so a date written under
another `DateStyle`, or a timestamp under another `TimeZone`, names the same
object. **Tested**, case S19. Reading a blob is an S3 `GET` of that key, with
the S3 API and nothing of the cluster's in between.

The refusals follow from the key. `copy`, `move` and `quick` are refused on
a table with no primary key, on a partitioned table - the key names the
table, so a row moving between partitions would leave its object behind -
on a key column whose type is outside `pg_catalog`, because the server
reads the key back through its type, and on a generated key column, which
has no value where the trigger reads it. Each refusal is said in
`yt_info('E')`, and no trigger is put on the table. **Tested**, cases S18b,
S26 and S26b; an empty key creates no object (S26c). A key column set by
another BEFORE trigger that fires after `yt_s3_blob` - triggers fire in name
order - fails the write if the column was empty, and is not seen if it was
not.

Because the key is the row's identity and nothing else, an object is
overwritten in place. A new value for the same primary key replaces the
object under the same path. Nothing in the key distinguishes versions, and
the cluster does not use bucket versioning. That one fact is behind most of
the rules in the next four sections.

## After a `move` the column holds a marker, so a dump is not a backup

After `move` or `quick` the column holds `NULL`, or a single zero byte if
the column is `NOT NULL`, on every node. **Tested**, cases S2e, S2f, S2h,
S2i; a `NULL` written to a `NOT NULL` column is still refused (S2k). S3
holds the value, and the application reads S3, not the column.

The consequence for backups is direct. `pg_dump` carries the marker, and so
does the copy a new node takes when it joins: neither has the blob. A backup
of a table with a `move` or `quick` column is the dump and the bucket
together, and restoring one without the other gives either rows with no
blobs or blobs with no rows. `copy` and `sync` keep the blob in the column,
so a dump of those columns is complete.

Restoring a dump does not damage the bucket. A moved row written back with
its `NULL` or its zero byte sends nothing when an object is already under
its key, so the object stays as it was. **Tested**, case S16: the row
deleted, written back, and the object compared byte for byte. Only a `NULL`
with no object under the key produces a zero-size object (S16e).

A `NOT NULL` column on `move` that is switched to `copy` holds the zero-byte
marker, not the blob. `copy` does not send that marker over an existing
object; with no object under the key, the single byte is sent as a value.
**Tested**, case S20.

## The lifecycle rules are mostly rules about what is *not* sent

The cluster manages no object lifecycle. What it has is a set of rules
about which changes to a row reach the bucket, and most of them are about
changes that do not:

| change to the row | what happens in the bucket |
|---|---|
| DELETE, TRUNCATE | nothing: the object stays (as with the ClickHouse sink) |
| the primary key changes | nothing: the object stays under the old key |
| UPDATE that leaves the blob alone | nothing is sent (S3b) |
| `NULL` written over a moved blob | nothing: the column already holds `NULL`, so it looks like no change |
| `''` written over a moved blob | the object becomes empty |
| INSERT of a key already there | nothing: the unique check or `ON CONFLICT` decides (S12) |
| UPDATE to a key already there | nothing: the unique check decides (S27) |
| a new blob value | the object is replaced |

**Tested** where a case is named; DELETE leaving the object is case S7i,
on `copy`. The key change and the `NULL`-over-a-moved-blob rule are
**shipped** behaviour with no case read.

Three of these rows carry an operating rule. A deleted row's blob stays in
S3, which matters wherever data must be erased on request: the cluster
offers no procedure for it, and the erasure is the application's, by key.
To empty a moved blob, write `''`, not `NULL`. And a row whose key changes
leaves an object that no row names any more.

UPDATE is where `move` and `quick` differ from `copy`. For the first two
the recommended use is insert only, or an update from `NULL`. Otherwise a
`move` UPDATE that rolls back, or that the cluster refuses, has already
replaced the committed object, and two `quick` UPDATEs of one row can finish
out of order, the older one last. `copy` reads the row after the commit and
uploads one row at a time, so it has neither problem. A savepoint rolled
back over a write of a synced table makes the whole transaction fail at
`COMMIT` with SQLSTATE `0A000`, with or without a blob, and the object that
write sent is removed. **Tested**, cases S12f to S12k.

## One bucket rule to set, and one that would delete live data

A large `move` uploads in parts, and the multipart upload is aborted when
the upload fails (the unit test
`a_large_upload_that_fails_is_refused_and_the_parts_aborted`); a 20 MB blob
in parts is case S2l. A statement cancelled during a large `move` can still
leave parts in the bucket. Give the bucket a lifecycle rule for incomplete
multipart uploads. Amazon's S3 documentation describes the rule as the
`AbortIncompleteMultipartUpload` action with a `DaysAfterInitiation` value,
recommends it as a practice to keep storage cost down, and states that it
deletes no objects - only the parts of uploads not completed in time. An
S3-compatible store has to support that action for the rule to work there.

Do not set an age rule that expires objects. The object's path is its live
path: a blob written once and never updated is old and in use, and an
expiry by age removes exactly the objects whose rows still need them. With
`move` and `quick` the bucket holds the only copy, so such a rule is data
loss, not tiering.

Cleaning up after a rolled-back `move` is the server's job, not the
bucket's, under the three conditions Part 1 chapter 28 published. Cases S3f
and S3g (the object of a rolled-back write is deleted), S17 (the same key
written again right after a rollback keeps the committed object), S21 (a
member holding a row of that key keeps the object) and S22 (another node's
write under way keeps its object) are **tested**.

## Backfill: turning a mode on when the rows are already there

Turning on `copy`, `move` or `quick` for a table that already has rows
starts a worker on them in small batches. It reads the committed row, holds
no row lock, and uploads. On S3's acknowledgement `move` and `quick` store
the marker, and only if the row still holds the value that was uploaded.

So that a newer write's object is never replaced by an old row's value, the
worker sends only when the key has no object yet, with an `If-None-Match`
condition. An object of the same content is taken as its own, left from a
crash, and the row just clears. An object of other content is left alone
until the same version has stood longer than a write's time, the table's
timeout and 30 seconds, and every member's row still holds the value; then
it is replaced, on condition that it is still that version (`If-Match`). A
row that cannot go waits, from 1 second doubling to 60, while the others go
on, and `yt_info('E')` says why. After a pass that finds nothing, the
worker looks again in 30 seconds, doubling to an hour, because a write on a
node whose trigger had not yet arrived keeps its blob until a later look.
Turning a mode off leaves the rows already moved as they are, since nothing
flows back; turning it on again starts the worker at once.

**Tested**: rows on `sync` turned to `move` and to `copy` go (S9); a mode
off and on again, and a row the trigger missed found by a later look (S23);
an object of the same content clears the row, an object of other content is
not replaced until that write's time is out, and a member whose row differs
holds it back (S24); with the store silent the leader's row can still be
locked, so the upload holds no lock (S25).

The stated risk is the worker's own. A store that ignores the conditional
headers, or a transaction that holds a newer `move` of the same row open
past that wait, can lose the newer blob. The rule that follows: do not
rewrite old rows' blobs while a mode is being turned on. The tests run on
RustFS, where case S24 passed; no other store was tested.

## Size: four ceilings for one `bytea`

A blob has no size limit of the cluster's own. It has four that come from
elsewhere, and which one applies depends on the mode:

| limit | applies to | why |
|---|---|---|
| 1 GB | `move`, `quick` | PostgreSQL's own limit for a `bytea` value |
| about 512 MB | `sync`, `copy` | a replicated row travels as hex, at twice its bytes, and the hex text is itself held to 1 GB; the statement fails with an error |
| 5 GB per message | messages between nodes | the gRPC limit is set above tonic's default of 4 MB to carry a 1 GB `bytea` as hex, old and new, and kept finite so a peer cannot make a node buffer without end |
| `tmp_limit_mb`, 4096 by default | `move`, `quick` | the spill directory: it counts what waits and what is being sent, and a statement past it fails rather than a file being dropped |

The tests reach 10 MB rows on `sync` and on `copy`, on every node, byte for
byte and with no divergence logged (case S11), and a 20 MB blob on `move`
(S2l). Above that is untested. The ceilings are **shipped** as the code and
the release state them; only the sizes named are **tested**.

Two more numbers bear on large blobs. A replicated row also goes through the
WAL and the leader's cache, whose bound, `RETAIN_MAX`, is 20,000 records,
not bytes, so it does not bound the memory large rows take; `move` and
`quick` keep the blob out of the row, and so out of the WAL and that
cache. And during a rolling upgrade from a release whose limit is
tonic's 4 MB default, a node still running it cannot take a row over about
2 MB of `bytea`.

## Tickets are the only report, and they are off by default

What happened to a blob is reported as tickets on an etcd queue, named for
the table:

```
/q/s3:database.schema.table/p/<key>
```

`copy` and `move` send one ticket per blob, `complete`. `quick` sends two:
`received` once the server holds the blob and the write has committed, then
`complete` on S3's acknowledgement. A `received` with no `complete` means
the upload is still going, or the blob was lost. A ticket carries the
destination as `s3://bucket/key`, the source table, the column, the primary
key (composite too), the origin's size and SHA-256, the copy's time in
seconds, and a result with `identical`. A write that rolls back sends none.
**Tested**, cases S5i to S5k: `received`, then `complete` and identical,
and no ticket for a rollback.

`identical` is decided by SHA-256, computed as the server sends and
compared with what the store reports; a store that reports no checksum has
its object read back and hashed. **Tested** by the unit tests
`a_store_that_reports_another_checksum_is_not_identical` and
`a_store_with_no_checksum_is_read_back_and_hashed`. The ETag is not used,
for a reason Amazon's own API reference gives: an object's ETag may or may
not be an MD5 digest of its data, it is not one for an object created by a
multipart upload or encrypted with SSE-C or SSE-KMS, and S3-compatible
stores vary further.

The contract has three limits, each from the queue underneath (chapter 07).
Tickets are off until the `tickets` row turns them on (unit test
`a_ticket_is_put_for_the_blobs_table_only_when_tickets_are_on`). Delivery
is at least once, so a consumer must accept duplicates; the message key is
a digest of table, column, primary key and state. And a message waits in
memory for a consumer: a queue nobody reads keeps growing, and a restart of
the dispatcher's node loses tickets. So a missing `complete` can also be a
lost ticket, and a consumer that needs to be sure asks S3 for the object by
its key. The bridge of chapter 10 can forward tickets to HTTPS.

## ClickHouse: the placement decision is a queue name

Chapter 11 covers both ClickHouse paths in full; for placement, what matters
is that each one is chosen by a name and keeps a different contract when
ClickHouse cannot take the rows:

| path | chosen by | when ClickHouse is down | delivery |
|---|---|---|---|
| on-commit sink | the table flag `on_commit_clickhouse` | holds up to `clickhouse_queue` rows (10,000 by default) and drops the oldest | committed rows, inserts only |
| `ch:` queue | a put on `/q/ch:<db>.<table>/p/<key>` | holds everything in the dispatcher's memory, drops nothing | at least once while the dispatcher lives |

A queue named `ch:analytics.events` inserts into `analytics.events` over
ClickHouse's HTTP interface as `JSONEachRow`, with no consumer, watcher or
database in between. The queue path comes from the `etcds` crate behind its
`clickhouse` cargo feature, off in the crate and on in YT Cluster's default
build. Its guide states the rest of the contract: the dispatcher is the node
of the first producer that found the queue unclaimed, and it moves only when
that node goes away; one row ClickHouse refuses fails the whole batch, and
every later batch carries it; there is no retry timer, so a failed batch
waits for the next put; and there is no size limit, so a long outage ends
in one large request. A message id in the row and a `ReplacingMergeTree`
ordered by it let a merge remove duplicates, at a time ClickHouse does not
schedule on request (chapter 11). **Shipped**; chapter 11 names the tests
that cover which parts.

For a placement decision, ClickHouse shares S3's shape: it is one-way. A
DELETE is never sent, an UPDATE arrives as a new row, nothing reads back
into PostgreSQL, and the analytic copy is outside every guarantee of Part
1. Placing data in ClickHouse is choosing a second copy for queries, not
choosing where the data lives.

## Mongo: the document lives in PostgreSQL, and the collection lives on one node

A document has no destination of its own. It is a `jsonb` value, or BSON
bytes in a `bytea` or DocumentDB column, in a PostgreSQL table, and it
replicates and merges with the table. The placement decision is the
column's type and the table's merge setting, both chapter 17's. The
extension's three BSON functions - `yt_diff_apply_bson`, `yt_bson_to_json`,
`yt_bson_from_json` - apply a patch to such a document and map it to and
from relaxed extended JSON; documents are written back with keys sorted and
`_id` first, so every node writes the same bytes. Chapter 17 gives the
mapping, the refusals and the runs that test them.

What decides whether Mongo is a *store you place data in* is the
cluster-level path through DocumentDB's gateway, and there the answer is
no. A collection created through the gateway exists on one node only: the
catalog row and the tables are made on that node, the client gets success,
and nothing warns. A new collection is not synced, and indexes, users and
the TTL job are per node. Chapter 17 lists the eight items. Every change
proposed for them is **design**, and nothing is built. The supported use is
a document column in a table that is already synced and configured to
merge.

## The decision method, in one table

The table below is **derived**: every cell traces to a section above, and
nothing in it is a measurement, because no source compares the stores on
cost, latency or throughput. It answers one question per kind of data:
which setting, and what is given up.

| data | the setting | what it gives up |
|---|---|---|
| a row that must be consistent | stay in PostgreSQL; the table's commit level (Part 1) | nothing here; the cost is Part 1's |
| a blob read with its row, size well under 512 MB | `sync` (the default) | WAL volume and the leader's cache carry the blob to every node |
| a blob kept in the database and also in S3 | `copy` | storage twice; a DELETE leaves the object |
| a blob that must not be lost | `move` | writes fail while S3 is down; the dump holds only the marker |
| a blob whose writes must not stop for S3 | `quick` | a committed blob is lost if the node dies, or the spill directory is cleared, before S3's acknowledgement |
| a fact for analytics, from a committed row | `on_commit_clickhouse` | rows dropped past `clickhouse_queue`; deletes never arrive |
| a fact for analytics, from a producer | a `ch:` queue | a bad row stops the queue; memory only; duplicates |
| a document edited by several writers | a `jsonb` or BSON column with `merge` | a same-path write is refused; collections through the gateway are per node |

Three rules apply across rows. The marker means a `move` or `quick` table
is backed up as dump plus bucket. Nothing a DELETE does reaches S3 or
ClickHouse, so erasure is the application's in both. And nothing flows back
from either, so a choice of `move` is not undone by a setting: turning the
mode off leaves moved rows moved.

## Where the argument fails

- **No thresholds.** No source compares the four stores on cost, latency or
  throughput, and `39_s3_blob.sh` reports no per-operation timings. There is
  no size or age at which a blob *should* leave PostgreSQL, and the table
  above cannot supply one.
- **No tiering, and no watermark.** Nothing moves data between stores on a
  schedule or by age, and the one bucket rule that would do it by age
  deletes live data. The plan's phrase "the watermark" has no
  data-placement mechanism behind it in any source: the cluster has no
  watermark for placement.
- **No way back.** Nothing flows from S3 into PostgreSQL. No procedure undoes
  a `move` or migrates a table off a store.
- **Erasure is unanswered.** DELETE and TRUNCATE are not sent; a deleted
  row's blob stays until the application removes it.
- **Not built.** `ignore` mode; mounting the store with mount-s3, which
  needs FUSE that a container may not allow; installing RustFS from
  `ytctl`.
- **One store tested.** The suite runs against RustFS only. The backfill's
  safety rests on the store honouring `If-None-Match` and `If-Match`, and
  no other store was run.
- **The test is not stable.** Of the two runs of the same build read, one
  passed all 192 checks and one failed from case S4f on and hung.
- **Large blobs.** Tested to 10 MB replicated and 20 MB moved; the 512 MB
  and 1 GB ceilings are stated, not exercised.
- **Nothing on encryption, versioning or layout.** No source covers S3
  server-side encryption, object versioning, or the choice of region or
  bucket layout. KMS appears only as a reason the ETag is not used.
- **Mongo as a store is design.** The document column is shipped; the
  cluster-level MongoDB path is proposals only.
- **No `jsonb` against BSON.** No source weighs one against the other for a
  new table.

## What follows

Chapter 19 is what the cluster expects of DNS. Chapters 20 and 21 are the
consumer of this chapter's answer: `yt_llm()` writes PostgreSQL SQL,
ClickHouse SQL or a DataFusion script according to where the data lives,
so a wrong placement decision shows up there as a refusal: a statement over
a table this node does not hold whole is not run (chapter 20). Part 2 takes
the tables that stay in PostgreSQL and asks how their schema changes on a
running cluster.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution:

- `yt-cluster-lite/tests` (PolyForm Noncommercial): `topology/39_s3_blob.sh`
  (header and cases S1 to S29); nightly run `20261204-133615`, suites
  `topology-2` (`39_s3_blob.sh: PASS`, 192 passed, 0 failed) and `unit`
  (`state::s3::tests`, 79 passed); nightly run `20261204-175924`, suite
  `topology-2` (the same script failed and was stopped); `suites.tsv` of
  runs `20261204-175924`, `20261204-133615`, `20261204-080407` and
  `20261204-050027`; release notes 1.20.11.
- `etcd` (`etcds` crate): `clickhouse.md`.

Internal, read for mechanism and not reproduced: the server's S3
integration design and the decisions under it, the S3 module's constants,
the extension's BSON apply notes, and the gap list for the MongoDB API.

External: Amazon S3 API Reference, "Object" (the `ETag` element); Amazon S3
User Guide, "Configuring a bucket lifecycle configuration to delete
incomplete multipart uploads" (docs.aws.amazon.com, read 2026-12-05).

Earlier chapters this one refers to: Part 1 chapter 28; chapters 07, 10,
11, 12 and 17 of this part.

<!-- nav -->
*[&larr; 4.17 Documents: MongoDB API, `jsonb`, and commuting patches](17-documents-mongodb-api-jsonb-and-commuting-patches.md) &middot; [up: Part 4](00-part.md) &middot; [4.19 Service discovery: DNS &rarr;](19-service-discovery-dns.md)*
<!-- /nav -->
