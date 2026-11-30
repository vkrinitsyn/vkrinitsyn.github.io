#!/bin/sh
# 13-spare-promotion/on-a-cluster.sh - the two thresholds, observed.
#
# Illustrative: needs a cluster. NOTHING in this file was run for the book and
# it shows no output. The only output in this directory is hysteresis.py's.
#
# Hosts come from the environment; no host, key or path from anybody's cluster
# appears here.
#
# Four phases, following the chapter's one-way-out state machine:
#
#   1 a node joins           Spare, because it is copying
#   2 it catches up          its gap falls within HALF the budget, and the
#                            leader grants it full membership
#   3 its apply is stalled   the gap grows past THE WHOLE budget and the
#                            leader demotes it
#   4 the stall is released  it catches up and is granted again
#
# Phase 3 needs a way to make one node fall behind without taking it out of
# the cluster, which is a different thing from chapter 11's pause: a paused
# node is OUTSIDE, and a stalled one is BEHIND. Holding a lock on the table
# the others are writing stalls that node's apply and nothing else, which is
# behind and not outside - and the distinction is the whole reason this
# example exists.
#
# Usage:
#   export NODES="host-a host-b host-c"       # the existing cluster
#   export JOINER=host-d                      # the node to add
#   export PGDATABASE=... PGUSER=...
#   export CFG_TWO=...        # from the operator tool, never hand-written
#   ./on-a-cluster.sh

set -eu

: "${NODES:?set NODES to the existing cluster's hosts}"
: "${JOINER:?set JOINER to the host being added}"
: "${CFG_TWO:?set CFG_TWO from the operator tool, do not hand-write it}"

FIRST=$(echo "$NODES" | awk '{print $1}')

state() {
    echo
    echo "################ $1"
    for h in $NODES $JOINER; do
        echo "--- $h ---"
        psql -h "$h" -f ../13-roster-rows/roster.sql 2>&1 \
            | sed -n '/live status/,$p' \
            || echo "(unreachable - which is a result)"
    done
}

pause_for() {
    echo
    echo "================================================================"
    echo "DO THIS NOW, then press Return:"
    echo
    printf '%s\n' "$1"
    echo "================================================================"
    read -r _ignored
}

echo "=== a table big enough that copying it takes a visible while ==="
psql -h "$FIRST" -v two="$CFG_TWO" <<'SQL'
\set ON_ERROR_STOP on
create table if not exists bulk (
    id   bigserial primary key,
    pad  text not null
);
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.bulk', :'two')
on conflict (module, name) do update set value = excluded.value;
insert into bulk (pad)
select repeat(md5(g::text), 20) from generate_series(1, 400000) g;
select count(*) as rows, pg_size_pretty(pg_total_relation_size('bulk')) as size
  from bulk;
SQL

pause_for "  Present $JOINER to the cluster and approve the join.
  The claim under test: it is in the roster, it is a Spare, and it is not
  counted for quorum while it copies."

state "PHASE 1: joined, Spare, copying"

pause_for "  Wait. Watch the joiner's state until the leader grants it full
  membership. The claim under test: the grant happens when its gap is within
  HALF the lag budget, not when the gap reaches zero and not at the whole
  budget."

state "PHASE 2: caught up, granted"

echo
echo "=== stalling the joiner's apply, without taking it out ==="
# A held ACCESS EXCLUSIVE lock stops apply on this table on this node. The
# node stays in the cluster, keeps answering pings and keeps its row: it is
# behind, not outside.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fifo="$work/hold"
mkfifo "$fifo"
( psql -X -h "$JOINER" -v ON_ERROR_STOP=0 -f "$fifo" ) &
holder=$!
exec 3>"$fifo"
printf '%s\n' "begin;" >&3
printf '%s\n' "lock table bulk in access exclusive mode;" >&3
printf '%s\n' "select pg_backend_pid() as holding_the_lock;" >&3

echo "the lock is held on $JOINER. Now writing hard from the others."
for h in $NODES; do
    psql -h "$h" -c \
        "insert into bulk (pad) select repeat(md5(g::text), 20) from generate_series(1, 200000) g" \
        > "stall-$h.log" 2>&1 &
done
wait

state "PHASE 3: behind past the whole budget, demoted to Spare"

echo "releasing the lock"
printf '%s\n' "rollback;" >&3
exec 3>&-
wait "$holder" || true

pause_for "  Wait again for the catch-up and the second grant.
  The claim under test: the gap has to fall back within HALF the budget
  before the node is promoted - not back under the whole budget. The width
  between those two numbers is the hysteresis, and the time the node spends
  between them is what it is buying."

state "PHASE 4: caught up again, granted again"

cat <<'MSG'

What to read in the four phases:

  * Phase 1 shows the known rough edge rather than hiding it. Today's
    write-side count treats any peer not marked unreachable or in collision
    as up, so a Spare that is still copying CAN be waited for by a write.
    The fix - parties taken from the nodes actually in a state to apply - is
    DESIGN, NO CODE WRITTEN. If a write to `bulk` is slow during phase 1,
    that is the edge and not a surprise.
  * Between phases 2 and 3 the node's row never changes. Falling behind
    changes its STATE, and the state is what the quorum count reads. The
    roster is untouched - ex/p1/13-roster-rows walks that separately.
  * The two thresholds are the thing to time. Note the gap at the moment of
    each grant and at the demotion. If a grant happens at a gap near the
    whole budget rather than near half, the hysteresis is not there and
    hysteresis.py's first table is what to expect next.
  * A write to `bulk` during phase 3, from any node, should block for a
    bounded period and then return for the application to retry. Not wait
    without limit, and not succeed.
  * Phase 4 is where a single-threshold system would flap. If the joiner
    cycles Spare/member repeatedly here, record how many times: that is
    hysteresis.py's part 1 arriving as an operational problem.
MSG
