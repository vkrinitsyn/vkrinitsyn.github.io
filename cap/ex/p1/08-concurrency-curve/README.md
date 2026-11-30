# 08-concurrency-curve - the sweep behind the flat line

**Class: Illustrative** - not run for the book, so no output is shown. The
figures it is written to reproduce were measured on the three-node rig and are
reported in the chapter.
**Requires:** a running cluster of your own, `psql` and `pgbench` on the path,
the `PG*` environment variables set, and the encoded setting values from the
operator tool. It is not runnable on a single PostgreSQL, because the thing
being compared is two cluster settings.

**Chapter:** 1.08, *Where eventual consistency stops being fine*
**Supports:** §And crossing the line does not scale with concurrency - "the most
useful thing in the test's convergence runs" - and the conclusion that the cost
of crossing the line is "5.7x *and* the loss of the ability to buy your way out
with load."

## What it shows

Two settings, three client counts, three repeats each, one CSV. The chapter's
measured result, which this is written to reproduce or refute on other hardware:

| Workload | `nodes=0` | tps/TFLOP | `nodes=half` | tps/TFLOP |
|---|---|---|---|---|
| multi-row, concurrency 1 (three runs) | 378 / 345 / 333 tps | 1,737 / 1,586 / 1,530 | 54.3 tps | 250 |
| multi-row, concurrency 4 | **496.8 tps** | 2,283 | 60.9 tps | 280 |
| multi-row, concurrency 8 | **577.8 tps** | 2,655 | 57.2 tps | 263 |

The near side rises by half from one client to eight. The far side does not
move: 250, 280, 263 is noise around a constant.

Two workloads ship, and running both is what makes the claim precise:

- **`multi-row.sql`** - four random rows out of a hundred thousand per
  transaction. Measures throughput, where transactions mostly do not collide.
  This is the one the chapter's figures come from.
- **`hot-row.sql`** - every transaction writes row 1. Measures contention. The
  near side does **not** scale on this one either, because the row is a queue
  whatever the setting is.

## How to run it

```sh
export PGHOST=... PGPORT=... PGDATABASE=... PGUSER=...
export CFG_CHEAP=... CFG_HALF=...          # from the operator tool

./sweep.sh                     > near-and-far.csv
WORKLOAD=hot-row ./sweep.sh    > hot.csv

# knobs, all with defaults:
CLIENTS="1 2 4 8 16" SECONDS_PER_RUN=120 REPEATS=5 ./sweep.sh
```

It writes a CSV to stdout, progress to stderr, and nothing anywhere else. It
creates one table, `sweep_row`, and truncates it on each run.

## What to look for

- **The shape, not the numbers.** The absolute figures are your hardware. What
  transfers is whether the `cheap` rows rise across the clients column and the
  `half` rows do not. Dividing by your own `peak_tflops` is what makes the two
  comparable at all, and chapter 01 is why that normalisation exists.
- **The effective value is read back before every block of runs.** A sweep
  against an assumed configuration measures nothing. The script prints what the
  cluster actually resolved, with the source of each field, so the CSV can be
  trusted later by someone who was not there.
- **A failed run is written as a row with an empty `tps`, not dropped.** A sweep
  that silently skips its slowest cells reports the wrong shape, and the shape is
  the entire result.
- **Three repeats at concurrency 1.** The chapter's own table shows 378 / 345 /
  333 for that cell - a 12% spread - which is why a single run at one
  concurrency is not evidence of anything. The repeats are in the script for the
  same reason they are in the chapter's table.
- **Run `hot-row` before quoting the near side as "it scales".** It scales when
  the work is spread. On one contended row it does not, and the honest version of
  the chapter's claim is the one that says which workload it is about.

## What it cannot show

- No output is included: the authoring machine has no cluster, so nothing here
  was run for the book.
- It compares two settings on one table. It does not reproduce the chapter's
  four-row cost table, which includes plain local PostgreSQL and PostgreSQL's own
  synchronous replication with two standbys - those need a different rig, and the
  figures are chapter 01's.
- It measures throughput and latency. It does **not** check convergence, which
  is the other half of the chapter's result: 14 of 14 runs converged after the
  write-ordering fix. Verifying that needs a comparison across nodes after the
  load stops, which is chapter 25's subject and a different harness.
- `wal` is not swept, because in the measured session `wal=half` was recorded as
  **not wired** - the internal write-ahead-log send fired zero times in every
  configuration. Sweeping a field connected to nothing would produce two
  identical columns and an invented explanation for them.

## Source

The three-row concurrency table, the 5.7x figure, the "flat" reading of 250 /
280 / 263, and the convergence result are the chapter's own, from the test
record of the three-node rig described in chapter 01. `pgbench`'s `-n`, `-f`,
`-c`, `-j`, `-T` flags and its `tps =` and `latency average =` output lines are
documented PostgreSQL. The `yt_config` and `yt_info` conventions follow
`../03-dictionary/configure.sql`. The script and both workload files are written
for the book; the matrix-running shape is modelled on the project's own test
harness, rewritten generically so that no lab host, key or path appears.
