#!/bin/sh
# 14-statements-not-transactions/measure.sh - re-measure the three points.
#
# Illustrative: needs a cluster. Nothing here was run for the book. Hosts come
# from the environment; no host, key or path from anybody's cluster appears
# here.
#
# The chapter's three points - 22.70, 39.31 and 44.08 ms for one, two and
# three statements - are single measurements from one session on one rig. This
# script takes the same three points on yours, many times each rather than
# once, and prints them in the form fit.py wants.
#
# The chapter's own conditions, which decide whether your numbers are
# comparable to its:
#
#   concurrency 1               -c 1, below. Every figure in chapter 14 is a
#                               single client, and what queues at concurrency
#                               8 is not derivable from these.
#   write-only                  these scripts are
#   from a wiped cluster WAL,   the operator tool's job. This script cannot
#   synchronised restart,       do it and does not pretend to - it prints a
#   fresh election, converged   reminder and goes on.
#   resync
#
# Usage:
#   export PGHOST=... PGDATABASE=... PGUSER=...
#   export CFG_TWO=...          # from the operator tool, never hand-written
#   export SECONDS_PER_POINT=60 # optional, default 60
#   ./measure.sh

set -eu

: "${CFG_TWO:?set CFG_TWO from the operator tool, do not hand-write it}"
: "${PGHOST:?set PGHOST to the node the client should connect to}"

SECS="${SECONDS_PER_POINT:-60}"
RUNS="${RUNS:-3}"

command -v pgbench >/dev/null 2>&1 || {
    echo "pgbench not found. It ships with PostgreSQL's client packages."
    exit 1
}

echo "=== schema ==="
psql -v two="$CFG_TWO" -f schema.sql

cat <<'MSG'

================================================================
Before the numbers mean anything, the chapter's conditions:
wipe the cluster WAL, restart the nodes together, let a fresh
leader be elected and let the resync verify as converged. That is
the operator tool's work and this script cannot do it.

Without it the first point carries the catch-up of whatever
happened before, and the three points are not comparable to each
other - which matters more here than matching the book's absolute
numbers, because the whole output is a difference between them.
================================================================

MSG
printf 'Press Return when the cluster is in that state. '
read -r _ignored

echo
printf '%12s %6s %14s %14s %14s\n' \
    "statements" "run" "tps" "latency ms" "stddev ms"

for n in 1 2 3; do
    i=1
    while [ "$i" -le "$RUNS" ]; do
        out=$(pgbench -n -c 1 -j 1 -T "$SECS" -f "tx-$n.sql" 2>&1)
        tps=$(printf '%s\n' "$out" | awk '/^tps/ {print $3; exit}')
        lat=$(printf '%s\n' "$out" | awk '/^latency average/ {print $4; exit}')
        sd=$(printf '%s\n' "$out" | awk '/^latency stddev/ {print $4; exit}')
        printf '%12d %6d %14s %14s %14s\n' \
            "$n" "$i" "${tps:--}" "${lat:--}" "${sd:--}"
        printf '%s\n' "$out" > "pgbench-$n-$i.log"
        i=$((i + 1))
    done
done

cat <<'MSG'

Now take the MEDIAN latency per statement count from the table
above - not the mean of the runs, and not the best one - and put
the three numbers into fit.py:

    POINTS = [(1, <yours>), (2, <yours>), (3, <yours>)]

then run it. What to look at in the result:

  * The per-statement slope. In the book it is 10.7 ms, three
    different ways, and it is the figure the advice rests on.
  * The two marginal costs, in part 1. The book's are 16.61 and
    4.77 ms - a factor of 3.5 apart from one measurement each.
    If yours are closer together over many runs, the book's
    non-linearity was noise; if they are not, three points were
    never going to pin a line and the fit is a summary either way.
  * The intercept, which part 2 is about and which nobody should
    plan against.
  * Part 4's ratio, which is the claim that survives all of it: a
    statement added costs nearly as much as the whole two-phase
    commit.

And the stddev column matters as much as the latency one. A
stddev near the mean means the median is the only statistic worth
quoting from that run.
MSG
