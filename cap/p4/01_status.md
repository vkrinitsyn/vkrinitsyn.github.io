---
published: false
---

# 4.01 The glue moved into the database - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| Six services commonly sit beside a production PostgreSQL - a function runtime, a cache, a queue, a secret store, an analytics engine, a service registry | **asserted** - the chapter's own framing, not a measurement. The named products are examples, not an inventory of anyone's estate |
| The cost of each is a second place where a thing can be true | **asserted** - the argument Part 1 ch. 09 and 10 made for one narrower case |
| Five of the six move inside, and the sixth becomes expectations about DNS | **shipped** for the five as subsystems; the DNS claim is **recorded** and carried by ch. 19 |
| The cluster's consensus arbitrates writes to tables, and the key-value and queue surface does not use it | **shipped** - `etcd/agent.md` §What it is, stated as the subsystem's own design |
| Replication of keys is a broadcast, last write a node receives wins, no revisions, a watch starts from now, `compact` is a no-op | **shipped** - quoted verbatim from `etcd/agent.md` §What it is and §Supported API |
| The store is memory only; `data_dir`, `wal_dir`, `snapshot_count`, `heartbeat_interval` and `election_timeout` are accepted and ignored | **shipped** - `etcd/agent.md` §What it is |
| A node starting loads the keys of the first peer that answers; a cluster that stops entirely starts empty | **shipped** - same source |
| Delivery is at least once | **shipped** - two of the subsystem's own listed gaps, from different directions (the down-timeout case and the approval-release case) |
| A forwarded message cannot be acknowledged on the dispatcher's node, so it stays in memory and that queue is never reapable | **shipped** as behaviour, **recorded** as a gap by its own source (`Queue::put`, the `from_peer` branch) |
| Without a peer token a client that sets the peer header can pass for a peer | **shipped** - `etcd/agent.md` §Known gaps `[coord]` |
| Without an embedder's leader nothing fences two leaders across a split, and both lease and lock lists stand after it heals | **shipped** - same source. That Part 1's cluster supplies that leader is **derived**, and needs its own test before it is claimed as closed |
| `etcds` is an etcd v3 API server and any etcd v3 client talks to it unchanged | **shipped** - `etcd/agent.md`, with `.github/proto-compare.sh` failing on any difference from etcd's own proto files |
| Several calls answer and do nothing - `compact`, `defragment`, `move_leader` - and `Election` answers unimplemented | **shipped** - `etcd/agent.md` §Supported API |
| `rppd` is an extension plus a service; the trigger notifies on insert, update and delete; the function receives `DB`, `TOPIC`, `TABLE`, `TRIG` and up to three trigger columns | **shipped** - `rppd/README.md` §§Overall architecture, Python samples |
| Mastership is won by writing a row, not by an election | **shipped** - `rppd/README.md` §Overall architecture, quoted verbatim |
| Only the master runs scheduled jobs, and a new master does not fire the jobs it missed | **shipped** - same source |
| A handover therefore has a window in which a scheduled job does not run at all | **derived** from the two rows above. Not measured, and the window is not bounded anywhere - a candidate for ch. 05 |
| Selecting the row by id in an `INSERT` trigger can find nothing, and the documented workaround is to sleep a second | **shipped** as the caveat; the sleep is **recorded** as inadequate and owed a better answer by ch. 02 |
| `etcds` runs standalone or embedded, and both the cluster's server and `rppd` embed it | **shipped** - `etcd/agent.md` §What it is |
| These are Rust binaries with no JVM | **shipped** - pillar 30 |
| The four-contract table (tables, key-value, queue, functions) | **derived** - every cell traces to a row above or to Part 1, but the table as an artifact is this chapter's synthesis and has not been reviewed against the code as a whole |
| Settings are rows, jobs are rows, status is a `select`, and this extends from the cluster to `rppd` | **shipped** for the cluster (pillar 22, Part 1 ch. 29); **shipped** for `rppd`'s functions and schedules as rows in its own tables |
| A built-in queue with a proprietary API would cost a team every language binding it does not have | **asserted** - the chapter's reasoning for why the etcd API choice matters |
| The no-SQL-on-the-way latency claim | **deferred** to ch. 08, where it is measured. This chapter asserts nothing about it |
| A durable replayable log is not provided, and the bridge of ch. 10 is the answer rather than the built-in queue | **shipped** as a design position; the bridge itself is carried by ch. 10 |
| A coordinated full restart returns an empty store and whatever was in it must be rebuilt by whatever wrote it | **derived** from the memory-only design. No operating procedure for it exists in any source read for this chapter - **not built** |

Three rows above are the ones to watch, and `cap/VERIFY.md` should carry them:
the two-leader fencing that is **derived** rather than tested, the unbounded
master-handover window, and the absence of any documented procedure for a
coordinated full restart of the key-value store.
