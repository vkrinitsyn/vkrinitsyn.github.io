#!/bin/sh
# 14-one-write-traced/trace.sh - one UPDATE, five stages, every participant.
#
# Illustrative: needs a cluster of three or more nodes. Nothing here was run
# for the book. Hosts come from the environment; no host, key or path from
# anybody's cluster appears here.
#
# What the chapter asks for is "a single UPDATE with the five stages
# timestamped on every participant, printed as one ordered log". Three of the
# five are visible from standard SQL on a party member, and two are not:
#
#   checkin     origin to leader. Not visible from SQL. Bracketed below by
#               the client's own clock either side of the statement.
#   set_data    origin to its local daemon. Same.
#   fan-out     the row's new value becomes visible to the applying node's
#               own open transaction
#   prepare     a row appears in pg_prepared_xacts on each party member
#   complete    that row disappears and the value becomes visible to all
#
# So the trace is honest about having a gap in the middle, and the gap has a
# measured width rather than a guess: whatever the client waited minus what
# the watchers saw.
#
# Usage:
#   export NODES="host-a host-b host-c"
#   export PGDATABASE=... PGUSER=...
#   export CFG_TWO=...        # from the operator tool, never hand-written
#   ./trace.sh

set -eu

: "${NODES:?set NODES to a space-separated list of hosts}"
: "${CFG_TWO:?set CFG_TWO from the operator tool, do not hand-write it}"

ORIGIN=$(echo "$NODES" | awk '{print $1}')
WATCH_SECONDS="${WATCH_SECONDS:-20}"

now() { date -u +%s.%N; }

echo "=== setup, on $ORIGIN ==="
psql -h "$ORIGIN" -v two="$CFG_TWO" -f setup.sql

echo
echo "=== clock offsets, relative to this shell ==="
# Bracket each node's clock_timestamp() with the local clock. The offset is
# somewhere in [before - remote, after - remote], so the midpoint is the
# estimate and half the bracket is the error bar. Everything in the merged
# log below is only ordered to within the largest of these.
printf '%-24s %16s %16s\n' "node" "offset s" "+/- s"
for h in $NODES; do
    b=$(now)
    r=$(psql -h "$h" -At -f skew.sql)
    a=$(now)
    awk -v b="$b" -v a="$a" -v r="$r" -v h="$h" 'BEGIN {
        lo = b - r; hi = a - r;
        printf "%-24s %16.6f %16.6f\n", h, (lo + hi) / 2, (hi - lo) / 2
    }'
done

echo
echo "=== watchers up on every node (${WATCH_SECONDS}s) ==="
for h in $NODES; do
    psql -h "$h" -v seconds="$WATCH_SECONDS" -f watch.sql \
         > "trace-$h.log" 2>&1 &
done
# Give the watchers a moment to be inside their loops before writing. A
# watcher still connecting will miss the fan-out and the trace will look like
# a node that never applied.
sleep 3
echo "watchers started."

echo
echo "=== the write, with the client's own clock either side ==="
# Three brackets, because the chapter's split is two stages per statement and
# two per transaction: the statement is where checkin, set_data and the
# fan-out are paid, and the COMMIT is where prepare and complete are.
t0=$(now)
psql -h "$ORIGIN" -At <<'SQL' > client.log 2>&1
\timing on
begin;
select extract(epoch from clock_timestamp()) as t_begin;
update accounts set amount = amount - 10 where id = 7;
select extract(epoch from clock_timestamp()) as t_after_update;
commit;
select extract(epoch from clock_timestamp()) as t_after_commit;
SQL
t1=$(now)
cat client.log
awk -v a="$t0" -v b="$t1" 'BEGIN {
    printf "\nthe whole psql invocation took %.6f s (includes connecting)\n",
           b - a
}'

echo
echo "=== waiting for the watchers to finish ==="
wait

echo
echo "=== the merged log, ordered by timestamp ==="
# One table, every node, sorted. The offsets printed above are NOT applied:
# correcting by an estimate would hide how big the estimate is. Apply them by
# hand if any two events are closer together than the error bars.
{
    for h in $NODES; do
        awk -v h="$h" -F '|' '
            /^ *20[0-9][0-9]-/ {
                gsub(/^ +| +$/, "", $1);
                gsub(/^ +| +$/, "", $6);
                printf "%s|%s|%s\n", $1, h, $6
            }' "trace-$h.log"
    done
} | sort | awk -F '|' '
    BEGIN { printf "%-32s %-24s %s\n", "seen at (that node clock)", "node", "what" }
    { printf "%-32s %-24s %s\n", $1, $2, $3 }'

cat <<'MSG'

What to read in it:

  * Order first, numbers second. On every party member the three events must
    be: amount changed (the fan-out applying inside an open transaction),
    PREPARED appeared, prepared resolved. A node where PREPARED appears
    BEFORE the amount changes is not doing what the chapter describes.
  * The prepared window is the two-phase commit, timed. Its width per node is
    prepare-to-complete, and the chapter's figures for those stages are
    3.05 ms and 5.11 ms in the remote-leader session.
  * The gap in the middle is the measurement, not a defect of it. The client
    waited some amount for the UPDATE; the watchers saw the fan-out land at
    some point inside that. The difference is checkin plus set_data plus the
    local calls, which no SQL can see - chapter 14 puts them at 2.50 and
    0.28 ms with a remote leader, and ex/p1/14-local-socket-cost is the local
    share.
  * Compare the brackets against the split. Everything between t_begin and
    t_after_update is the three per-statement stages; everything between
    t_after_update and t_after_commit is prepare and complete. The chapter's
    claim is that the second is the SMALLER half - 8.16 ms against 11.34 -
    which is the opposite of what most readers expect from a two-phase commit.
  * Check the offsets before believing any ordering. Two events whose
    timestamps differ by less than the error bars above are not ordered by
    this trace, and saying so is cheaper than being wrong about it.
  * Nodes that are not party members should show the amount changing LATER,
    with no prepared row at all. At nodes=half that is the asynchronous apply
    of the remaining members, and it is the one stage the client never waits
    for.
MSG
