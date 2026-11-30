#!/bin/sh
# 22-disjoint-move/disjoint.sh - watch a disjoint move fill, and read the
# flip's recorded reason out of the job row.
#
# Illustrative: needs a cluster. Nothing here was run for the book.
#
# order.py reasons about this move from the chapter. Three things it cannot
# settle, and they are the reason to run this:
#
#   1. THE REASON, as text. The chapter says the flip is recorded with a
#      reason and order.py prints a reason it made up from the prose. Phase 3
#      prints the real one. If a successful disjoint move on this build still
#      records anything resembling "table is empty", the reference collapse
#      is not fully gone.
#
#   2. WHETHER THE FILL IS OBSERVABLE WHILE IT RUNS. Phase 2 polls every
#      node's row count once a second through the whole move. The chapter
#      says the targets fill range by range while the old holders stay the
#      only committers, so the expected shape is: old holders flat at ROWS
#      throughout, targets climbing from 0, and NO INSTANT where the old
#      holders drop before the targets arrive. A frame where the total dips
#      is the dual write failing, and it is the one thing worth watching for.
#
#   3. WHETHER THE FILL TAKES MORE THAN ONE ROUND AT ALL. order.py section 5
#      shows that a position-based flip is only wrong while the fill is
#      behind, and the chapter admits nothing in the test estate moves a
#      large table - the fixtures move tens of rows. Set ROWS high enough
#      that phase 2 prints several climbing frames and this script is the
#      instrument for that gap. At ROWS=40 it will fill between two polls
#      and show nothing, which is precisely the chapter's point about its
#      own suite.
#
# Environment, because no lab host belongs in a file:
#
#   NODES      every node, space separated. The first is where the table is
#              created and both placement rules are written.
#   TBL        the table to place and move (it is created and dropped)
#   ROWS       how many rows to put in it before the move, default 1000
#   SETTLE     seconds to wait after a write, default 3
#   TIMEOUT    seconds to poll the move for, default 60
#
# And the two placement rules, encoded by the operator tool rather than
# written out here, exactly as 21-stale-holder/move.sh takes them:
#
#   CFG_BEFORE place the table on one set of nodes
#   CFG_AFTER  place it on a DISJOINT set - no node in both. A widening move
#              is the case order.py section 2 shows cannot distinguish
#              anything, so it is not the one to run here.
#
# Optional, and the script says what it skipped without it:
#
#   JOB_SQL    SQL returning this table's shape-change job rows, newest
#              first. THIS BOOK NAMES NO SUCH RELATION - chapter 22 says a
#              job is a row with a state, a reason and a history, and
#              chapter 29 is the operator's surface, but neither prints the
#              table's name. Rather than invent one, supply the query:
#
#                JOB_SQL="select state, reason from <the job table>
#                          where target = 'public.$TBL'
#                          order by requested_at desc limit 5"
#
#   NODES="a b c d" TBL=moved ROWS=200000 JOB_SQL="..." ./disjoint.sh
#
# WARNING. It leaves the table placed on the second set with the first set
# still holding every row, because that is what a move does - the chapter is
# explicit that nothing is deleted. It does not purge. Drop the table and
# remove its yt_config row afterwards.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name to place}"
: "${CFG_BEFORE:?set CFG_BEFORE to the first placement rule, encoded}"
: "${CFG_AFTER:?set CFG_AFTER to the second placement rule, encoded - a DISJOINT set}"
ROWS="${ROWS:-1000}"
SETTLE="${SETTLE:-3}"
TIMEOUT="${TIMEOUT:-60}"
JOB_SQL="${JOB_SQL:-}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"

say() { echo ""; echo "=== $*"; }

SET_RULE="insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;"

# Row count per node, asked locally on each. A dash is a node that has the
# table and no rows; x is a node that could not be asked. Those are different
# answers and phase 2 depends on the difference.
counts() {
    _total=0
    for h in $NODES; do
        _c=$(psql -X -q -A -t -h "$h" \
                  -c "select count(*) from $TBL" 2>/dev/null)
        case "$_c" in
            '') _c=x ;;
            0)  _total=$_total; _c=- ;;
            *)  _total=$((_total + _c)) ;;
        esac
        printf '%s=%s ' "$h" "$_c"
    done
    printf '| stored=%s' "$_total"
    echo ""
}

set_rule() {
    _cfg="$1"
    _out=$(psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
                -v tbl="$TBL" -v cfg="$_cfg" -c "$SET_RULE" 2>&1)
    if [ $? -ne 0 ]; then
        echo "the placement rule was REFUSED when written:"
        echo "$_out" | sed 's/^/      /'
        return 1
    fi
    return 0
}

jobs_now() {
    if [ -z "$JOB_SQL" ]; then
        echo "  (JOB_SQL not set - skipped. The job row is where the state"
        echo "   and the reason live, and this book does not name the"
        echo "   relation, so there is nothing to guess from here.)"
        return
    fi
    psql -X -q -h "$HOME_NODE" -c "$JOB_SQL" 2>&1 | sed 's/^/  /'
}

say "0. the cluster, a table placed on the first set, and $ROWS rows"
echo "origin: $HOME_NODE"
echo "nodes:  $NODES"
echo "table:  $TBL"

psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL

set_rule "$CFG_BEFORE" || exit 1
echo "placed on the first set."

psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n)
         select g, g from generate_series(1, $ROWS) g"
sleep "$SETTLE"

say "1. before the move: who holds the rows"
printf '  '
counts
echo ""
echo "The nodes answering $ROWS are the holders under the first rule. The"
echo "stored total is the sum across nodes, so it is ROWS times the number"
echo "of holders, not ROWS."

say "2. the move, polled once a second"
echo "Writing the second rule now. Watch the targets climb and the old"
echo "holders stay flat. A frame where the old holders drop BEFORE the"
echo "targets are complete would be the dual write failing."
echo ""
set_rule "$CFG_AFTER" || {
    echo "no move happened, so phases 3 and 4 would measure nothing."
    exit 1
}

_t=0
while [ "$_t" -lt "$TIMEOUT" ]; do
    printf '  t=%-3s ' "$_t"
    counts
    _t=$((_t + 1))
    sleep 1
done

say "3. after the move: the final state, and the flip's recorded reason"
printf '  '
counts
echo ""
echo "Every node that held the rows before should still hold them - the"
echo "chapter is explicit that a move deletes nothing - and the targets"
echo "should now hold them too. The stored total goes UP across a move."
echo ""
echo "The job row:"
jobs_now

say "4. the control: the same disjoint move on an EMPTY table"
echo "order.py section 3 shows this is the one case where the broken rule"
echo "order and the fixed one agree, so it proves nothing on its own. It is"
echo "here as the control: if phase 3 worked and this does not, the problem"
echo "is not the one this directory is about."
echo ""
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists ${TBL}_empty;
create table ${TBL}_empty (id int primary key, n int);
SQL
_save_tbl="$TBL"
TBL="${TBL}_empty"
set_rule "$CFG_BEFORE" && sleep "$SETTLE" && set_rule "$CFG_AFTER"
sleep "$SETTLE"
printf '  '
counts
TBL="$_save_tbl"
echo ""
echo "Dashes everywhere, and a move that completed. Correct, and worthless"
echo "as evidence."

say "5. what to read from it"
cat <<'TXT'
  Three readings, in the order they matter.

  THE REASON TEXT (phase 3). The chapter's reference collapse was one
  optional value encoding three distinct facts - this node holds it, every
  holder answered and holds nothing, nobody could be reached - and the fix
  was to tell the last two apart. A disjoint move that completes while
  recording a reason about emptiness has the fix missing or the message
  stale, and those need different responses.

  THE SHAPE OF PHASE 2. Old holders flat, targets climbing, stored total
  rising and never dipping. If the targets jump from dash to complete in one
  frame, ROWS is too small to see anything and the run says nothing about
  the fill - raise it and run again. That is the chapter's own gap: the
  estate moves tens of rows, and a fill that completes between two polls
  cannot show a flip racing it.

  WHAT IT STILL DOES NOT SETTLE. Whether a write arriving in the last
  moment before the flip is carried or lost - the gap the chapter records as
  known and open. Seeing that needs a writer running against the table
  throughout the move and a check afterwards that every acknowledged write
  is present at the new owners, which is a harness and not a shell script.
  This script leaves the table quiet on purpose, so a clean run here is not
  evidence about that gap in either direction.
TXT
echo ""
