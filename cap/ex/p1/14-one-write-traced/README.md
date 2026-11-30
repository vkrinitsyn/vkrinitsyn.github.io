# 14-one-write-traced - five stages, and the two that SQL cannot see

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a cluster of three or more nodes of your own, `psql` able to
reach each of them, and the encoded consistency level from the operator tool
in `CFG_TWO`.

**Chapter:** 1.14, *The write path, statement by statement*
**Supports:** §The five stages, and the sentence that closes it - "of the
19.50 ms the origin waits below, 11.34 goes on the first three stages, while
the transaction is still open and the client has not said `COMMIT` yet, and
8.16 on the commit itself."

## What it shows

One `UPDATE`, and every node asked what it saw and when. Three of the five
stages are observable on a party member with **nothing but standard
PostgreSQL**, which is why this example needs no product internals:

| Stage | How it shows |
|---|---|
| checkin | not visible from SQL - bracketed by the client's clock |
| `set_data` | the same |
| the modify fan-out | the row's new value becomes visible to the applying node's own open transaction |
| prepare | a row appears in `pg_prepared_xacts` on each party member |
| complete | that row disappears and the new value becomes visible to everybody |

The prepare stage is a catalogue view rather than a log line because it is
**PostgreSQL's own two-phase commit** - the chapter's point, arriving as the
reason this trace is possible at all.

So the trace has a gap in the middle, and the gap has a measured width rather
than a guess: what the client waited, minus what the watchers saw.

## How to run it

```sh
export NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
export CFG_TWO=...          # from the operator tool, never hand-written
./trace.sh
```

The watchers are **edge-triggered**: a row is recorded only when something
changes, so each node's table holds the transitions and not the polling.
`watch.sql` can also be run by hand on one node while somebody else writes.

## What to look for

- **Order first, numbers second.** On every party member the three events must
  be: amount changed, `PREPARED` appeared, prepared resolved. A node where the
  prepared row appears *before* the value changes is not doing what the chapter
  describes, and that is worth more than any timing.
- **The prepared window is the two-phase commit, timed.** Its width per node is
  prepare-to-complete, against the chapter's 3.05 ms and 5.11 ms in the
  remote-leader session.
- **Compare the client's three brackets against the chapter's split.**
  Everything between `t_begin` and `t_after_update` is the three per-statement
  stages; everything between `t_after_update` and `t_after_commit` is prepare
  and complete. The chapter's claim is that the **second is the smaller half** -
  8.16 ms against 11.34 - which is the opposite of what a reader expects from a
  two-phase commit, and the reason is that by commit time the data has already
  been sent and applied.
- **The gap in the middle is the measurement and not a defect of it.** The
  difference between what the client waited for the `UPDATE` and when the
  watchers saw the fan-out land is checkin plus `set_data` plus the local
  calls - 2.50 and 0.28 ms with a remote leader, plus whatever
  `ex/p1/14-local-socket-cost` accounts for. No SQL can see any of it, and the
  example subtracts rather than guesses.
- **Nodes that are not party members should show the value changing later, with
  no prepared row at all.** At `nodes=half` that is the asynchronous apply of
  the remaining members, and it is the one stage the client never waits for.
  Seeing it arrive after the client's commit returned is the clearest picture of
  what "the remaining members" means.
- **The clock offsets are printed first, and they bound everything after
  them.** Each node's `clock_timestamp()` is bracketed by the shell's own clock
  either side of the call, so the offset comes with an error bar. Two events
  whose timestamps differ by less than that bar are **not ordered** by this
  trace. The script prints the offsets and does not apply them, because
  correcting by an estimate hides how big the estimate is.
- **The watcher's loop works only because of a PostgreSQL detail**, and it is
  worth knowing: each statement inside a PL/pgSQL function takes a fresh
  snapshot under `READ COMMITTED`, which is the only reason a loop sitting
  inside one transaction can watch values change. A loop written with `now()`
  instead of `clock_timestamp()` would also have recorded one timestamp
  forever.

## What it cannot show

- No output is included: the authoring machine has no cluster, so nothing here
  was run for the book.
- **Two of the five stages are invisible to it**, and their cost is inferred by
  subtraction rather than observed. That is the honest limit of a trace built
  out of standard PostgreSQL, and the alternative - reading the daemon's own
  instrumentation - is what produced the chapter's figures.
- **Clock skew bounds it.** Three machines' clocks agree to within whatever
  they agree to, and on a 0.75 ms round-trip network the stages being timed are
  the same order of magnitude as the uncertainty. The offsets are measured and
  printed for exactly that reason, and a reader who wants ordering tighter than
  that needs a single clock, which means a single node, which is not the thing
  being traced.
- **One write, one transaction, one client.** It shows the shape and not the
  distribution: a single trace cannot say whether a stage is usually that wide.
  `ex/p1/14-statements-not-transactions` is the repeated-measurement harness.
- **It cannot attribute the prepared window to prepare and complete
  separately** on a node whose clock is only known to within the error bar, and
  the two are adjacent. The chapter separates them with its own instrumentation.
- The edge-triggered watcher can **miss a transition narrower than one loop
  iteration**. The loop has no sleep in it, so iterations are as fast as two
  queries allow, which is still not free: a fan-out and a prepare arriving
  within one iteration appear as a single row.
- It says nothing about where the **arithmetic** ran, which is the correctness
  fact the chapter says no timing will show. `ex/p1/14-value-not-delta` is that.

## Source

§The five stages, the per-stage costs and the 11.34/8.16 split are the
chapter's own. `pg_prepared_xacts`, `clock_timestamp()` against `now()`, and
per-statement snapshots under `READ COMMITTED` inside a function are documented
PostgreSQL - and the chapter's statement that the party members' transactions
are completed with PostgreSQL's own two-phase commit is what makes the first of
those a usable probe. The edge-triggered watcher, the clock-offset bracket and
the merged log are written for the book and are **derived** rather than
measured.
