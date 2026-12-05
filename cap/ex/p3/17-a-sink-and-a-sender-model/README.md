# 17-a-sink-and-a-sender-model - rows filed and held back, then one message per channel, retried per channel

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no server, no database and no network. It was run on
the authoring machine on 2026-12-04, and the output shown is its real output
from that run. It models a sink that files alerts as rows, holds a repeat
back for a window and resolves on a clear - the part the chapter calls
shipped - and a sender laid on top of it with a group wait, a route by
class, one message per channel, a retry per channel and a mark on the row
once it is sent - the part the chapter calls design. Its times are ticks of
its own, its channels are two of its own, `oncall` and `ops`, and its window,
group wait and retry cap are its own small numbers, not the cluster's. It is
evidence about the argument, not about `ytserv`, and the sender models a
design nothing implements.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.17, *Notifications*
**Supports:** the sections *The floor: a node-local table that never fails
its caller* - log first, and a row that cannot be written a second log line,
not an error; *Filing deduplicates; it does not deliver* - one key, one
window, the key separating rows and sources, a clear that resolves without
deleting and re-arms; *Three kinds of limit: the service's, the message's,
the request's* - a retry per channel that doubles to a cap, a named wait
honoured, the excess joining the next message; *A storm is one message, and
so is a clear* - two hundred rows as one message per channel after the group
wait; and *Who sends when there is no leader to send* - the queue in memory,
the mark on the row, and at least once across a restart.

## What it shows

1. **Log first.** With the table unreachable, the alert is a log line, then
   a second line saying it is in the log only; the caller gets an answer,
   not an error.
2. **One key, one window.** A check that runs every tick files once, is held
   back for the window, and files again only after it; the counters say how
   many were filed and how many held back.
3. **The key.** Two rows of one table are two rows; health and recon about
   the same table are two; the same row again inside the window is held
   back.
4. **A clear.** The open rows of a key get a resolved time and stay in the
   table; the next occurrence files at once.
5. **A storm.** Two hundred rows of one problem and one of another in one
   tick become, after the group wait, one message on each channel the class
   routes to.
6. **A channel down.** `oncall` is down: its own tries wait one, two, then
   four ticks, the cap; `ops` is sent at once; when `oncall` is back the row
   goes, and nothing is left waiting.
7. **A busy answer.** `ops` answers busy and names a wait of three ticks; the
   sender waits that, and a row filed meanwhile goes in the same message.
8. **A restart.** The queue in memory is lost; the rows marked sent are not
   sent again, and the one with no mark is.
9. **At least once.** The process stops after a message went out and before
   the row was marked; after the restart the same message is sent again.
   Sent twice, never lost.

## The run

```
$ python -I model.py

== the sink logs first, and never fails its caller
   file(critical, apply, db1.public.orders, row 9): in the log only
   log: t0 CRITICAL [apply] db1.public.orders 9 fails here
   log: t0 WARN the table cannot be reached - the alert above is in the log only

== one key, one window: a check that runs every tick
   t1 file(warning, health, disk): row 1
   t2 file(warning, health, disk): held back
   t3 file(warning, health, disk): held back
   t4 file(warning, health, disk): held back
   t5 file(warning, health, disk): row 2
   t6 file(warning, health, disk): held back
   t7 file(warning, health, disk): held back
   filed 2, held back 5

== the key separates rows and sources
   recon t.r1: row 3
   recon t.r2: row 4
   health t:   row 5
   recon t.r1: held back

== a clear resolves, it does not delete, and re-arms
   clear(health, disk): resolved 2 row(s)
   rows kept: 5 - open: 3
   t11 file(warning, health, disk): row 6
   filed 6, held back 6

== a storm: 200 rows of one problem in one tick, then the group wait
   t22 oncall: one message - recon/db1.public.t x200
   t22 ops: one message - recon/db1.public.t x200; split/term 41 x1
   rows filed: 201; messages: oncall 1, ops 1

== a channel down: its own retries, the others unaffected
   t32 oncall: down, 1 row(s) kept, next try t33
   t32 ops: one message - apply/db1.public.orders x1; meter/chain x1
   t33 oncall: down, 1 row(s) kept, next try t35
   t35 oncall: down, 1 row(s) kept, next try t39
   t39 oncall: one message - apply/db1.public.orders x1
   rows waiting for a channel: 0

== a busy answer naming a wait is honoured, and the excess joins the next message
   t42 ops: busy, 2 row(s) kept, next try t45
   t45 ops: one message - health/replication lag x1; config/db2 refused a setting x1

== a restart: the queue in memory is gone, the mark on the row is not
   t51 oncall: one message - recon/db1.public.u x1
   t51 ops: one message - recon/db1.public.u x1
   messages after the restart: 2

== delivered, then stopped before the mark: sent twice, never lost
   t62 ops: one message - health/disk x1
   t62 the process stops before it marks the rows
   t63 ops: one message - health/disk x1
   ops got the disk message 2 times; rows waiting for a channel: 0
```

The output is shown in full; the long lines are the program's own.

## What to look for

- **"filed 2, held back 5"**. Without the window, a check that runs every
  tick would be seven rows; without the counters, seven and one would look
  the same.
- **"rows kept: 5 - open: 3"** after the clear. Resolving keeps the history
  that a delete would lose.
- **"x200"** in one message per channel. The rows stay two hundred; only the
  message is merged.
- **"next try t33", "t35", "t39"** for `oncall` while `ops` is sent at t32.
  A channel's retries are its own.
- **"ops got the disk message 2 times"**. At least once: the repeat is the
  price of never losing a row that was not marked.

## What it cannot show

- **That the cluster sends anything.** Delivery is **design**; no channel,
  route, queue or sender of the model exists in `ytserv`. The sink half is
  what the cluster does, and its own tests are
  `ex/p3/17-the-sink-in-the-nightly/`.
- **The cluster's numbers.** The window here is four ticks, the group wait
  two and the retry cap four; the chapter's five minutes, thirty seconds and
  few hours are the sink's and the design's, not the model's.
- **The leader.** The model has one sender; the design's leader that sends,
  the follower that forwards and the node that falls back are not modelled.
- **`signon`'s notifier.** Its request gives up after one short wait and
  never queues; its tests are `ex/p3/17-the-notifiers-own-tests/`.

## Source

`model.py` in this directory. The mechanism is the chapter's sections on the
floor, on filing, on limits, on storms and on the sender.
