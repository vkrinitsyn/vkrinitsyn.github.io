---
published: false
---

# 1.05 Partition: the boundary the business already drew - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| The business boundary exists before the database is chosen, and the unit of work and the unit of ownership are the same noun | **asserted** - the author's position, from building these systems. Chapter 02 supplies the procedure a reader can use to test it on their own schema rather than accept it |
| The boundary is findable from the catalog by following foreign keys to their parentless roots and ranking by arrivals | **derived** - it follows from how a relational schema encodes ownership, and the query is in this chapter's examples. It is not a measurement, and it fails on a schema with no foreign keys, which the text says |
| Every table is entity-local, reference or cross-boundary, and the three need different agreement widths | **asserted** as a classification, and the differing widths are **shipped**: they are the per-table consistency fields of chapter 17 |
| Reference tables need the widest agreement and are the cheapest to give it to, because they are almost never written | **derived** from the two facts either side of it; the write rates are a property of the schema, not of this system |
| Global uniqueness, a shared quantity and a shared dictionary cross the boundary by nature | **established** - each follows from the definition of the constraint rather than from this system's behaviour |
| PostgreSQL declarative partitioning and cluster sharding are different mechanisms that compose | **established** - PostgreSQL's own documentation for the first, this project's configuration surface for the second |
| Zone, tier and the rule against writing a table upward across the tier rank | **shipped** and **tested** - write-path enforcement, one passing case in the topology suite, and the configuration chapter 01's headline table ran under |
| Row-level shard configuration: partition groups, a hash, range, list or owner key, virtual and physical modes, membership resolved from the live peer set | **design** - the two configuration fields exist on a table today as booleans with nothing behind them, and no code path filters rows by shard or zone membership. The design is written; virtual mode is the proposed first step because it leaves the replication path untouched |
| A shard set with redundancy above zero is a fault-tolerance structure before it is a capacity one | **asserted** - the author's reading of claim 14, and it describes the physical mode above, which is design. The analogy to RAID 5 is an analogy |
| Growth is flat inside boundaries and vertical by aggregation where they stop | **asserted** - the shape of the claim; chapter 26 builds the vertical half and chapters 19 to 22 the flat half |
| The three failure cases: a global graph, a single contended resource, a boundary of the wrong size | **asserted**, and offered as the limit of claim 2 rather than as a defect in it |
