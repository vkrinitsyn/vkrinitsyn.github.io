#!/bin/sh
# 23-schema-gate/schema-gate.sh - drop one column on one node, and count the
# reports.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# The number this script cares about is ONE, and the chapter explains why by
# showing what the alternative costs:
#
#   a node restarted from a kill took a write before it had read its own log
#   files [...] The node had lost its record of nearly every subterm of that
#   term, pulled them all again over rows that already held them, and read
#   each as diverged: 305 DIVERGENCE REPORTS ON ONE NODE AND 25 ROWS BLOCKED
#   FOR AUDIT. Elle still found the history valid and every copy equal at the
#   end - the data was fine; the BOOKKEEPING was ruined.
#
#   The lesson across all five: A WRONG DETECTOR IS EXPENSIVE IN A SPECIFIC
#   WAY. It blocks rows that were fine, it files critical alerts, it consumes
#   an operator's attention, and it looks exactly like a detector that is
#   right.
#
# A missing column is the same class of problem wearing different clothes.
# One cause - the schemas do not match - and every row in the table looks
# different on the node that lacks the column. A detector that reports rows
# would report all of them, block some of them, and file a critical alert per
# row, for a situation an operator fixes with one DDL statement.
#
# So the assertion is a COUNT, and it has to be an equality rather than a
# lower bound:
#
#   schema differences reported  == 1
#   divergent rows reported      == 0
#   rows blocked                 == 0
#
# "At least one report" passes on the 305-report behaviour. "Something was
# detected" passes on it too. Only an equality distinguishes a gate that
# stops at the schema from a detector that walks every row.
#
# Phase 4 then checks the other half, which the chapter's lesson implies and
# does not state: that the report says WHICH COLUMN on WHICH NODE. One
# report that an operator cannot act on is cheaper than 305 and is still not
# actionable, and a table with sixty columns across nine nodes is where that
# stops being pedantry.
#
# Environment, because no lab host belongs in a file:
#
#   NODES    every node, space separated. The first is the origin.
#   TBL      the table (created and dropped)
#   ROWS     rows to load, default 500. Make it large enough that a
#            row-by-row detector would be obvious: if a row-based report
#            fires, the count should be unmistakably ROWS and not 1.
#   SETTLE   seconds after a write, default 3
#   WAIT     seconds to wait for a sweep, default 180
#
# Required, because this book names none of them:
#
#   STATS_SQL   the repair counters - rounds, checked, divergent, repaired,
#               blocked
#   SCHEMA_SQL  the surface reporting SCHEMA differences, if it is separate
#               from the row counters. Chapter 23 says a missing column is
#               "reported as one schema difference rather than many
#               divergent rows", so something reports it - but no relation
#               is printed in this book, and whether it is a distinct
#               surface or a row in the same one is part of what a run finds
#               out.
#
# Optional:
#
#   ALERT_SQL   the alerts, to count how many were filed
#
#   NODES="a b c" TBL=gated ROWS=500 STATS_SQL="..." SCHEMA_SQL="..." \
#     ./schema-gate.sh
#
# WARNING. It drops a column on ONE node out of band, which puts that node's
# schema out of step with the cluster on purpose, and then puts it back in
# phase 5. If the run is interrupted between phases 3 and 5 the node is left
# with a missing column - the table is this script's own, so dropping it
# everywhere is the way out.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name}"
: "${STATS_SQL:?set STATS_SQL - this book does not name the counter surface}"
: "${SCHEMA_SQL:?set SCHEMA_SQL - the schema report is the subject here}"
ROWS="${ROWS:-500}"
SETTLE="${SETTLE:-3}"
WAIT="${WAIT:-180}"
ALERT_SQL="${ALERT_SQL:-}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"
VICTIM="$(echo "$NODES" | awk '{print $2}')"
: "${VICTIM:?NODES needs at least two hosts}"

say() { echo ""; echo "=== $*"; }

columns_on() {
    psql -X -q -A -t -h "$1" \
         -c "select string_agg(column_name, ',' order by ordinal_position)
               from information_schema.columns
              where table_name = '$TBL'" 2>/dev/null
}

columns() {
    for h in $NODES; do
        _c=$(columns_on "$h")
        case "$_c" in '') _c=x ;; esac
        printf '    %-20s %s\n' "$h" "$_c"
    done
}

surfaces() {
    echo "    counters:"
    psql -X -q -h "$HOME_NODE" -c "$STATS_SQL" 2>&1 | sed 's/^/      /'
    echo "    schema report:"
    psql -X -q -h "$HOME_NODE" -c "$SCHEMA_SQL" 2>&1 | sed 's/^/      /'
    if [ -n "$ALERT_SQL" ]; then
        echo "    alerts:"
        psql -X -q -h "$HOME_NODE" -c "$ALERT_SQL" 2>&1 | sed 's/^/      /'
    fi
}

say "0. a table with three columns, $ROWS rows, every node agreeing"
echo "origin: $HOME_NODE / nodes: $NODES / dropping a column on: $VICTIM"
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, n int, label text);
SQL
sleep "$SETTLE"
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n, label)
         select g, g, 'row ' || g from generate_series(1, $ROWS) g"
sleep "$SETTLE"
echo "  columns, per node:"
columns
echo ""
echo "  $ROWS rows, and every node should list id,n,label. The row count is"
echo "  deliberately large: if a row-by-row detector fires in phase 4, the"
echo "  number it reports should be unmistakably $ROWS rather than 1."

say "1. the surfaces before"
surfaces

say "2. drop the label column on $VICTIM only, out of band"
psql -X -q -h "$VICTIM" -c "alter table $TBL drop column label" \
    2>&1 | sed 's/^/    /'
if [ $? -ne 0 ]; then
    echo "  the drop was refused, which is itself worth recording: it would"
    echo "  mean the schema cannot be taken out of step this way, and the"
    echo "  gate is enforced at DDL rather than at the sweep. Stopping."
    exit 1
fi
sleep "$SETTLE"
echo "  columns, per node:"
columns
echo ""
echo "  $VICTIM should now list id,n and the others id,n,label. Every one of"
echo "  the $ROWS rows on $VICTIM now differs from its copies, by the same"
echo "  single cause."

say "3. waiting up to ${WAIT}s for a sweep"
_t=0
while [ "$_t" -lt "$WAIT" ]; do
    echo "  t=${_t}s"
    surfaces
    _t=$((_t + 30))
    sleep 30
done

say "4. the count, which is the finding"
surfaces
echo ""
cat <<'TXT'
  THREE EQUALITIES, not three lower bounds.

    schema differences reported  == 1
    divergent rows reported      == 0
    rows blocked                 == 0

  A lower bound is useless here. "At least one report" is satisfied by the
  305-report behaviour the chapter describes, and so is "something was
  detected". Only an equality separates a gate that stops at the schema from
  a detector that walks every row and finds the same cause ROWS times.

  If divergent is near ROWS, the gate is not in front of the row comparison
  on this build, and the cost is the chapter's own list: rows blocked that
  were fine, a critical alert per row, and an operator's attention spent on
  a situation that one ALTER TABLE fixes.

  THEN READ THE REPORT ITSELF, which is the half the chapter's lesson
  implies without stating. Does it name the column and the node? One report
  that says "a schema difference exists" is cheaper than 305 and is still
  not actionable. On a table with sixty columns across nine nodes that stops
  being pedantry, and it is the same argument chapter 22 makes about a
  refused split having to NAME the table that would diverge.

  AND CHECK WHETHER THE SWEEP RAN AT ALL. rounds and checked must have moved
  against phase 1. A schema report of 1 and zero rounds is not a gate
  working - it is nothing happening, which is the healthy-looking zero from
  the other half of this chapter.
TXT

say "5. put the column back"
psql -X -q -h "$VICTIM" -c "alter table $TBL add column label text" \
    2>&1 | sed 's/^/    /'
sleep "$SETTLE"
echo "  columns, per node:"
columns
echo ""
echo "The column is back but its values on $VICTIM are not - every row there"
echo "now holds a null label where the others hold text. So the schema"
echo "difference has become $ROWS genuine row differences, and the sweep"
echo "should now report exactly what it declined to report in phase 4."
echo ""
echo "That is the cleanest confirmation available that the gate was a gate"
echo "and not a blind spot: the same table, the same nodes, one DDL apart,"
echo "and the two readings should be opposites."
echo ""
_t=0
while [ "$_t" -lt "$WAIT" ]; do
    echo "  t=${_t}s"
    surfaces
    _t=$((_t + 30))
    sleep 30
done
echo ""
echo "If phase 5 reports divergent rows and phase 4 did not, the gate is"
echo "real. If BOTH report nothing, the sweep is not looking at this table"
echo "and neither phase meant anything."
echo ""
