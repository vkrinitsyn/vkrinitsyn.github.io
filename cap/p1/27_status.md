---
published: false
---

# 1.27 Infinite DML: writing rows this node does not hold - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| The whole design is analysis and architecture with no code, revision fourteen, decided in review on 2026-10-16 | **not built** - stated by the source document |
| The exception to "not propagated means not readable" is a write, not a read; the copies serve the insert-read-modify-read pattern within a short window and nothing else | **design** |
| A foreign insert into the native table answers an error naming the owner and either the setting to turn on or the view to write through | **design**, planned as the first phase |
| An update or delete of a foreign row matches nothing, by design | **design**, and recorded as "won't work anyway" |
| Today that refusal has no SQL state of its own, so clients see a lost connection | **shipped** state, recorded as the defect the first phase fixes |
| The new codes are in a vendor class that cannot collide with the database's own | **design** |
| One view is the name the application writes for own and foreign rows alike; own rows pass through as a plain wrapper | **design** |
| Routing is decided from the node's shard map, cached in the backend and refreshed on change, so it costs no extra call; a stale map is caught by the server's own check and answers a serialization failure, and the retry routes correctly | **design** |
| The view carries the native table's column defaults explicitly, because an insert through a view fills omitted columns from the view's defaults | **design**, with the reason recorded |
| Three settings live in the table's configuration row and replicate with it: the flag, a timestamp column of the native table, and a number of seconds | **design** |
| The flag is refused without the other two, by the operator tool and by the server, and the column check belongs to the server because the tool cannot see the table | **design**, with the division of labour recorded |
| A schema change that drops or retypes the timestamp column turns the feature off, and foreign writes name the reason again until the configuration is fixed | **design** |
| A null in the timestamp column counts as expired | **design** |
| The local objects live in their own schema so the cleanup can drop nothing outside it | **design** |
| The copies' parent is empty by construction, with a constraint that cannot hold and is not inherited; reading it reads every copy | **design** |
| Indexes are not inherited, so each copy gets the primary key, the unique indexes and an index on the timestamp column, which makes the expiry check one lookup | **design** |
| Foreign keys are not copied, because they are checked at the owner | **design** |
| A copy carries no triggers, so it never replicates and the native table's triggers never run on it | **design** |
| The native table holds only owned rows and the copies only foreign ones; an ownership change purges copies of keys this node now owns, locally, with nothing to synchronise | **design** |
| Object names are recorded in configuration rather than composed and parsed, because a composed name is ambiguous and identifiers are capped at sixty-three bytes | **design**, with the reason recorded |
| The application is granted the view and the function; the parent and the copies are granted to nobody, which is what keeps writes off them | **design** |
| Swapping the view for each copy table cannot work, because replacing a view takes an exclusive lock while a writer on the view holds a row-exclusive lock until its transaction ends, so a writer would wait on itself | **derived** - the reason revisions eleven to thirteen were dropped |
| In those revisions writers had to bounce with a serialization failure on every copy creation | **recorded** |
| Partitions fail the same way, because attaching one takes an exclusive lock on its parent | **derived** |
| The settled design has one parent that joins the view once, with copy tables joining the parent as inherited children under a lock that conflicts with neither readers nor writers | **design** |
| The view therefore changes exactly once in its life, costing one serialization failure per view for the writers in flight at that moment | **design** |
| Afterwards a writer needing a new copy waits on a per-view mutex instead of bouncing, and sees the new table at once because the planner takes children from the catalogue rather than the snapshot | **design** |
| Prepared statements re-plan on the change by themselves | **design** |
| The same mutex serialises the parent's first join, the drops and the rebuild after a schema change | **design** |
| The pull replaces a row lock with a copy, because there is no local row to lock and PostgreSQL rejects locking a union | **design**, with the reason recorded |
| The specification is an array of column, operator, value and type conditions, with equality, membership and a half-open range | **design** |
| The shard column must be among the conditions with equality or membership, so the owners can be identified | **design** |
| No SQL text reaches the owners: columns are checked against the catalogue, types resolved, identifiers quoted, values bound as parameters and cast at the owner in its own session, so an ISO date reads the same under any date style | **design** |
| The specification format belongs to the server, so it can gain operators without a new extension version | **design** |
| The call returns how many rows it pulled, how many were already here, or zero | **design** |
| Rows already here are not pulled again, because a stale copy is caught at the update | **design** |
| A pull over the cluster's limit fails whole and inserts nothing, because a partial copy would read as the whole set to every later call | **design**, with the reason recorded |
| The copies are held for the caller's transaction with a share lock, so none can be dropped while it runs | **design** |
| Under repeatable read or serializable the call is refused inside a transaction block, because the snapshot is older than the copies; on its own it works and the next transaction sees the rows | **design**, stated as a limit |
| Conflict handling is unavailable through the view, because PostgreSQL does not support it with instead-of triggers; an upsert becomes a pull, then an update or an insert, and a losing insert fails as a duplicate from the owner | **design**, resting on a documented database limitation |
| A stale copy is caught at the write by the owner's compare-and-set, and the server refreshes the copy before the failure reaches the client | **design**, over a **shipped** refusal code |
| A copy table takes new rows for the configured seconds after its creation; an update moves a row's image into the current copy; a copy is dropped whole once its window is over and its newest timestamp is older than the configured age | **design** |
| There are no row deletes and no vacuum | **design** |
| The drop takes an exclusive lock on that copy only, so it waits for every transaction holding it, and a transaction keeps every copy it wrote, pulled or read until it ends | **design** |
| The drop runs with a short lock timeout and is retried, so a statement meeting a pending drop waits at most that long and then reads the parent without that table | **design** |
| The drop is allowed only in the shadow schema and only for tables recorded as that view's | **design** |
| Normally at most two copies exist per view | **design** |
| A copy can be stale for reads while it lives, because this node is not an owner and receives no later changes; writes are always checked at the owner | **design**, and stated as the feature's bound |
| The leader admits a forwarded entity whose party is the key's owners, sized over the owners only | **design** - chapter 19's party with a different source of membership |
| For such an entity the leader skips its own stale-copy check, because the owner's compare-and-set validates instead | **design** |
| A pull is a plain read at the owners: no entity, no party, nothing logged | **design** |
| The recovery path, the commit-time sinks and the reconciliation all skip rows this node does not hold | **shipped**, and the reason chapter 23's repair never sees a copy |
| Thirteen earlier revisions were dropped, each failing because the application would have to know something, the row count or returned row would be wrong, or a lock would wait on itself | **recorded** - the source document's own list |
| An autonomous forward of a single statement and a routing proxy in front of the nodes stay possible as separate tools | **recorded** as possible, **not built** |
| Mirrors, shard-key moves and offline pinned owners are open questions, and a shard-key move is refused outright in the first version | **recorded** as open |
| Nothing in this chapter is measured | **recorded** - the phases name test criteria and no numbers exist |
