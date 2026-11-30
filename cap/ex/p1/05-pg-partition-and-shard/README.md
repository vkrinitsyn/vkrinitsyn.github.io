# 05-pg-partition-and-shard - two kinds of partitioning, composed

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a three-node lab with the cluster running, and the operator tool
for one encoded rule value. The schema half runs on plain PostgreSQL.

**Chapter:** 1.05, *Partition the boundary the business already drew*
**Supports:** that the engine's declarative partitioning and the cluster's
placement are different mechanisms answering different questions, and that
composing them is ordinary rather than clever.

## What it shows

One table, partitioned twice, by two systems that do not know about each other:

- **Across nodes, by tenant** - the cluster's placement, written as a
  configuration row. It decides *which machines hold which rows*.
- **Within a node, by month** - PostgreSQL's own declarative partitioning,
  written as DDL. It decides *which file on that machine holds which rows*, and
  it is what makes dropping last year a metadata operation.

The example creates the partitioned parent and its monthly children, places the
whole thing by tenant, writes rows from every node, and then shows the two
answers side by side: the engine's `tableoid` for each row, and the cluster's own
answer about which nodes hold it.

Then it does the thing that makes the composition worth demonstrating: it
**drops a month** while writes continue, and shows that the placement rule is
untouched and no row of another month moved.

## How to run it

```sh
export NODE1=... NODE2=... NODE3=...
export CFG_SHARD="$(ytctl --encode-table-cfg ...)"      # placed by tenant_id
psql -v shard="$CFG_SHARD" -f schema.sql
./compose.sh
```

## What to look for

- **The two answers are about different things.** `tableoid` names a child table;
  the cluster's answer names machines. A reader who expects one to imply the
  other will mis-plan both.
- **Writes land locally on each node.** That is the point of placing by tenant:
  each node writes its own tenants, so the only cross-node work is replication
  (chapter 02's disjoint case).
- **Dropping a month changes nothing about placement.** The placement rule is on
  the parent and is expressed in terms of a column value, not of a child table,
  so monthly maintenance does not touch it.
- **What a declaratively partitioned table cannot do here.** The constraint
  chapter 21 records applies: indexes on the parent are not inherited by the
  cluster's copies in the way a single-node reader expects, and a unique key that
  does not include the partition key is refused by PostgreSQL itself. Neither
  limit is the cluster's, and both are worth meeting on a lab rather than in
  production.

## Source

Declarative partitioning is PostgreSQL's, as documented. The placement rule is
chapter 21's mechanism, written as the configuration row chapter 29 describes.
The composition claim - that the two features do not interfere - is the
chapter's, offered as the ordinary case rather than as a tested one; this example
is how a reader checks it on their own lab.
