---
published: false
---

# 1.22 Changing the shape under load - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| The invariant is never two writers for a shard and never none; a placement change is a dual write with the old owner as sole committer | **shipped** - stated as invariant 1 of the topology design |
| The restriction is at group level: two nodes inside the owning group may both write if the configuration says so | **shipped** |
| Every shape change is a row in a replicated job table, with states, history, requester, approver and reason, read with SQL | **shipped** - the job layer, built in phases from 2026-10 |
| A job is requested from any node, so a restart or a leadership change resumes it | **shipped** |
| Approval happens only on the leader; a follower executes but never approves; a refusal is recorded with its reason | **shipped** |
| Locks are derived from the active job rows rather than kept in a second structure, with at most one active job per table | **shipped** |
| A cancel is allowed up to the flip and rolls back to the old owner; after a split's switch there is no undo and the inverse is a combine | **shipped** |
| The first version wrote the new rule up front, which moved nothing on a disjoint move: no holder outside the targets existed, the targets read empty, and the job flipped on "table is empty" | **tested** - the defect and its cause are recorded |
| Its early runs looked correct only because a separate log-gap defect made the targets pull the missed subterms by accident | **tested** - recorded as such |
| The move now keeps the rule in force until the targets hold the rows | **shipped** |
| Targets are derived from the placement map, so every member computes the same set | **shipped** |
| Until the flip the targets receive every write through the fan-out and never through the party | **shipped** |
| Each target fills from a live old holder range by range, replacing differing ranges in one local transaction, repeating every few seconds | **shipped** |
| The leader compares every target, then looks once more, then writes the new rule as a cluster transaction | **shipped** |
| A reference function returned "nothing" for both "this node holds it" and "no reference exists", so a leader holding no zoned table reported the table empty and handed ownership to a node with no rows | **tested** - with the live log line recorded |
| The replacement distinguishes "every holder answered and holds nothing" from "nobody could be reached": the first makes the flip free, the second leaves the move open | **shipped** |
| The backfill fired before the peer list was populated and every copy returned silently, making a skipped backfill indistinguishable from nothing to copy | **tested**; now it waits for the peer with a bound and says so if it never arrives |
| The copy's insert fired the table's replication trigger, re-sending copied rows to the nodes they came from, which answered duplicate key; a forty-row backfill applied one row | **tested** - forty duplicate-key failures logged on the source |
| The fix suppresses replication inside the apply transaction only, because a pooled connection left with triggers off would silently stop replicating later work | **shipped** |
| The same pass made the apply one transaction and one connection per chunk, from one connection per row | **shipped** |
| The specified flip signal could not be built: the applied mark is node-local and never travels on the wire | **tested** - verified by inspection and recorded |
| The signal chosen compares the repair's frames over the moving range, because content proves the rows are there while a position proves only that a sequence was processed | **shipped**, with the reasoning recorded |
| The incoming node is in the fan-out and out of the quorum denominator until the frames match | **shipped** |
| No data is deleted by a move unless purge is requested; old holders are detached by the routing itself and keep their rows | **shipped** - the owner's rule |
| A purge never deletes the last copy: a stale row goes only once a live holder in scope answers the same checksum, and a row no other node holds is kept and counted in the job's reason | **shipped** |
| A purge is refused while the table is moving, and a node purges nothing while a move is open there | **shipped** |
| Stale means a row on a node the routing does not place it on, or on a rejecting holder, the rows it does not own; an unsharded table in scope and a consuming mirror are not stale | **shipped** |
| A fill can lose a race with a write and carry a row back one version, and a write in the last moment before the flip can reach it unrepaired | **recorded** - known and not fixed; the repair finds it after the move |
| A split cuts the agreed order rather than stopping writers: writes to the moving tables are refused, work settles, a position is fixed once, and every node of the zone must be complete through it | **shipped** |
| Completeness through the position is observable because each ping carries the sender's contiguous mark | **shipped** |
| An earlier version took the position anew each tick, which under load the applying nodes never reached | **tested** - fixed by taking it once |
| At the switch each node installs its new identity, drops its log, seeds at the position, closes its jobs and restarts in its own process; the nodes that stay set their relay cursor at the same position | **shipped** |
| A split is refused unless the leader is outside the zone, both sides keep their minimum size, every node of the zone is up, and every routed table goes with it or crosses the relay every way it is written | **shipped** - a table held on both sides that never crosses is named and refused |
| A combine pauses both sides until the relay has carried no rows either way for a round past the settle | **shipped**; "drained" had to be redefined from "moved no position" to "carried no rows" |
| A group job with no upper link is approved by its own leader; otherwise one direct upper approves, reached through a regular node that relays to its leader | **shipped** |
| An upper answers only for a cluster it holds as a lower one, records its approval as a row, refuses while taking part itself, and a minute with no answer refuses the job | **shipped** |
| Participation locks live on each participating cluster, taken in zone-name order, all or none, released on the first refusal, with the holder named | **shipped** |
| Two jobs requested within ten milliseconds meet at the same first cluster and exactly one wins; the loser succeeds on retry | **tested** - the group-job suite |
| A participant asked again for the same job answers yes, which is what makes resumption work | **shipped** |
| Under faults - a target restarted mid-fill, a leader lost for a minute, a participant's leader lost, a node lost during a cut, a leader lost during a combine - every job resumes and ends with a reason and no lock left | **tested** - the fault suite, 155 checks |
| The job-layer suites pass at 41, 44, 49 and 54 checks; the placement move's live check passes 9 of 9, moving a table from one zone to two on six nodes with no row lost or duplicated | **tested** |
| Three of those nine assertions exist because the earlier test could not distinguish a real comparison from the empty-table shortcut | **tested** - stated as the reason they were added |
| A non-holder's log had a gap at every write it was not routed, which marked every synced table behind and, on a leader, refused every write | **tested** - fixed by recording a rows-dropped subterm as committed without rows and by fanning out the subterm without its rows |
| The origin skipped the fan-out whenever the party was the table's whole node set, so members outside it never heard of the subterm and a move's targets missed every write | **tested** - fixed; a scoped write now always fans out beyond its party |
| A node routed its own rows by its cluster's name rather than its own zone row, so a zone move never flipped | **tested** - fixed; self-routing takes the node's own zone row |
| The flip's request row is cleared locally, and two nodes of six were observed with it cleared while four still had it set | **tested** - recorded as still open, with the restart consequence |
| The configuration table had no unique constraint on its natural key and a node was observed holding two rows of one name, making the loaded value arbitrary | **recorded**; whether chapter 16's natural-key work closed it is an open question in this book |
| One stuck move in nine runs is unexplained | **recorded** - stated as unexplained rather than rounded away |
| With repair enabled, a widening move's new owners out-voted the old owner and the repair deleted its rows - zero of forty on the side that had them all | **tested** - fixed: the repair leaves a moving table's divergent rows alone and judges them after the flip |
| Nothing moves a large table: the fixtures move tens of rows | **recorded** - absent from the test estate |
| Once the secret store and transport security are on, a split is refused without them, and what a split does about keys is Part 3's subject | **shipped** as a refusal; the mechanism is out of scope here |
