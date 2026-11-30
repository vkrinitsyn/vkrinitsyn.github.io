#!/bin/sh
# 21-stale-holder/move.sh - move a table's placement, then ask every node what
# value it has for one row.
#
# Illustrative: needs a cluster. Nothing here was run for the book.
#
# stale.py reasons about this from the chapter. This script can settle the one
# thing the reasoning cannot, and it is the reason to run it:
#
#   stale.py part 4 gives two readings of what a local read of a stale holder
#   returns, and claims neither. Phase 4 below reads the row FROM EVERY NODE
#   and prints the value each one answers with. If the old holders answer with
#   the value from before the move and the new ones with the value after it,
#   a local read is answered locally and an un-purged stale holder is a
#   CORRECTNESS cost. If every node answers with the new value, the read went
#   to the owner and a stale holder is only a STORAGE cost.
#
#   That is a large difference, it is one command apart, and this book does
#   not state the answer.
#
# Environment, because no lab host belongs in a file:
#
#   NODES        every node, space separated. The first is where writes and
#                configuration changes originate.
#   TBL          the table to place and move (it is created and dropped)
#   SETTLE       seconds to wait after each write, default 3
#
# And the two placement rules, encoded by the operator tool rather than
# written out here:
#
#   CFG_BEFORE   place the table on one set of nodes
#   CFG_AFTER    place it on a DIFFERENT set - the move
#
# Both are required: without the second there is no move, and the whole
# subject of this directory is what the move leaves behind.
#
#   NODES="host-a host-b host-c host-d" TBL=moved_probe ./move.sh
#
# WARNING. It deliberately leaves the table placed on the second set with the
# first set still holding rows, because that state is the subject. It does not
# purge, because this book names no call that would. Drop the table and remove
# its yt_config row afterwards.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name to place}"
: "${CFG_BEFORE:?set CFG_BEFORE to the first placement rule, encoded}"
: "${CFG_AFTER:?set CFG_AFTER to the second placement rule, encoded}"
SETTLE="${SETTLE:-3}"
HOME_NODE="$(echo "$NODES" | awk '{print $1}')"

say() { echo ""; echo "=== $*"; }

SET_RULE="insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;"

# The value each node answers with for one row, and whether it has the row at
# all. Those are different answers and the difference is the point: a dash is a
# node with no row, a number is a node with a row, and x is a node that could
# not be asked.
values() {
    _k="$1"
    for h in $NODES; do
        _v=$(psql -X -q -A -t -h "$h" \
                  -c "select coalesce(max(n)::text, '-') from $TBL
                       where id = $_k" 2>/dev/null)
        case "$_v" in
            '') _v=x ;;
        esac
        printf '%s=%s ' "$h" "$_v"
    done
    echo ""
}

say "0. the cluster, and a table placed on the first set"
echo "origin: $HOME_NODE"
echo "nodes:  $NODES"
echo "table:  $TBL"

psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL

out=$(psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
           -v tbl="$TBL" -v cfg="$CFG_BEFORE" -c "$SET_RULE" 2>&1)
if [ $? -ne 0 ]; then
    echo "the first placement rule was REFUSED when written:"
    echo "$out" | sed 's/^/      /'
    exit 1
fi
echo "placed on the first set."

psql -X -q -h "$HOME_NODE" -c "insert into $TBL (id, n) values (1, 7)"
sleep "$SETTLE"

say "1. before the move: who holds row 1, and with what value"
printf '  '
values 1
echo ""
echo "The nodes answering 7 are the holders under the first rule. A node"
echo "answering - has no such row, which is the rule working. Anything"
echo "answering x was not reachable and is not evidence of either."

say "2. the move"
out=$(psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
           -v tbl="$TBL" -v cfg="$CFG_AFTER" -c "$SET_RULE" 2>&1)
if [ $? -ne 0 ]; then
    echo "the second placement rule was REFUSED when written:"
    echo "$out" | sed 's/^/      /'
    echo "no move happened, so phases 3 and 4 would measure nothing."
    exit 1
fi
echo "placed on the second set. No data was asked to follow it - the"
echo "chapter is explicit that a placement change is not a data migration."
sleep "$SETTLE"

printf '  '
values 1
echo ""
echo "Every node that answered 7 before should still answer 7, including the"
echo "ones that no longer hold the table. That is the chapter claim that"
echo "nothing is deleted when ownership moves, and this line is it."

say "3. a write after the move"
psql -X -q -h "$HOME_NODE" -c "update $TBL set n = 8 where id = 1"
sleep "$SETTLE"
printf '  '
values 1
echo ""

say "4. how to read that line - it is the finding"
cat <<'TXT'
Three shapes, and they mean different things:

  new holders 8, old holders 7
      A local read is answered locally. The old copies are WRONG and will
      stay wrong until somebody purges them, and the policy in force is
      reject-the-outsider - it was sent the update and dropped it.
      stale.py part 1 is this, and part 4's first reading is confirmed.

  every node 8
      Either the read went to the owner - part 4's second reading, and the
      stale copies are a storage cost rather than a correctness one - or the
      policy is consume-the-outsider and the old holders applied the update.
      Those two look identical from here, and phase 5 separates them.

  new holders 8, old holders -
      The rows were deleted when ownership moved, which contradicts the
      chapter. Worth checking twice before believing, and then worth
      reporting, because the chapter is built on the opposite.
TXT

say "5. separating the two readings of every node 8"
cat <<'TXT'
If every node answered 8, the local-copy question is still open, and the way
to close it is to make the two readings disagree: stop one old holder, or cut
it off from the others, and read the row from it directly. A node that is
isolated cannot be answered by the owner.

  * it still answers 8   it has its own current copy, so the policy is
                         consume-the-outsider.
  * it answers 7         it had a stale local copy all along and the earlier
                         8 came from the owner.
  * it refuses or waits  the read is not local at all, which is the strongest
                         form of part 4's second reading.

That experiment needs a node stopped and is not scripted here, because a
script that stops a node has to be trusted to start it again.
TXT

say "6. what this file cannot reach"
cat <<'TXT'
* The detach. The chapter says the move's job records the stale holders and
  detaches them automatically so they stop receiving the table's updates.
  This book names no call that performs or reports it, so nothing here can
  tell a holder that is still being sent updates from one that has been
  detached - and that difference is what stale.py part 3 is about.

* The purge. Same reason, and it is the only mechanism that removes the old
  rows. This script therefore leaves them, which is the honest end state: it
  is also what a cluster looks like after every placement change where
  nobody asked.

* Which policy is in force. It is in the resolved rule rather than in the
  data, so read it from the payload with ex/p1/21-column-owner section 3 and
  do not infer it from phase 3 - two of the three shapes above are
  consistent with more than one policy.

* The window. SETTLE is a wait chosen by hand. Nothing here times the apply,
  and the interval between the move and the automatic detach is not
  published.

* And it moves one row. A table whose rows are placed by the ring moves
  different keys to different nodes, so one row tells you about one key -
  ex/p1/21-ring-move counts how many keys a move touches.
TXT
echo ""
