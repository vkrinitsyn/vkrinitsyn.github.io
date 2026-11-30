# 02-mix - the statement mix and the time mix

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with `pg_stat_statements` loaded, and enough uptime
that the view holds a representative window. Nothing cluster-specific.

**Chapter:** 1.02, *The workload is already partitioned*
**Supports:** claim 1 - that real use is roughly 80% read, and that the reader
should check it on their own system rather than take the figure from this book.

## What it shows

Two numbers that are routinely confused, side by side:

- **The statement mix** - what share of *calls* are reads. This is the 80/20
  figure, and it is the one that decides how much of the schema is exposed to a
  cluster's write cost at all.
- **The time mix** - what share of *time* goes to writes. On a synchronous
  cluster this is the number that hurts, and chapter 15 measures it reaching
  96%.

They diverge, and the gap is the point. A system can be 80% reads by call count
and 95% writes by time, which means the trade-off binds a fifth of the statements
and most of the clock.

## How to run it

```sh
psql -f mix.sql
```

`mix.sql` prints three results: the mix by kind, the same split with the top
statements inside each kind, and the one-line summary of how far the two mixes
diverge. Reset the view first with `select pg_stat_statements_reset()` if the
window should start now rather than at the last restart.

## What to look for

- **Is the read share near 80%?** The chapter claims that shape is ordinary, not
  universal. A system far from it has either an unusual workload or a reporting
  job running in the user-facing path, which chapter 04 treats as an SLA breach
  rather than as a workload.
- **How large is the gap between `pct_calls` and `pct_time` for writes?** That
  gap is the lever arm: it tells you how much a change in write cost moves total
  elapsed time. Chapter 15 computes the same thing from measured latencies, and
  gets 71 / 85 / 96% for three configurations.
- **`other` should be small.** A large `other` usually means the view is full of
  `BEGIN`, `COMMIT` and `SET`, which is itself informative: a workload of tiny
  transactions pays the fixed per-transaction cost chapter 01 measures at about
  11 ms in a cluster.

## Source

Both queries are the chapter's own, in §*Measure it on your own system*. The
statement classification by leading keyword is deliberately crude; the chapter
says why that is good enough for the decision it supports. The 80/20 figure this
compares against was measured on the three-node rig of chapter 02 and is quoted
there with its conditions - this example does not reprint it as if it had
produced it.
