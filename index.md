---
layout: default
title: "Articles"
---

# Solving CAP
[link](/cap/) 
**CAP: Consistency, Availability and Partition tolerance as per-table configuration - and what it costs.**
The theorem stands; what the book disputes is the habit of resolving the trade-off once, for a whole cluster, at design time, 
and then living inside that decision for the life of the system. 
All five parts are written - 101 chapters.

Earlier articles here now live in the book:
- **Schema Guard** - schema migration for PostgreSQL: [Part 2. SGE: schema in a cluster](/cap/2/)
- **RPPD** - Rust-Python-Postgres-Discovery, Python server functions next to the data: [4.02](/cap/4/02-server-functions-python-next-to-the-data/) - [4.05](/cap/4/05-cadence-circuit-breaker-traffic-shaper/)
- **ETCD** - etcd API v3 key-value store, queue with order and delivery guarantee: [4.06](/cap/4/06-etcd-api-v3-as-the-clusters-key-value-store/) - [4.08](/cap/4/08-key-to-queue-to-python-with-no-sql-on-the-way/)
- **Concurrent document modification** - commuting patches: [4.16](/cap/4/16-commuting-patches-the-row-change-that-blocks-nobody/) - [4.17](/cap/4/17-documents-mongodb-api-jsonb-and-commuting-patches/) ([first on Medium](https://medium.com/@v.krinitsyn/concurrent-document-modification-ea1b6e628e2d))
- **NoSQL document DB and SQL - Postgres DB** - a document is a column in a PostgreSQL table: `jsonb`, or DocumentDB's BSON reached by a MongoDB driver through its gateway: [4.17](/cap/4/17-documents-mongodb-api-jsonb-and-commuting-patches/) - [4.18](/cap/4/18-data-placement-postgresql-clickhouse-mongo-s3/)

# [Articles](https://vkrinitsyn.github.io)

## YT Cluster
[link](/yt/#yt-cluster)
**Every node accepts writes. On the Postgres you already run.**
Vanilla PostgreSQL plus an extension and a server process - no forked engine, no proxy in front, no managed-cloud lock-in - [dbinvent.com](https://dbinvent.com/)

Released - tested and ready: [![nightly end-to-end](https://apt.dbinvent.com/paks/nightly/badge.svg)](https://github.com/DBinvent/yt-cluster-lite/blob/main/tests/nightly/results.yaml)

**News, 2026-10-25 - under Jepsen,** the industry standard for data consistency testing, very picky and very aggressive by design: 51 findings, every one fixed and retested,
none critical from the first run on - [the findings](https://claude.ai/artifact/Dtu2vx8WUyNm19J8NBjRFH) by severity &middot; [the news](https://www.dbinvent.com/news/yt-cluster-under-jepsen)
- **No data transfer** - your database becomes a cluster node where it already sits; nothing is dumped, copied or migrated
- **No vendor lock** - remove the extension and you are back to a single plain PostgreSQL, with your data in place
- **No code change** - same SQL, same drivers, same extensions; a plain `COMMIT` is a cluster commit, with no PgBouncer and no explicit completion call
- **No dedicated master** - nothing to promote, so nothing to fail over; a RAFT-based coordinator arbitrates and assigns workers, and never becomes the bottleneck
- **Writes spread across every node** - transaction boundaries are derived at runtime (virtual dynamic partitioning), so disjoint writes land on different nodes
- **Synchronization as configuration** - per-table rules decide what is redundant, what is local, and how many nodes a commit waits for: `half`, `nodes>=N`, or asynchronous
- **Resiliency in three layers** - two-phase commit on the way in; self-healing after the fact, which re-reads, votes on and repairs a divergent copy; and a row, table or node nobody can vouch for is *blocked* rather than guessed
- **Software-defined topology** (AZ, zones, tiers) - replication scope and row placement are rules, rewritten online with no redeploy or downtime
- **MPP analytics** - Apache DataFusion planned against the declared topology, ClickHouse for columnar workloads; neither needs a copy of the data
- **Asking in plain language** - `yt_llm('...')` on a local model returns PostgreSQL SQL, ClickHouse SQL or a DataFusion script, chosen by where the data lives; the model sees the catalog, never a row ([how it works](/yt/llm.md))
- **A node is one container** - [`dbinvent/yt`](https://hub.docker.com/r/dbinvent/yt): PostgreSQL 18 with the extension and ytserv, set up from its environment; three writable nodes with Docker Compose in [Running in Docker](https://www.dbinvent.com/cluster/guide/docker)
- **One package, not a suite** - server functions ([RPPD](/rppd#rppd---rust-python-postgres-discovery)), etcd key-value, streaming and queue ([etcd](/etcd#etcd)) ship with the cluster, and it applies schema migrations with [Schema Guard](/cap/2/)'s library - the `sge` tool itself is an open-source package of its own

From 30 years of personal IT experience into **[30 pillars of the solution](/yt/pillars.md)** - what it solves, one line each.

Measured, not asserted: **1.7x the throughput (171%)** of PostgreSQL synchronous replication on a write-only load and **1.6x (162%)** on an 80/20 read/write mix, at equal replication scope. Full synchronous two-phase commit across every node costs more - it is there for the tables that need it, not the default.
[What replication actually costs](https://dbinvent.github.io/yt-cluster-performance.html) &middot; [Where Rows Live](https://dbinvent.github.io/where-rows-live.html) &middot; [CAP](/cap.md) &middot; [Asking in plain language](/yt/llm.md) &middot; [All about YT Cluster](/yt/)


## Decentralized Skills Exchange and Mutual Credit Network
[abstract](/qw/abstract.md#decentralized-skills-exchange-and-mutual-credit-network) &middot; [design](/qw/qw-design-faq.md) &middot; [knownby.work](https://knownby.work/)
**Skills confirmed by the people you worked with - found through friends of friends.**
A search-aware framework for discovering and appreciating developers across open source, startup and IT projects - without requiring money to change hands:
- **Verified skill reputation** - participants find each other through it
- **Signed contracts** - commitment to work, on record
- **Personal credit tokens** - contributions are compensated with them, denominated in time

## Tools

### Marg - MetaArgs for console Rust apps
[link](https://github.com/vkrinitsyn/marg) &middot; Rust: `marg = "0.4.0"`
Less application configuration: the connection to the database, and everything else stored in the database.

### Shims - sliding average
[link](https://github.com/vkrinitsyn/shim/) &middot; Rust: `shims = "0.1.0"`
Percentile and bucket size configuration for histogram calculation.

---
Other links [DBinvent](https://DBinvent.github.io)
