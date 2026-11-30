#!/bin/sh
# 23-corrupt-and-heal/heal.sh - corrupt one row out of band, then read the
# counters before and after.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# The whole value of this example is in WHICH ASSERTION it makes, and the
# chapter says why:
#
#   The key-columns query [...] is on the path of every repair round that
#   needs the key columns, which is all of them. So the repair half of
#   self-healing HAD NEVER RUN, ONCE, IN THE PRODUCT'S LIFE.
#
#   It was invisible for a reason worth memorising: the operational surface
#   read ZERO ROUNDS, ZERO ROWS CHECKED - which is indistinguishable from
#   NOTHING NEEDED REPAIR. A healthy-looking zero is the most dangerous
#   number in an operational interface.
#
# So the obvious check - corrupt a row, wait, confirm every copy agrees -
# WOULD HAVE PASSED throughout the entire period the repair did not work.
# Not because the repair fixed it, but because a sweep that never ran never
# reported a difference, and a row nobody looked at is a row nobody says is
# wrong. The assertion has to be POSITIVE:
#
#   rounds   > 0    something looked
#   checked  > 0    it looked at this table
#   divergent >= 1  it found the corruption
#   repaired >= 1   it did something about it
#
# Phase 4 prints all four and says which of them a passing run needs. A run
# where the copies agree at the end and `repaired` is zero is the failure
# this directory exists to catch, and it reads as success on any check
# written the obvious way.
#
# The corruption is made by writing DIRECTLY ON ONE NODE, which is the only
# way to produce a divergence on purpose: a write through the cluster would
# be replicated and agreed, which is the opposite of the subject. The
# chapter's own live checks corrupt a row out of band for the same reason.
#
# Environment, because no lab host belongs in a file:
#
#   NODES    every node, space separated. The first is the origin.
#   TBL      the table (created and dropped)
#   ROWS     rows to load, default 100
#   SETTLE   seconds after a write, default 3
#   WAIT     seconds to wait for a sweep, default 120. The sweep is on the
#            cluster's schedule, not this script's, so this is the one
#            number that may need raising on a slow lab.
#
# Required, and this is the honest part: THIS BOOK NAMES NO COUNTER SURFACE.
# Chapter 23 says the operational surface reads rounds, rows checked,
# divergent, repaired and blocked, and chapter 29 is that surface, but no
# relation or function is printed in either. Supply the query:
#
#   STATS_SQL   SQL returning the repair counters - rounds, checked,
#               divergent, repaired, blocked - for this table or cluster
#
# Optional:
#
#   ALERT_SQL   SQL returning critical alerts, to confirm one was filed
#
#   NODES="a b c" TBL=healed STATS_SQL="..." ./heal.sh
#
# WARNING. It corrupts a row on purpose and relies on the cluster to repair
# it. It creates its own table and leaves it in place so the final state can
# be inspected. Drop it afterwards.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name}"
: "${STATS_SQL:?set STATS_SQL - this book does not name the counter surface}"
ROWS="${ROWS:-100}"
SETTLE="${SETTLE:-3}"
WAIT="${WAIT:-120}"
ALERT_SQL="${ALERT_SQL:-}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"
VICTIM="$(echo "$NODES" | awk '{print $2}')"
: "${VICTIM:?NODES needs at least two hosts - one to corrupt, one to out-vote it}"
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

stats() {
    psql -X -q -h "$HOME_NODE" -c "$STATS_SQL" 2>&1 | sed 's/^/    /'
}

say "0. a table, $ROWS rows, every node agreeing"
echo "origin: $HOME_NODE / nodes: $NODES / corrupting on: $VICTIM"
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL
sleep "$SETTLE"
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n) select g, g from generate_series(1, $ROWS) g"
sleep "$SETTLE"
printf '  row %s: ' "$TARGET_ID"
values "$TARGET_ID"
echo "  Every node should answer $TARGET_ID. Anything else and the cluster was"
echo "  not in agreement before the experiment started."

say "1. the counters BEFORE - write these down"
stats
echo ""
echo "This is the baseline, and the reason the baseline matters is that the"
echo "interesting failure is a counter that does not move."

say "2. corrupt row $TARGET_ID on $VICTIM, out of band"
psql -X -q -h "$VICTIM" \
     -c "update $TBL set n = -1 where id = $TARGET_ID" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
printf '  row %s: ' "$TARGET_ID"
values "$TARGET_ID"
echo "  $VICTIM should answer -1 and every other node $TARGET_ID. If the -1"
echo "  spread, the write was not local and no divergence was created - stop,"
echo "  because everything after this would be measuring nothing."

say "3. waiting up to ${WAIT}s for a sweep to find it"
echo "The sweep runs on the cluster's schedule. Nothing here pokes it,"
echo "because a repair that only happens when asked is not self-healing."
_t=0
while [ "$_t" -lt "$WAIT" ]; do
    printf '  t=%-4s ' "$_t"
    values "$TARGET_ID"
    _t=$((_t + 10))
    sleep 10
done

say "4. the counters AFTER, and which of them a pass requires"
stats
echo ""
printf '  row %s: ' "$TARGET_ID"
values "$TARGET_ID"
if [ -n "$ALERT_SQL" ]; then
    echo ""
    echo "  alerts:"
    psql -X -q -h "$HOME_NODE" -c "$ALERT_SQL" 2>&1 | sed 's/^/    /'
fi
echo ""
cat <<'TXT'
  READ IT IN THIS ORDER, because the order is the point.

  1. repaired, against its baseline. It must have GONE UP. This is the
     assertion the chapter's story demands: for the whole period the repair
     had never once run, this number was zero and the surface looked
     healthy. A run that ends with every copy agreeing and `repaired`
     unchanged has not demonstrated a repair - it has demonstrated that
     nothing looked.

  2. rounds and checked, against their baselines. Both must have gone up.
     Zero rounds and zero rows checked is indistinguishable from nothing
     needing repair, and that indistinguishability is what hid the defect.

  3. divergent, which must have gone up by at least one. If divergence was
     never reported, the sweep ran and did not see the corruption, which is
     a different and worse finding than a failed repair.

  4. blocked. Zero is the expected answer here: one node against the rest
     is a majority, so the row is repairable and should not be blocked.
     A blocked row in THIS experiment means the repair was attempted and
     did not take - three failures and the row is blocked with a critical
     alert - and the chapter is explicit that this looks identical in the
     surface to a row blocked because the cluster cannot agree.
     `23-split-vote-blocked` produces the second kind on purpose, so the
     two runs together are what let an operator tell them apart.

  5. the row itself, which should read $TARGET_ID everywhere. It is the
     last thing to check and the least informative, because it is the
     check that passes when nothing happened at all.
TXT
echo ""
