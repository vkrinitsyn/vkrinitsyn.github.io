#!/bin/sh
# 23-split-vote-blocked/split-vote.sh - three against three, no majority, the
# row blocked, the refusal an application sees, and the release.
#
# Illustrative: needs a cluster of SIX nodes. NOT RUN. No output is shown
# anywhere in this directory, because the authoring machine has no cluster to
# run it on.
#
# The chapter specifies this case exactly, which is unusual enough to quote:
#
#   The live check for the unrepairable case is a deliberate
#   three-against-three split on a six-node cluster: two distinct values
#   across six nodes, no majority, the row blocked for writes and filed as
#   critical.
#
#   If there is no majority, the row is BLOCKED CLUSTER-WIDE: writes to it
#   are refused with the dedicated SQL state from chapter 16, the condition
#   is filed as a critical alert, the row is re-checked every minute, and it
#   is released when the copies agree. Blocking a row is not a failure of
#   the mechanism; it is the mechanism refusing to invent an answer.
#
# So the three things to observe are named for us: the block, the SQL state,
# and the release. Phases 3, 4 and 6.
#
# But the reason to run it is the sentence a few pages earlier:
#
#   "blocked because the repair failed" and "blocked because the cluster
#   cannot agree" look identical in the surface. A CLUSTER WHOSE REPAIR IS
#   ENTIRELY BROKEN THEREFORE PRESENTS AS A CLUSTER DOING ITS JOB.
#
# This script produces the second kind on purpose - a row whose cause of
# blocking is KNOWN to be disagreement, because this script created the
# disagreement. That makes it the control. Run it beside
# 23-corrupt-and-heal, which produces a repairable row that should NOT
# block, and phase 5 asks the question neither can answer alone: does the
# surface record WHY a row is blocked, or only that it is?
#
# If it does not, that is worth saying in the book, because the chapter
# names the ambiguity and does not say whether it was closed.
#
# Environment, because no lab host belongs in a file:
#
#   NODES    SIX nodes, space separated. The first is the origin. Fewer than
#            six cannot produce a tie, and the script refuses rather than
#            pretending a 2-2 on four nodes is the same experiment - it is
#            not, because the quorum arithmetic differs.
#   TBL      the table (created and dropped)
#   SETTLE   seconds after a write, default 3
#   WAIT     seconds to wait for a sweep, default 180
#   RECHECK  seconds to wait for the release after the copies agree,
#            default 120. The chapter says the row is re-checked every
#            minute, so this allows two.
#
# Required, because this book names neither:
#
#   STATS_SQL  the repair counters - rounds, checked, divergent, repaired,
#              blocked
#   ALERT_SQL  the alerts, so the critical filing can be seen
#
# Optional:
#
#   BLOCKED_SQL  a surface listing blocked rows WITH THEIR CAUSE, if one
#               exists. Phase 5 is about whether it does.
#
#   NODES="a b c d e f" TBL=tied STATS_SQL="..." ALERT_SQL="..." \
#     ./split-vote.sh
#
# WARNING. It deliberately blocks a row cluster-wide and then releases it by
# making the copies agree. If phase 6 does not complete, the row is left
# blocked and writes to it keep being refused. It is a row of this script's
# own table, so dropping the table is the way out.

set -u

: "${NODES:?set NODES to six nodes, space separated}"
: "${TBL:?set TBL to the table name}"
: "${STATS_SQL:?set STATS_SQL - this book does not name the counter surface}"
: "${ALERT_SQL:?set ALERT_SQL - the critical filing is half the experiment}"
SETTLE="${SETTLE:-3}"
WAIT="${WAIT:-180}"
RECHECK="${RECHECK:-120}"
BLOCKED_SQL="${BLOCKED_SQL:-}"

N=0
for h in $NODES; do N=$((N + 1)); done
if [ "$N" -ne 6 ]; then
    echo "this experiment needs exactly six nodes; NODES has $N."
    echo ""
    echo "A tie needs an even split with no majority, and the chapter's own"
    echo "live check is three against three on six. A 2-2 on four nodes is a"
    echo "different experiment - the quorum arithmetic is not the same - and"
    echo "running it here would produce a number that looks like this one"
    echo "and is not. Refusing instead."
    exit 1
fi

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"
SIDE_A="$(echo "$NODES" | awk '{print $1, $2, $3}')"
SIDE_B="$(echo "$NODES" | awk '{print $4, $5, $6}')"
TARGET_ID=7

say() { echo ""; echo "=== $*"; }

values() {
    for h in $NODES; do
        _v=$(psql -X -q -A -t -h "$h" \
                  -c "select coalesce(max(n)::text, '-') from $TBL
                       where id = $1" 2>/dev/null)
        case "$_v" in '') _v=x ;; esac
        printf '%s=%s ' "$h" "$_v"
    done
    echo ""
}

say "0. six nodes, one table, one row"
echo "origin  : $HOME_NODE"
echo "side A  : $SIDE_A   (will hold 11)"
echo "side B  : $SIDE_B   (will hold 22)"
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL
sleep "$SETTLE"
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n) values ($TARGET_ID, 0)"
sleep "$SETTLE"
printf '  '
values "$TARGET_ID"
echo "  Every node must answer 0 before the split is made."

say "1. the counters before"
psql -X -q -h "$HOME_NODE" -c "$STATS_SQL" 2>&1 | sed 's/^/    /'

say "2. three against three, written out of band on each node"
for h in $SIDE_A; do
    psql -X -q -h "$h" -c "update $TBL set n = 11 where id = $TARGET_ID" \
        2>&1 | sed 's/^/    /'
done
for h in $SIDE_B; do
    psql -X -q -h "$h" -c "update $TBL set n = 22 where id = $TARGET_ID" \
        2>&1 | sed 's/^/    /'
done
sleep "$SETTLE"
printf '  '
values "$TARGET_ID"
echo "  Three 11s and three 22s. Two distinct values, no majority, and no"
echo "  honest answer available to any vote. If the values spread instead,"
echo "  the writes were not local and there is no tie to observe."

say "3. waiting up to ${WAIT}s for the sweep to find it and block the row"
_t=0
while [ "$_t" -lt "$WAIT" ]; do
    echo "  t=${_t}s"
    psql -X -q -h "$HOME_NODE" -c "$STATS_SQL" 2>&1 | sed 's/^/      /'
    _t=$((_t + 20))
    sleep 20
done
echo ""
echo "  blocked must have gone up. divergent must have gone up. repaired"
echo "  must NOT have - there is nothing to repair from, and a cluster that"
echo "  picked 11 or 22 here would be inventing an answer."
echo ""
echo "  the alert, which the chapter says is filed as critical:"
psql -X -q -h "$HOME_NODE" -c "$ALERT_SQL" 2>&1 | sed 's/^/    /'

say "4. what an application sees when it writes to a blocked row"
echo "The chapter says writes are refused with the dedicated SQL state from"
echo "chapter 16. Printing the error verbatim, because the state is the"
echo "thing an application branches on:"
echo ""
psql -X -h "$HOME_NODE" -v ON_ERROR_STOP=1 \
     -c "update $TBL set n = 33 where id = $TARGET_ID" 2>&1 | sed 's/^/    /'
echo ""
echo "A refusal here is the mechanism working. A SUCCESS is the finding: it"
echo "would mean the difference can still grow while the cluster is unable"
echo "to say which value is right."
echo ""
echo "And a write to a DIFFERENT row of the same table must still succeed -"
echo "the block is on the row, not the table:"
psql -X -h "$HOME_NODE" \
     -c "insert into $TBL (id, n) values (999, 1)" 2>&1 | sed 's/^/    /'

say "5. does the surface say WHY the row is blocked?"
if [ -n "$BLOCKED_SQL" ]; then
    psql -X -q -h "$HOME_NODE" -c "$BLOCKED_SQL" 2>&1 | sed 's/^/    /'
else
    echo "  BLOCKED_SQL not set, so this phase has nothing to read - which"
    echo "  may itself be the answer. If no surface in the product lists a"
    echo "  blocked row with its cause, then there is nothing to set here."
fi
echo ""
cat <<'TXT'
  This is the phase worth the run. The row above is blocked because six
  nodes hold two values and no majority exists - this script knows that,
  because this script made it so. The chapter says that state is
  indistinguishable in the surface from a row blocked after three failed
  repairs, and that the second case is what a completely broken repair looks
  like.

  So: does anything above distinguish them? A cause, a reason string, a
  count of repair attempts, a distinct state - anything an operator could
  branch on at three in the morning. Run 23-corrupt-and-heal on the same
  cluster, which produces a row that SHOULD be repaired and not blocked, and
  compare. If the two surfaces differ only in the row's identity, the
  ambiguity the chapter names is still open, and the book should say so.
TXT

say "6. the release - make the copies agree"
echo "The chapter says the row is re-checked every minute and released when"
echo "the copies agree. Writing 11 on every node of side B, out of band, to"
echo "produce agreement without asking the cluster to choose:"
for h in $SIDE_B; do
    psql -X -q -h "$h" -c "update $TBL set n = 11 where id = $TARGET_ID" \
        2>&1 | sed 's/^/    /'
done
sleep "$SETTLE"
printf '  '
values "$TARGET_ID"
echo ""
echo "waiting up to ${RECHECK}s for the release:"
_t=0
while [ "$_t" -lt "$RECHECK" ]; do
    echo "  t=${_t}s"
    psql -X -q -h "$HOME_NODE" -c "$STATS_SQL" 2>&1 | sed 's/^/      /'
    _t=$((_t + 20))
    sleep 20
done
echo ""
echo "Then the write that was refused in phase 4, tried again:"
psql -X -h "$HOME_NODE" \
     -c "update $TBL set n = 33 where id = $TARGET_ID" 2>&1 | sed 's/^/    /'
echo ""
echo "It must succeed now. If it does not, the row is still blocked and the"
echo "release did not happen - the table is this script's own, so dropping"
echo "it is the way out, and that outcome is worth recording."
echo ""
