#!/bin/sh
# 23-quiescent/quiescent.sh - a table never written again, healed on the age
# trigger alone, with the row trigger put out of reach.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# The chapter found this by asking a plain question rather than by testing:
#
#   Found while answering a plain question - IS STALE DATA RECOVERABLE
#   EVENTUALLY? The answer was yes, but only if something writes to the
#   table again.
#
#   The due-work scan iterated the QUEUE, and the queue holds rows written on
#   THIS node. A node that merely MISSED rows - it was down, or an apply
#   failed - has nothing queued for that table, so no round ran and no sweep
#   happened. [...] So a quiescent table stayed stale indefinitely, and the
#   staleness was invisible by the same zero that hid the repair.
#
# And the fix, with the live check built to a rule worth copying:
#
#   The live check for this is built so it CAN ONLY PASS FOR THE RIGHT
#   REASON: the row-count trigger is set out of reach so that ONLY the age
#   path can fire, and the table is never written again after a row is
#   corrupted out of band. The result reads sweep, split, one divergent, one
#   repaired, nothing else disturbed.
#
# That is the whole design of this script, and the ordering matters:
#
#   1. put the row-count trigger out of reach FIRST, so that if the sweep
#      fires it cannot be because enough rows changed
#   2. corrupt one row out of band
#   3. then write NOTHING to the table, ever again
#   4. wait for the age trigger
#
# Skip step 1 and a pass proves nothing: the corruption itself is a change,
# and a row-count trigger low enough would fire on it. Skip step 3 and the
# queue has work and the old code path would have passed too. The check is
# only a check because both are in place, and that is the lesson this
# directory carries - most tests can pass for a reason other than the one
# they are named after, and this one is built so it cannot.
#
# Environment, because no lab host belongs in a file:
#
#   NODES    every node, space separated. The first is the origin.
#   TBL      the table (created and dropped)
#   ROWS     rows to load, default 100
#   SETTLE   seconds after a write, default 3
#   WAIT     seconds to wait for the AGE trigger, default 900. This is the
#            long one on purpose: the age path is meant to be slow, and the
#            chapter says first sight starts the clock rather than sweeping
#            immediately, so the wait is at least one age period from when
#            the table was first seen.
#
# Required, because this book names neither the counters nor the triggers:
#
#   STATS_SQL      the repair counters - rounds, checked, divergent,
#                  repaired, blocked
#   SET_TRIGGER_SQL  how to put the ROW-COUNT trigger out of reach for this
#                  table, with %s for the table name. Chapter 23 describes
#                  the two triggers - a row-count one and an age one - and
#                  chapter 16 is per-table configuration, but no setting
#                  name is printed in this book. Something like:
#                    "insert into public.yt_config (module, name, value)
#                      values ('A', '...%s...', '<huge>') on conflict ..."
#
# Optional:
#
#   AGE_SQL        how to read or shorten the age trigger, so a run does not
#                  have to wait the production period. A shortened age is
#                  still the age path, which is what the check is about.
#
#   NODES="a b c" TBL=quiet STATS_SQL="..." SET_TRIGGER_SQL="..." \
#     ./quiescent.sh
#
# WARNING. It corrupts a row on purpose and then waits a long time without
# touching the table. It creates its own table and leaves it in place. Drop
# it afterwards, and put the row-count trigger back if the setting is not
# per-table.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name}"
: "${STATS_SQL:?set STATS_SQL - this book does not name the counter surface}"
: "${SET_TRIGGER_SQL:?set SET_TRIGGER_SQL - the row trigger must be put out of reach}"
ROWS="${ROWS:-100}"
SETTLE="${SETTLE:-3}"
WAIT="${WAIT:-900}"
AGE_SQL="${AGE_SQL:-}"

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

row_counts() {
    for h in $NODES; do
        _c=$(psql -X -q -A -t -h "$h" -c "select count(*) from $TBL" \
                  2>/dev/null)
        case "$_c" in '') _c=x ;; esac
        printf '%s=%s ' "$h" "$_c"
    done
    echo ""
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
printf '  '
row_counts
printf '  row %s: ' "$TARGET_ID"
values "$TARGET_ID"

say "1. put the ROW-COUNT trigger out of reach - before anything else"
echo "This has to happen first. The corruption in phase 2 is itself a change,"
echo "so a row-count trigger left at its default could fire on it, and a"
echo "sweep that fired for that reason would make this run prove nothing."
# shellcheck disable=SC2059
_sql=$(printf "$SET_TRIGGER_SQL\n" "$TBL")
psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" -c "$_sql" 2>&1 | sed 's/^/    /'
if [ $? -ne 0 ]; then
    echo "  the trigger could not be put out of reach, so the age path cannot"
    echo "  be isolated. Stopping: a pass would not be attributable."
    exit 1
fi
sleep "$SETTLE"
if [ -n "$AGE_SQL" ]; then
    echo "  the age trigger as configured:"
    psql -X -q -h "$HOME_NODE" -c "$AGE_SQL" 2>&1 | sed 's/^/    /'
fi

say "2. the counters before"
psql -X -q -h "$HOME_NODE" -c "$STATS_SQL" 2>&1 | sed 's/^/    /'

say "3. corrupt row $TARGET_ID on $VICTIM, out of band"
psql -X -q -h "$VICTIM" \
     -c "update $TBL set n = -1 where id = $TARGET_ID" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
printf '  row %s: ' "$TARGET_ID"
values "$TARGET_ID"
echo "  $VICTIM holds -1, everyone else $TARGET_ID. One node against the"
echo "  rest, so this is repairable - the tie case is 23-split-vote-blocked."

say "4. now nothing. Waiting up to ${WAIT}s for the AGE trigger."
echo "From here the script issues no write to $TBL of any kind. That is the"
echo "experiment: the queue on every node is empty for this table, so under"
echo "the old queue-driven scan no round would ever run and the row would"
echo "stay wrong indefinitely. Any sweep that happens now happened because"
echo "the table got OLD, not because anything touched it."
echo ""
_t=0
while [ "$_t" -lt "$WAIT" ]; do
    printf '  t=%-5s ' "$_t"
    values "$TARGET_ID"
    psql -X -q -h "$HOME_NODE" -c "$STATS_SQL" 2>&1 | sed 's/^/        /'
    _t=$((_t + 60))
    sleep 60
done

say "5. what the run has to show"
printf '  row %s: ' "$TARGET_ID"
values "$TARGET_ID"
printf '  '
row_counts
echo ""
psql -X -q -h "$HOME_NODE" -c "$STATS_SQL" 2>&1 | sed 's/^/    /'
echo ""
cat <<'TXT'
  The chapter names the expected reading: "sweep, split, one divergent, one
  repaired, NOTHING ELSE DISTURBED." All four clauses matter and the last
  one is the easiest to skip.

  rounds   > 0 and checked > 0, with the row trigger out of reach since
           before the corruption. That attribution is the whole point: the
           only path left was age.

  divergent and repaired each up by ONE. Not "at least one" - exactly one.
  More than one means the sweep found differences this script did not
  create, and then the run is about something else.

  the row reading its original value on every node.

  the row counts UNCHANGED from phase 0 on every node. This is "nothing
  else disturbed", and it is worth checking because a sweep that repairs by
  over-copying would also make the row right.

  AND THE NEGATIVE RESULT IS THE INTERESTING ONE. If the row is still wrong
  when the wait runs out, raise WAIT and run again before concluding
  anything - the age path is meant to be slow, and the chapter says first
  sight starts the clock rather than sweeping immediately, precisely so that
  a restart does not sweep every table at once. A run that is simply too
  short looks exactly like the defect this fix was for.
TXT
echo ""
