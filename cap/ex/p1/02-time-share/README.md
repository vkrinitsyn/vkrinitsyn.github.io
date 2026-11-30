# 02-time-share - the write share of elapsed time

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with `pg_stat_statements` loaded. Nothing
cluster-specific.

**Chapter:** 1.02, *The workload is already partitioned*
**Supports:** the 71 / 85 / 96% table - the figure that decides how much a
change in write cost actually moves, on the reader's own system rather than on
the book's rig.

## What it shows

One number, computed three ways, because the three disagree and the
disagreement is the lesson.

1. **The share of calls that are writes.** Usually around a fifth.
2. **The share of time that is writes, as measured now.** Usually much larger.
3. **The share of time that writes *would* be at a given write latency.** The
   same mix, re-costed: if a write took 2.6 ms, or 4.4, or 18.3 - the three
   configurations chapter 02 measured - what share of elapsed time would writes
   hold on *this* system?

The third is the useful one, and it is arithmetic, not a measurement: it takes
the reader's own read and write call counts and their own read latency, and
substitutes a write latency. That is how a reader decides whether a cluster's
write cost is a rounding error on their workload or the whole clock.

The chapter's own version of the third column, measured rather than substituted,
is 71 / 85 / 96% for plain PostgreSQL, synchronous replication and a majority
commit. This example does not reprint those as its own; it produces the same kind
of number for whatever system it is pointed at.

## How to run it

```sh
psql -f time-share.sql                       # with the book's three latencies
psql -v w1=2.577 -v w2=4.410 -v w3=18.257 -f time-share.sql
```

The three write latencies default to the three the chapter measured, so the
output is directly comparable to its table. Override them with latencies from
your own lab if you have one - which is the better experiment, and the one the
chapter recommends.

## What to look for

- **The gap between (1) and (2).** It is the lever arm: a workload whose writes
  are a fifth of calls and four fifths of time will feel a write-cost change four
  times harder than the call mix suggests.
- **Whether (3) crosses 90% at the majority latency.** If it does, the schema
  cannot take one global rule; the decision has to be per table, which is the
  rest of Part 1.
- **The read latency this uses is yours.** A system with slow reads absorbs a
  slow write more gracefully, and the arithmetic shows it. That is not a
  consolation - it means the reads are worth looking at first.

## Source

The method is chapter 02's and chapter 15's: write share of elapsed time from
the call mix and the per-call latencies. The three default write latencies are
chapter 02's measured configurations, quoted with their conditions in that
chapter. Everything else is computed from the reader's own `pg_stat_statements`.
