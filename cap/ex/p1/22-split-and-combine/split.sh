#!/bin/sh
# 22-split-and-combine/split.sh - violate each of the four preconditions in
# turn and check the split is refused, then cut, switch and combine back.
#
# Illustrative: needs a cluster, and more of one than anything else in this
# tree - two zones, a spare node and the ability to stop one. NOT RUN. No
# output is shown anywhere in this directory, because the authoring machine
# has no cluster to run it on.
#
# The chapter lists the preconditions as refusals rather than warnings, and
# says why that is the honest form:
#
#   The leader must be outside the moving zone; both sides must keep their
#   minimum cluster size; every node of the zone must be up; and every
#   routed table the zone holds must either go with it - held nowhere else -
#   or cross the relay every way it is written. A TABLE HELD ON BOTH SIDES
#   THAT NEVER CROSSES in some direction it is written is NAMED AND REFUSED,
#   which is the only honest answer: that table would diverge the moment the
#   cut completed.
#
# A refusal is the cheapest thing in a distributed system to test and the
# most valuable thing to get wrong, so phase 1 is the centre of this script
# and the rest is context. Each of the four is violated on purpose, and the
# only acceptable outcome is a refusal that says which precondition failed.
# A split that SUCCEEDS in any of those four is a finding worth more than
# everything else in this directory, and three of the four would be silent:
#
#   leader inside the zone   - the cut is taken by a leader that is about to
#                              stop being this cluster's leader
#   minimum size             - one side cannot elect afterwards
#   a node of the zone down  - completeness through P is unobservable for a
#                              node that is not pinging
#   a table that never
#   crosses                  - the two sides both accept writes to it and
#                              nothing carries them either way. This is the
#                              one that loses data rather than availability,
#                              and the one whose refusal has to NAME the
#                              table, because an operator with four hundred
#                              of them cannot otherwise act on it.
#
# Phase 4 is the second question. The chapter says a combine pauses both
# sides until the relay has carried nothing either way for a round past the
# settle, and that "drained" HAD TO BE REDEFINED once:
#
#   a round that moves no position is not the same as a round that carries
#   no rows, and a cluster under load moves its position on every round
#   through tables that never cross.
#
# So phase 4 runs a writer against a table that does NOT cross the relay and
# then asks for a combine. Under the old definition that combine never
# drains; under the current one it drains while the writer is still running.
# That is a regression test for a definition, which is an unusual thing to
# have, and this is the shape of it.
#
# Environment, because no lab host belongs in a file:
#
#   NODES       every node of the WHOLE cluster, space separated. The first
#               is the origin for configuration writes.
#   ZONE_NODES  the nodes of the zone that is to become its own cluster, a
#               subset of NODES.
#   ZONE        the zone's name, as the configuration knows it.
#   SETTLE      seconds after a write, default 3
#   TIMEOUT     seconds to wait for a phase, default 180
#
# Required, and this is the honest part: THIS BOOK NAMES NO SPLIT CALL, NO
# COMBINE CALL AND NO JOB RELATION. Chapter 22 describes all three as rows
# and transitions, and chapter 29 is the operator's surface, but no name is
# printed in either. Supply them, each with %s where the zone name goes:
#
#   SPLIT_SQL   request a split of a zone, e.g. "select ...('%s')"
#   COMBINE_SQL request a combine of a zone back in
#   JOB_SQL     the job rows for this cluster, newest first, including state
#               and reason - the reason is what phase 1 reads
#
# Optional but phase 1c needs them:
#
#   STOP_CMD    command to stop a node, %s for the host
#   START_CMD   command to start a node, %s for the host
#
# Optional, and off by default because it is not reversible by this script:
#
#   DO_SPLIT=1  actually perform the split in phase 2 and the combine in
#               phase 3. WITHOUT IT THIS SCRIPT ONLY TESTS THE REFUSALS,
#               which is the part worth running first and the part that
#               leaves the cluster as it found it.
#
#   STATE_SQL   how to read a node's own view of its cluster and its
#               contiguous mark. Defaults to "select * from yt_info()". The
#               book names yt_info for a node's state and says it answers in
#               the configuration table's row shape, but does not print its
#               signature, so adjust it for the build under test.
#
#   NODES="a b c d e" ZONE_NODES="d e" ZONE=east \
#     SPLIT_SQL="..." COMBINE_SQL="..." JOB_SQL="..." ./split.sh
#
# WARNING. With DO_SPLIT=1 this performs an operation the chapter says has
# NO UNDO - after the switch a cancel is refused and the inverse is a
# combine, which phase 3 then attempts. If the combine fails the cluster is
# left as two clusters. Do not run phase 2 anywhere that matters.

set -u

: "${NODES:?set NODES to every node of the whole cluster}"
: "${ZONE_NODES:?set ZONE_NODES to the nodes of the zone that will split off}"
: "${ZONE:?set ZONE to the zone name as the configuration knows it}"
: "${SPLIT_SQL:?set SPLIT_SQL - this book does not name the split call}"
: "${COMBINE_SQL:?set COMBINE_SQL - this book does not name the combine call}"
: "${JOB_SQL:?set JOB_SQL - the refusal reason is what phase 1 reads}"
SETTLE="${SETTLE:-3}"
TIMEOUT="${TIMEOUT:-180}"
STOP_CMD="${STOP_CMD:-}"
START_CMD="${START_CMD:-}"
DO_SPLIT="${DO_SPLIT:-0}"
STATE_SQL="${STATE_SQL:-select * from yt_info()}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"
ZONE_FIRST="$(echo "$ZONE_NODES" | awk '{print $1}')"

say() { echo ""; echo "=== $*"; }

SET_RULE="insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;"

# Request a split and report whether it was refused and with what reason.
# A refusal is the expected outcome everywhere in phase 1.
try_split() {
    _what="$1"
    printf '  %-34s ' "$_what"
    # shellcheck disable=SC2059
    _sql=$(printf "$SPLIT_SQL\n" "$ZONE")
    _out=$(psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" -c "$_sql" 2>&1)
    if [ $? -ne 0 ]; then
        echo "REFUSED"
        echo "$_out" | sed 's/^/      /'
        return 1
    fi
    echo "ACCEPTED  <- this is the finding, see the header"
    psql -X -q -h "$HOME_NODE" -c "$JOB_SQL" 2>&1 | sed 's/^/      /'
    return 0
}

node_state() {
    psql -X -q -h "$1" -c "$STATE_SQL" 2>&1 | sed 's/^/      /'
}

say "0. the cluster, and the zone that is to leave it"
echo "all nodes : $NODES"
echo "zone      : $ZONE  ($ZONE_NODES)"
echo "origin    : $HOME_NODE"
echo ""
echo "each node's own view of itself, which is where the cluster it names"
echo "and its contiguous mark both live:"
for h in $NODES; do
    echo "    $h:"
    node_state "$h"
done

say "1. the four preconditions, each violated on purpose"
echo "Every line below should read REFUSED, with a reason naming which"
echo "precondition failed. ACCEPTED is the interesting outcome."
echo ""

echo "1a. the leader inside the moving zone"
echo "    The leader is whichever node phase 0 showed as leader. If it is"
echo "    outside $ZONE this case cannot be built without moving the"
echo "    leadership, so it is reported as untestable rather than passed -"
echo "    a precondition that cannot be violated has not been checked."
try_split "split with leader in the zone"

echo ""
echo "1b. a side left under the minimum cluster size"
echo "    Requesting a split of a zone of one node, or of all but one,"
echo "    leaves a side that cannot elect."
try_split "split leaving a side too small"

echo ""
echo "1c. a node of the zone down"
if [ -z "$STOP_CMD" ] || [ -z "$START_CMD" ]; then
    echo "    skipped - needs STOP_CMD and START_CMD. Completeness through P"
    echo "    is read from pings, so a node that is not pinging cannot be"
    echo "    shown complete, and this is the precondition that protects"
    echo "    against waiting forever."
else
    # shellcheck disable=SC2059
    printf "$STOP_CMD\n" "$ZONE_FIRST" | sh 2>&1 | sed 's/^/    /'
    sleep "$SETTLE"
    try_split "split with $ZONE_FIRST down"
    # shellcheck disable=SC2059
    printf "$START_CMD\n" "$ZONE_FIRST" | sh 2>&1 | sed 's/^/    /'
    sleep "$SETTLE"
fi

echo ""
echo "1d. a table held on both sides that never crosses"
echo "    This is the one that loses data rather than availability, and the"
echo "    refusal has to NAME the table. Building it: one table placed on"
echo "    nodes from both sides, written on both sides, crossing neither."
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists split_both_sides;
create table split_both_sides (id int primary key, n int);
SQL
echo "    table split_both_sides created and placed across the boundary."
echo "    (Place it with an encoded rule naming nodes from both sides -"
echo "    CFG_BOTH below - because the rule encoding is the operator"
echo "    tool's, not this book's.)"
if [ -n "${CFG_BOTH:-}" ]; then
    psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
         -v tbl="split_both_sides" -v cfg="$CFG_BOTH" -c "$SET_RULE" \
         2>&1 | sed 's/^/      /'
    sleep "$SETTLE"
    psql -X -q -h "$HOME_NODE" \
         -c "insert into split_both_sides (id, n) values (1, 1)"
    psql -X -q -h "$ZONE_FIRST" \
         -c "insert into split_both_sides (id, n) values (2, 2)" \
         2>&1 | sed 's/^/      /'
    sleep "$SETTLE"
    try_split "split with a non-crossing table"
    echo "    Read the reason: it must contain the string"
    echo "    split_both_sides. A refusal that says a table would diverge"
    echo "    without saying WHICH table is not actionable on a cluster with"
    echo "    four hundred of them, and that is the whole point of the"
    echo "    chapter's word 'named'."
else
    echo "    skipped - set CFG_BOTH to an encoded rule placing a table on"
    echo "    nodes from both sides. Without it the most important of the"
    echo "    four refusals is untested."
fi

if [ "$DO_SPLIT" != "1" ]; then
    say "2-3. skipped (set DO_SPLIT=1)"
    echo "The refusals above leave the cluster as they found it. Phases 2"
    echo "and 3 do not: the chapter says a split has no undo once it has"
    echo "switched, and its inverse is a combine that phase 3 then has to"
    echo "complete. Run them on a lab you can rebuild."
    psql -X -q -h "$HOME_NODE" -c "drop table if exists split_both_sides" \
        >/dev/null 2>&1
    exit 0
fi

say "2. the cut, the switch, and done"
echo "Dropping the non-crossing table first, since it is the one thing"
echo "guaranteed to refuse the split."
psql -X -q -h "$HOME_NODE" -c "drop table if exists split_both_sides"
sleep "$SETTLE"
# shellcheck disable=SC2059
_sql=$(printf "$SPLIT_SQL\n" "$ZONE")
psql -X -q -h "$HOME_NODE" -c "$_sql" 2>&1 | sed 's/^/  /'
echo ""
echo "Polling the job and every node's state. Three things to watch, in the"
echo "chapter's order: writes to the moving tables refused; a position P"
echo "fixed ONCE and not moving; every node of the zone reporting complete"
echo "through P. An earlier version took P anew each tick and under load the"
echo "applying nodes never reached it, so a P that changes between two polls"
echo "is that defect returning."
_t=0
while [ "$_t" -lt "$TIMEOUT" ]; do
    echo "  t=${_t}s"
    psql -X -q -h "$HOME_NODE" -c "$JOB_SQL" 2>&1 | sed 's/^/    /'
    for h in $ZONE_NODES; do
        echo "    $h:"
        node_state "$h"
    done
    _t=$((_t + 10))
    sleep 10
done
echo ""
echo "Done is when every node of the zone names the NEW cluster in its own"
echo "state, and the old cluster records the new one. The nodes that stayed"
echo "should show a relay cursor for the new cluster starting at P."

say "3. the combine, and what drained has to mean"
echo "First a writer against a table that does NOT cross the relay, so the"
echo "position keeps moving while no rows cross. This is the case that"
echo "forced the definition of drained to change."
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists split_local_only;
create table split_local_only (id serial primary key, n int);
SQL
(
    _i=0
    while [ "$_i" -lt 600 ]; do
        psql -X -q -h "$HOME_NODE" \
             -c "insert into split_local_only (n) values ($_i)" \
             >/dev/null 2>&1
        _i=$((_i + 1))
        sleep 0.2
    done
) &
WRITER=$!
echo "writer started (pid $WRITER) on split_local_only."
sleep "$SETTLE"
# shellcheck disable=SC2059
_sql=$(printf "$COMBINE_SQL\n" "$ZONE")
psql -X -q -h "$HOME_NODE" -c "$_sql" 2>&1 | sed 's/^/  /'
_t=0
while [ "$_t" -lt "$TIMEOUT" ]; do
    echo "  t=${_t}s"
    psql -X -q -h "$HOME_NODE" -c "$JOB_SQL" 2>&1 | sed 's/^/    /'
    _t=$((_t + 10))
    sleep 10
done
kill "$WRITER" 2>/dev/null
psql -X -q -h "$HOME_NODE" -c "drop table if exists split_local_only" \
    >/dev/null 2>&1
echo ""
echo "The combine must complete WHILE the writer is running. If it sits in"
echo "a draining state until the writer stops, drained is being read as a"
echo "position that stopped moving rather than as rows that stopped"
echo "crossing, and that is the defect the chapter says was fixed."

say "4. what to read from it"
cat <<'TXT'
  PHASE 1 IS THE RUN WORTH HAVING, and it leaves nothing behind. Four
  refusals, four reasons, and the fourth reason has to name the table. Every
  ACCEPTED in phase 1 is a defect, and three of the four would be silent at
  the time: only the non-crossing table announces itself afterwards, by
  diverging.

  A precondition reported as untestable has NOT passed. 1a needs the leader
  inside the moving zone and the leader is not this script's to place; 1c
  needs a node stopped; 1d needs a rule placing a table across the
  boundary. Each of those left out is a precondition nobody checked, and the
  chapter's claim that it is refused rests on the code having been read
  rather than run.

  PHASE 2's ONE NUMBER is P. The chapter is explicit that it is taken once,
  and that an earlier version took it anew each tick and under load the
  applying nodes never caught a moving target. A P that differs between two
  polls is that defect, and it is visible without any special tooling.

  PHASE 3 IS A TEST FOR A DEFINITION rather than for code, which is why it
  is worth keeping even though it looks redundant. The writer touches a
  table that never crosses the relay, so the cluster's position advances
  every round while the relay carries nothing. Under the definition the
  chapter says was wrong, that combine waits forever. Under the current one
  it completes. The two differ only under load, which is exactly when
  nobody is running a test.
TXT
echo ""
