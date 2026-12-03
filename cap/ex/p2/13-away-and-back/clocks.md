# The six clocks of a roll, and where each one is

No document collects them. The collection is **derived**: each interval is
stated in `yt-cluster/sge_worker.md` where it matters, and the worker's own
constants in `ytserv/src/state/sge_worker.rs` carry the same six values. The
constant names and their doc comments are the authority for this table; the
right-hand column is what to watch when one of them is the reason nothing seems
to be happening.

| interval | constant | what it bounds | what it looks like |
|---|---|---|---|
| 5 s | `TICK` | each node re-reads its own `yt:` rows, told by the trigger or not | a row written while a node's `ytserv` was down is picked up within 5 s of it returning |
| 30 s | `AWAY_WAIT` | the cluster worker waits for a node that does not answer, for a quick restart, before taking the next one | a roll that pauses for half a minute and then moves on without the absent node |
| 30 s | `ZIP_STALL` | a node that stops sending an archive mid-transfer is dropped and another is asked; with none sending for 30 s the node's row fails and the roll halts | only on a zip or folder source, and it ends as a halt, not as a wait |
| 60 s | `UNRUN_SHOWN` | how long a node that could not even write its row keeps answering with that failure | the halt reaching the request row in the database's own words - `ex/p2/13-halt-written/` |
| 15 s | `LEAD_CHECK` | how often a leader asks every node about a roll no worker holds: it picks up a retry here, and turns a `halted` row done once every node is done | a row set back by an operator that starts moving a quarter of a minute later |
| 10 min | `CHECK_LIMIT` | a cross-node plan, snapshot or dump has its own limit; **a roll has none** | a check that ends `yt:failed` after ten minutes, where a roll would simply still be `rolling` |

Two more constants in the same file bound the worker's own polling rather than
the roll, which is why the chapter's six do not include them. They are
**shipped** and worth knowing when reading a log:

- `POLL`, 2 s - how often a running roll asks the nodes.
- `RPC_MS`, 3000 - one call to a peer, connecting included.

## The one that is not a clock

**A roll has no deadline.** A migration can take hours, so a script that never
ends keeps the roll `rolling` indefinitely. **Shipped**, `sge_worker.md`
section 7, which also gives the only way to end one, on the node running it:

```sql
select pg_terminate_backend(pid)
  from pg_stat_activity
 where application_name = 'sge-roll';
```

The script then fails and the roll halts - so ending a stuck script is a
decision to halt the roll, not a way to skip past it.

## What none of these is

None of the six is a measurement. They are the intervals the worker waits, not
what a roll costs: no source publishes a per-node duration, a node-to-node
handoff interval, or how either scales with node count. That is the chapter's
own statement, and this directory does not improve on it.
