---
published: false
---

# 1.28 Data flow: sources and destinations - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| The partition layout handler spawns, because the state-machine consumer is serial by default and an inline index scan would stall every cluster commit behind it | **shipped**, with the reason recorded |
| The analytics queue is bounded at ten thousand rows and drops rather than grows, so the sink can never apply back-pressure to the write path | **shipped**, with the reason recorded |
| A table declares what happens when a row commits and the cluster dispatches it, with no polling and no external change-capture process | **shipped** |
| Four configuration fields name four destinations: a stored function, the key-value surface, a queue, and the analytical store | **shipped** as fields - chapter 16 |
| The sinks fire on rows this node has locally committed, so the zone and shard rules have already filtered the stream | **shipped** |
| The services around the cluster stay cluster-level and are not partitioned again, because their input is already partitioned beneath them | **asserted** by the project as a design rule |
| Functions are stored in the cluster, versioned by checksum, bound to a table and a topic, given a queue and a priority, and invoked by the event | **shipped** - Part 2's subject |
| A function and the table it is bound to are rows in the same cluster, so no separate deployment can drift from the schema it reads | **derived** |
| A function that receives a committed row can query the whole cluster through the analytical engine, using the published partition layout | **design** - the surface is shipped, the engine is not |
| Committed rows are converted to JSON and posted to the analytical store's HTTP interface as a row-per-line insert | **shipped** |
| A node-level switch decides whether this node feeds the analytical store, so one node can be the feeder rather than all of them | **shipped** |
| The HTTP client is the one already compiled in through the remote-call stack, so the sink adds no dependency | **shipped**, with the reason recorded |
| An insert and an update both append, so a table needing only the latest version needs the right engine on the analytical side | **shipped** |
| A delete and a truncate do not travel at all, because there is nothing to append | **shipped** |
| A failed send is logged and never fatal, because the cluster transaction has already committed when it runs | **shipped** |
| The analytical store's own cluster definition is a configuration row: edited once, applied on every node without a restart, with the per-node outcome readable as written, unchanged, refused or off | **shipped** - built 2026-09-29 |
| The secret that goes with it lives in an encrypted configuration row | **shipped**; Part 3's subject |
| The cluster speaks the etcd protocol on its own port, so existing software can address cluster state and queues without a bespoke client | **shipped** |
| A queue prefix maps onto an analytical table, so a writer that only knows how to put a key can feed the analytical store | **shipped** |
| A software-defined system whose control plane needs a custom client has moved the deployment problem rather than solved it | **asserted** - the project's stated principle |
| Blob offload to object storage is built and tested against an implementation that is not the original service | **tested** |
| It is one-way: blobs go out, nothing flows back, and applications read through the store's API by the computed key | **shipped** |
| A blob is a byte column of a synchronised table; large objects are out of scope because they are not rows a synchronisation trigger sees | **shipped**, with the reason recorded |
| Each blob column has one of five modes, and the mode is the durability contract: ignore, sync, copy, move, quick | **shipped** for sync, copy, move and quick; **not built** for ignore, which needs its own change in the extension and in the row comparison |
| `quick` can lose a committed blob if the node is lost before the acknowledgement or a reboot clears the spill directory, and the result tickets record it | **shipped** behaviour, **recorded** as an accepted risk |
| `move` can leave an orphan object when a write rolls back after the acknowledgement; it is deleted ten seconds later only when every member reports no row of that key, no write of that key is under way, and the object is still the one this write sent | **shipped**, with each write naming itself on its object |
| The credentials are not settings: a setting names a secret and the keys never appear in a configuration value | **shipped**; Part 3's subject |
| The spill file is plain content on a filesystem that may be memory, so the directory is the database user's own, the file is removed after the acknowledgement, and the feature refuses to start if it cannot read back a test file | **shipped**, with the reason recorded |
| A size limit counts what is waiting and what is in flight, and the statement fails with a clear error rather than a file being dropped | **shipped** |
| The cluster publishes a partition layout with executable predicates and a plan header carrying the filter, ignored columns, source database, stability window and whether the dimension is plannable | **shipped** - chapter 19 |
| It publishes a placement surface naming which nodes can answer, with a flag saying whether that answer is authoritative | **shipped** |
| A planner that scans a node not holding the table reads the empty result as no matching rows rather than not here, and under-reports without a single error | **derived** - the project's own reasoning for the flag |
| The cluster never forwards data for someone else's query and never becomes a query router; distributed execution belongs to the engine | **asserted** as a deliberate division |
| The analytical path is for stabilised data only, which is why the stability window is published; the cluster can say when a cut is safe and cannot stop a caller from ignoring it | **shipped** for the publication, **asserted** for the constraint |
| The engine integration is analysis, partly superseded by the topology built underneath it, and the client is not in the distribution, so the binding stays inert | **not built** |
| Nothing in this chapter is measured | **recorded** as absent |
| The bounded queue discards rows under pressure, and this book cannot say how a consumer learns that it happened | **recorded** as a gap |
| An analytical copy is outside the reconciliation, outside the commit levels, and accumulates rows the transactional side has deleted | **derived**, and stated by the design as the application's problem |
