# Part 1. Solving CAP - a practical guide

*[the part page and its annotation](p1/00-part.md) &middot; [the book index](book.md) &middot; [Русский](ru/part1.md)*

## Contents

| | Chapter | Text | Examples | Figures | Sources | RU |
|---|---|---|---|---|---|---|
| 1.01 | [The theorem, and the trap](p1/01-the-theorem-and-the-trap.md) | full | 2/0/2 | 5/5 | yes | yes |
| 1.02 | [The workload is already partitioned](p1/02-the-workload-is-already-partitioned.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.03 | [Consistency, from the observer's side](p1/03-consistency-from-the-observers-side.md) | full | 4/0/4 | 5/5 | yes | yes |
| 1.04 | [Availability is a service level, not a letter](p1/04-availability-is-a-service-level-not-a-letter.md) | full | 5/0/5 | 4/4 | yes | yes |
| 1.05 | [Partition: the boundary the business already drew](p1/05-partition-the-boundary-the-business-already-drew.md) | full | 5/0/5 | 4/4 | yes | yes |
| 1.06 | [Transactions are not about money](p1/06-transactions-are-not-about-money.md) | full | 5/0/5 | 4/4 | yes | yes |
| 1.07 | [The schema is not a suggestion](p1/07-the-schema-is-not-a-suggestion.md) | full | 5/0/5 | 4/4 | yes | yes |
| 1.08 | [Where eventual consistency stops being fine](p1/08-where-eventual-consistency-stops-being-fine.md) | full | 5/0/5 | 4/4 | yes | yes |
| 1.09 | [The bill for avoiding it](p1/09-the-bill-for-avoiding-it.md) | full | 5/0/5 | 4/4 | yes | yes |
| 1.10 | [Not in the application](p1/10-not-in-the-application.md) | full | 3/0/3 | 3/3 | yes | yes |
| 1.11 | [A node is a PostgreSQL you already have](p1/11-a-node-is-a-postgresql-you-already-have.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.12 | [No single entry point: RAFT, terms, subterms](p1/12-no-single-entry-point-raft-terms-subterms.md) | full | 4/0/4 | 4/4 | yes | yes |
| 1.13 | [Roster, membership, rank](p1/13-roster-membership-rank.md) | full | 3/0/3 | 3/3 | yes | yes |
| 1.14 | [The write path, statement by statement](p1/14-the-write-path-statement-by-statement.md) | full | 4/0/4 | 4/4 | yes | yes |
| 1.15 | [The read path, and what 'eventual on read' costs](p1/15-the-read-path-and-what-eventual-on-read-costs.md) | full | 3/0/3 | 3/3 | yes | yes |
| 1.16 | [Consistency as configuration](p1/16-consistency-as-configuration.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.17 | [Choosing a level per table](p1/17-choosing-a-level-per-table.md) | full | 3/0/3 | 2/2 | yes | yes |
| 1.18 | [Speedup: local leader, node 0, cluster WAL, HPC](p1/18-speedup-local-leader-node-0-cluster-wal-hpc.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.19 | [Virtual dynamic partitioning](p1/19-virtual-dynamic-partitioning.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.20 | [Zones, tiers and the shape as data](p1/20-zones-tiers-and-the-shape-as-data.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.21 | [Sharding, and placement you can plan against](p1/21-sharding-and-placement-you-can-plan-against.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.22 | [Changing the shape under load](p1/22-changing-the-shape-under-load.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.23 | [Divergence, and how a copy is repaired](p1/23-divergence-and-how-a-copy-is-repaired.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.24 | [Two-phase commit, and when it earns its price](p1/24-two-phase-commit-and-when-it-earns-its-price.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.25 | [Nine defects and 231 passing tests](p1/25-nine-defects-and-231-passing-tests.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.26 | [Hierarchy: the key to limitless](p1/26-hierarchy-the-key-to-limitless.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.27 | [Infinite DML: writing rows this node does not hold](p1/27-infinite-dml-writing-rows-this-node-does-not-hold.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.28 | [Data flow: sources and destinations](p1/28-data-flow-sources-and-destinations.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.29 | [Operating it with SQL, and proving it](p1/29-operating-it-with-sql-and-proving-it.md) | full | 4/0/4 | 3/3 | yes | yes |
| 1.30 | [Conclusions, and the parts that follow](p1/30-conclusions-and-the-parts-that-follow.md) | full | - | - | yes | yes |

*Examples: written / tested / total. Tested is run against the thing it is about - a check that runs in CI, or a run on a real cluster. An example written for a lab nobody has is written and not tested. Figures: drawn / total.*

