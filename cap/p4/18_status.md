---
published: false
---

# 4.18 Data placement: PostgreSQL, ClickHouse, Mongo, S3 - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read. Public: `yt-cluster-lite/tests/topology/39_s3_blob.sh` 1-60 (header
S1-S29, image `rustfs/rustfs:1.0.2`) and grep of S7h, S21, S28;
`nightly/logs/20261204-133615/topology-2.log` 599-834 (`39_s3_blob.sh: PASS
(904 s)`, `192 passed, 0 failed`), `unit.log` (`state::s3::tests`, 79 lines,
all `ok`), deb `yt-cluster_1.21.11`; `nightly/logs/20261204-175924/
topology-2.log` 306-620 (S4f FAIL `403 InvalidAccessKeyId`, 21 FAIL lines,
"still going after 60 min - stopped" in S24), deb 1.21.11; `suites.tsv` of
`20261204-175924`, `20261204-133615`, `20261204-080407`, `20261204-050027`
(39 is in the `topology-2` logs of `133615` and `175924` only; `080407` and
`050027` `topology-2` failed before reaching it); `release-notes/1.20.11.md`
1-60. `etcd/clickhouse.md` in full. Internal: `yt-cluster/s3.md` in full,
`yt-cluster/s3_dm.md` in full, `yt-cluster/bson.md` in full,
`yt-cluster/mongo-document.md` 1-40, `yt-cluster/osi_watermark.md` 1-15,
`yt-cluster/topology-todo.md` (grep watermark),
`ytserv/src/state/s3.rs` 39-127 (constants, `S3Cfg`, `STORE_SETTINGS`),
grep of `GRPC_MAX`, `on_commit_clickhouse`, `clickhouse_queue: 10_000`
(`ytserv/src/rmc.rs` 959). External: AWS S3 API Reference "Object" (ETag);
AWS S3 User Guide "mpu-abort-incomplete-mpu-lifecycle-config", read
2026-12-05. Book: `cap/p1/28` §"Blobs leave, and nothing comes back";
`cap/p4/11`, `cap/p4/12` (grep `yt_info('P')`), `cap/p4/17`.

## Status and scope

| Claim | Status |
|---|---|
| Part 1 ch. 28 already publishes the five modes, one-way rule, `quick` loss, orphan check, secret, spill directory | **derived** - `cap/p1/28-data-flow-sources-and-destinations.md` §Blobs leave |
| Blob offload shipped in 1.20.11 with `sync`, `copy`, `move`, `quick` | **shipped** - `release-notes/1.20.11.md` §New |
| `ignore` not built: the sync trigger sends the whole row, needs its own extension change | **not built** - `yt-cluster/s3.md` §Table settings; `s3_dm.md` 23 |
| Any S3 endpoint; the cluster is only its client | **shipped** - `s3.md` §Settings |
| `39_s3_blob.sh`, 29 cases S1-S29, on RustFS `rustfs/rustfs:1.0.2` | **tested** - script header; run `20261204-133615` `topology-2.log` 599-834 |
| Run `20261204-133615`, suite `topology-2`, build 1.21.11: PASS, 192 passed, 0 failed | **tested** - `topology-2.log` 833-834; deb in run dir |
| Same run `unit`: 79 `state::s3::tests`, all ok | **tested** - `20261204-133615/unit.log` |
| Run `20261204-175924`: S4f failed with `403 InvalidAccessKeyId`, later upload cases failed, stopped at 60 min in S24 | **tested** (a failing run) - `20261204-175924/topology-2.log` 364-513 |
| "multi-node cluster" (node count not stated) | **tested** - log "leader n5, writer n1, other n2" |

## Where each store is decided

| Claim | Status |
|---|---|
| Blob mode is the `blob` field of the table's module-`A` row; `ytctl --encode-table-cfg 'blob=photo:move,scan:copy'` | **shipped** - `s3.md` §Setting it up; release notes 1.20.11 |
| Column name optional with one `bytea` column | **tested** - S2g, run `133615` |
| No `blob` setting keeps `sync` | **shipped** - `s3.md` §Table settings; release notes 1.20.11 "`sync`: the default" |
| Module `B` rows: endpoint, bucket, region (`us-east-1`), secret, tmp_dir (`/tmp`), tmp_limit_mb (4096), tickets | **shipped** - `s3.md` §Setting it up; `s3.rs` `STORE_SETTINGS`; release notes 1.20.11 |
| Catalog rows default; a users database with any `B` rows has its own store, whole | **shipped** - `s3.md` §Setting it up; release notes 1.20.11 "in the catalog or in a users database for its own store" |
| Rows checked at the statement; effect within 2 s | **shipped** - `s3.md`; release notes 1.20.11 §Changed |
| Key in a setting refused without echo; login in endpoint refused; name UPDATE refused; non-leader write refused; missing row named in `yt_info('E')` | **tested** - S1, S1b, S1c, S1k, S1l, S1m, S1n, run `133615` |
| `yt_info('P')` says which nodes hold a table | **shipped** - as published in `cap/p4/12` line 52 (refer-back) |
| Node placement and store placement are independent | **derived** |
| ClickHouse decided by table flag or queue name | **shipped** - `etcd/clickhouse.md`; `ytserv/src/state/clickhouse.rs` (grep `on_commit_clickhouse`) |
| Mongo: a document is bytes in a column; decision is the column type | **shipped** - `bson.md` §1; `cap/p4/17` |

## The key, the marker, what is not sent

| Claim | Status |
|---|---|
| Key `<database>/<schema>/<table>/<column>/<pk>`, pk URL-encoded; composite in column order with `/` | **shipped** - `s3.md` §Upload, §Reading a blob; release notes 1.20.11 |
| Key text session-independent: ISO dates, UTC | **tested** - S19-S19e, run `133615`; `s3.rs` `KEY_SETTINGS` |
| Read is an S3 GET of the computed key; no lookup table, no pointer | **shipped** - `s3.md` §Goal, §Reading a blob |
| Refused: no pk, partitioned, key type outside `pg_catalog`, generated key; said in `yt_info('E')`, no trigger | **tested** - S18b, S18c, S26, S26a, S26b, run `133615`; no-pk refusal **shipped** (`s3.md`) |
| Partitioned refused because a row moving partitions leaves its object | **shipped** (reason) - `s3_dm.md` 17c |
| Empty key creates no object | **tested** - S26c, S26d |
| Key set by a later BEFORE trigger: fails if empty, unseen if not; triggers fire by name | **shipped** - `s3.md` §Upload |
| Same pk overwrites in place; no versions in the key; no bucket versioning used | **shipped** - `s3.md` §Upload ("a new value replaces the object"); **derived** for "no versioning used" |
| Marker: `NULL`, or one zero byte if `NOT NULL`, on every node | **tested** - S2e, S2f, S2h, S2i; S2k |
| `pg_dump` and a new node's copy carry only the marker; backup must include the bucket | **shipped** - `s3.md` §Upload |
| `copy`/`sync` keep the blob, so their dump is complete | **derived** - mode table |
| Restore with marker leaves object; `NULL` with no object makes zero-size object | **tested** - S16-S16e |
| `NOT NULL` column moved then `copy`: marker not sent over an object; single byte sent with none | **tested** - S20-S20c |
| DELETE/TRUNCATE not sent | **tested** for DELETE on `copy` (S7i); TRUNCATE **shipped** (`s3.md`) |
| Key change does not move the object | **shipped** - `s3.md` §Upload |
| UPDATE leaving the blob alone sends nothing | **tested** - S3b, S3c |
| `NULL` over moved blob is no change; empty with `''` | **shipped** - `s3.md` §Upload |
| INSERT of existing key sends nothing; ON CONFLICT decides | **tested** - S12-S12e |
| UPDATE to a key already there sends nothing | **tested** - S27-S27b |
| No erasure procedure | **shipped** (gap) - `s3.md` §Upload |
| `move`/`quick` UPDATE risks; insert only or update from `NULL` recommended; `copy` free of both | **shipped** - `s3.md` §Upload |
| Savepoint rollback over a synced write fails at COMMIT, `0A000`; object removed | **tested** - S12f-S12k; SQLSTATE from release notes 1.20.11 §Changed (**shipped**) |

## Bucket rules and backfill

| Claim | Status |
|---|---|
| Large `move` uploads in parts; failed multipart aborted | **tested** - unit `a_large_upload_that_fails_is_refused_and_the_parts_aborted`, `a_large_file_goes_in_parts_and_is_completed_and_read_back`; S2l (20 MB) |
| A cancelled statement can leave parts; set an incomplete-multipart rule | **shipped** (advice) - `s3.md` §Upload |
| AWS: `AbortIncompleteMultipartUpload`, `DaysAfterInitiation`, recommended for cost, deletes no objects | **asserted** (product docs) - AWS S3 User Guide page above |
| Do not set an age rule: the path is the live path | **shipped** (advice) - `s3_dm.md` 6 (reason only) |
| Rollback cleanup is the server's: S3f/S3g, S17, S21, S22 | **tested** - run `133615` |
| Backfill in small batches, no row lock, marker only if row unchanged | **tested** - S9, S25; `s3.rs` `OLD_BATCH` = 4 |
| `If-None-Match`; same content clears; other content waits write time + timeout + 30 s and every member; then `If-Match` | **tested** - S24-S24k; `s3.rs` `STALE_MARGIN` 30 s; unit `an_old_rows_file_is_sent_where_nothing_is_and_left_where_another_object_is` |
| A row that cannot go waits 1 s doubling to 60 s; `yt_info('E')` says why | **shipped** - `s3.md`; `s3.rs` `RETRY_FIRST`/`RETRY_MAX` |
| Rescan 30 s doubling to 1 h; missed row found later | **tested** - S23e-S23g; unit `a_columns_old_rows_are_looked_at_again_after_a_wait_that_doubles`; `s3.rs` `RESCAN_FIRST`/`RESCAN_MAX` |
| Mode off leaves moved rows; on again looks at once | **tested** - S23-S23c; S14 |
| Risk: a store ignoring the headers, or a held transaction, can lose the newer blob | **shipped** (stated risk) - `s3.md` §Upload |
| Only RustFS tested | **tested** - script `S3_IMAGE` |

## Size

| Claim | Status |
|---|---|
| No cluster limit; 1 GB for `move`/`quick` (PostgreSQL `bytea`) | **shipped** - `s3.md` §Upload |
| ~512 MB for `sync`/`copy`: hex at twice the bytes, hex text held to 1 GB, statement error | **shipped** - `s3.md` §Upload (`output_canonical`) |
| gRPC limit 5 GB, above tonic's 4 MB default, finite so a peer cannot force unbounded buffering | **shipped** - `s3.rs` `GRPC_MAX`; `s3_dm.md` 8 (reason); release notes 1.20.11 §Changed |
| `tmp_limit_mb` 4096; counts waiting and in flight; statement fails, no file dropped | **shipped** - `s3.md` §Upload; Part 1 ch. 28 |
| 10 MB on `sync` and `copy`, every node, byte for byte, no divergence | **tested** - S11-S11h |
| 20 MB on `move` in parts | **tested** - S2l-S2n |
| Above that untested | **shipped** (gap) - `s3.md`; release notes "tested to 10 MB" |
| `RETAIN_MAX` 20,000 records, not bytes | **shipped** - `s3.md` §Upload |
| "does not bound the memory large rows take"; `move`/`quick` keep the blob out of WAL and cache | **derived** - `s3.md` §How it works ("the blob never enters the WAL") |
| Rolling upgrade from a 4 MB node: no row over ~2 MB | **shipped** - `s3.md` §Upload |

## Tickets

| Claim | Status |
|---|---|
| Queue `/q/s3:database.schema.table/p/<key>` | **shipped** - `s3.md` §Ticket |
| `copy`/`move` one `complete`; `quick` `received` then `complete`; rollback none | **tested** - S5i, S5j, S5k |
| Ticket fields (destination, source, column, pk, origin size/SHA-256, time_sec, result) | **shipped** - `s3.md` §Ticket |
| `identical` by SHA-256 vs store report; read back if none | **tested** - unit `a_store_that_reports_another_checksum_is_not_identical`, `a_store_with_no_checksum_is_read_back_and_hashed` |
| AWS: ETag may or may not be MD5; not for multipart, SSE-C, SSE-KMS | **asserted** (product docs) - AWS S3 API Reference "Object" |
| Off until `tickets` is on | **tested** - unit `a_ticket_is_put_for_the_blobs_table_only_when_tickets_are_on` |
| At least once; key is digest of table, column, pk, state | **shipped** - `s3.md` §Ticket |
| Memory only; restart of dispatcher's node loses tickets; ask S3 to be sure | **shipped** - `s3.md` §Ticket |
| Bridge can forward to HTTPS | **shipped** - `s3.md` §Ticket; chapter 10 |

## ClickHouse and Mongo

| Claim | Status |
|---|---|
| Sink: `on_commit_clickhouse`, `clickhouse_queue` default 10,000, drops oldest | **shipped** - `ytserv/src/rmc.rs` 959; as published in `cap/p4/11` §The sink drops (refer-back, where it is tested) |
| `ch:` queue: `ch:analytics.events` -> `analytics.events`, HTTP `JSONEachRow`, no consumer | **shipped** - `etcd/clickhouse.md` §The queue name is the target |
| Cargo feature `clickhouse` off in the crate, on in YT Cluster's default build | **shipped** - `etcd/clickhouse.md`; `cap/p4/11` (ytserv default feature) |
| Dispatcher = first producer's node; bad row blocks; no retry timer; no size limit; memory only; at least once | **shipped** - `etcd/clickhouse.md` §Delivery, §Which node inserts |
| `ReplacingMergeTree` removes duplicates at a merge ClickHouse does not schedule on request | **asserted** (product docs) - as cited in `cap/p4/11` |
| DELETE never sent, UPDATE a new row, nothing reads back; outside Part 1's guarantees | **shipped** - `cap/p4/11` §Insert-only; `cap/p1/28` §Where the argument fails |
| Document is `jsonb` or BSON bytes in a PG column; three BSON functions; keys sorted, `_id` first | **tested** - as published in `cap/p4/17` §Three BSON functions (runs `20261204-133615`, `20261204-050027`); `bson.md` §1-2 |
| Collection through the gateway exists on one node only; not synced; indexes, users, TTL per node | **shipped** (gap) - `mongo-document.md` items 1-3, 6, 7 |
| All proposed fixes are design, nothing built | **design** - `mongo-document.md` §Sources line |

## Decision method and limits

| Claim | Status |
|---|---|
| The decision table | **derived** - every cell from the rows above; no measurement |
| No source compares stores on cost, latency, throughput; no per-operation timings in `39_s3_blob.sh` | **derived** - sources read; log shows only suite time 904 s |
| No tiering; no data-placement watermark in any source | **derived** - `osi_watermark.md` is about source review, not placement; `topology-todo.md` watermark is node catch-up, **not built** |
| No path back from S3 | **shipped** - `s3.md` §Goal |
| mount-s3 (FUSE) and `ytctl`-installed RustFS not built | **not built** - `s3.md` §Goal, §Settings; `s3_dm.md` 20, 22 |
| Nothing on SSE, versioning, region or layout | **derived** - sources read |
| No `jsonb` vs BSON comparison | **derived** - sources read |
| `yt_llm()` dialect by data location (ch. 20-21) | **design**/plan - `cap/PLAN.md` §4 Part 4 row 20 (refer-forward) |

## Dropped from the outline

- BSON memory loop (RSS 25.4-25.6 MB, ~26,000 documents/s): no run log read;
  `cap/p4/17` already tags it **asserted**. Not printed.
- "BSON columns not wired into the merge path" (`bson.md` §6): stale against
  release notes 1.20.6 and `cap/p4/17`; not used.
- Options not taken, "advised" alternatives, the first version's row lock,
  the age rule "first agreed then dropped": decision log and history (R4,
  current-only rule); only the behaviour and its reason are kept.
