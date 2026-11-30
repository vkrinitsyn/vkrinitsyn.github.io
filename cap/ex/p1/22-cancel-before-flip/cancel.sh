#!/bin/sh
# 22-cancel-before-flip/cancel.sh - cancel a move mid-fill, then count rows
# on every node.
#
# Illustrative: needs a cluster. Nothing here was run for the book.
#
# cancel.py derives its central claim rather than observing it: the chapter
# says a cancel rolls back to the old owner and says separately that nothing
# is deleted without a purge, so the targets must still be holding whatever
# they had copied. That is an inference from two sentences. Phase 3 below
# COUNTS THE ROWS and settles it:
#
#   If the target nodes answer with the partial count they had reached when
#   the cancel landed, the model is right and a cancelled move leaves stale
#   holders behind - rows on nodes the routing does not place them on,
#   created by an operation whose purpose was to leave no trace.
#
#   If they answer zero, the cancel path deletes what the fill copied, the
#   chapter's no-deletion rule has an exception it does not state, and
#   cancel.py sections 2 to 5 are all wrong together. That is the better
#   outcome for an operator and the worse one for the book.
#
# Phase 4 is the measurement cancel.py argues for and nothing in the book
# supplies: how long a reverse move takes with the old rows still in place,
# against how long it takes once they have been purged. The model says the
# first copies nothing. If that holds on a real cluster then a purge is the
# commit of a move, and an operator wants to know that before running one.
#
# Environment, because no lab host belongs in a file:
#
#   NODES      every node, space separated. The first is where the table is
#              created and the placement rules are written.
#   TBL        the table to place and move (it is created and dropped)
#   ROWS       rows to load before the move, default 200000. It has to be
#              big enough that the fill does not finish between two polls -
#              a cancel that arrives after the flip tests the refusal, not
#              the leftovers, and the script says which one it got.
#   SETTLE     seconds to wait after a write, default 3
#   TIMEOUT    seconds to wait for the fill to start, default 120
#
#   CFG_BEFORE placement rule, encoded by the operator tool: the first set
#   CFG_AFTER  placement rule: a DISJOINT second set
#
# Required for the cancel itself, and this is the honest part: THIS BOOK
# NAMES NEITHER THE JOB RELATION NOR THE CANCEL CALL. Chapter 22 says a
# shape change is a row with a state, a reason and a history, and chapter 29
# is the operator's surface, but no name is printed in either. Supply them:
#
#   JOB_SQL    SQL returning this table's job rows, newest first, e.g.
#                "select id, state, reason from <the job table>
#                  where target = 'public.$TBL' order by id desc limit 5"
#   CANCEL_SQL SQL cancelling the newest open job for this table
#
# Optional:
#
#   REVERSE=1  also run phase 4, which moves the table back twice and times
#              both. Takes two full fills and a purge.
#   PURGE_SQL  the cleanup-with-purge call, needed only by phase 4. Also
#              unnamed in this book.
#
#   NODES="a b c d" TBL=cancelled ROWS=500000 \
#     CFG_BEFORE=... CFG_AFTER=... JOB_SQL="..." CANCEL_SQL="..." ./cancel.sh
#
# WARNING. On a successful run this leaves the table placed on the FIRST set
# with the second set holding a partial copy, on purpose, because that state
# is the subject. It purges nothing unless phase 4 is asked for. Drop the
# table and remove its yt_config row afterwards.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name to place}"
: "${CFG_BEFORE:?set CFG_BEFORE to the first placement rule, encoded}"
: "${CFG_AFTER:?set CFG_AFTER to the second placement rule - a DISJOINT set}"
: "${JOB_SQL:?set JOB_SQL - this book does not name the job relation}"
: "${CANCEL_SQL:?set CANCEL_SQL - this book does not name the cancel call}"
ROWS="${ROWS:-200000}"
SETTLE="${SETTLE:-3}"
TIMEOUT="${TIMEOUT:-120}"
REVERSE="${REVERSE:-0}"
PURGE_SQL="${PURGE_SQL:-}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"

say() { echo ""; echo "=== $*"; }

SET_RULE="insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;"

count_on() {
    psql -X -q -A -t -h "$1" -c "select count(*) from $TBL" 2>/dev/null
}

counts() {
    for h in $NODES; do
        _c=$(count_on "$h")
        case "$_c" in '') _c=x ;; esac
        printf '%s=%s ' "$h" "$_c"
    done
    echo ""
}

set_rule() {
    _out=$(psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
                -v tbl="$TBL" -v cfg="$1" -c "$SET_RULE" 2>&1)
    if [ $? -ne 0 ]; then
        echo "the placement rule was REFUSED when written:"
        echo "$_out" | sed 's/^/      /'
        return 1
    fi
    return 0
}

# The first node named in CFG_AFTER is not knowable from here - the rule is
# opaque - so a "target" is any node that is not holding the rows now.
targets_of() {
    for h in $NODES; do
        _c=$(count_on "$h")
        if [ "$_c" = "0" ] || [ -z "$_c" ]; then printf '%s ' "$h"; fi
    done
}

say "0. a table on the first set, with $ROWS rows"
echo "origin: $HOME_NODE / nodes: $NODES / table: $TBL"
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL
set_rule "$CFG_BEFORE" || exit 1
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n)
         select g, g from generate_series(1, $ROWS) g"
sleep "$SETTLE"

say "1. before the move"
printf '  '
counts
TARGETS="$(targets_of)"
echo "  nodes holding nothing, so the move's targets: $TARGETS"
if [ -z "$TARGETS" ]; then
    echo "  every node already holds the table, so CFG_AFTER cannot name a"
    echo "  disjoint set and this experiment has nothing to cancel. Stop."
    exit 1
fi

say "2. start the move, then cancel it as soon as a target has part of it"
set_rule "$CFG_AFTER" || exit 1
echo "move requested. Polling for a target to be PARTIALLY filled."
echo ""
_t=0
FIRED=no
while [ "$_t" -lt "$TIMEOUT" ]; do
    for h in $TARGETS; do
        _c=$(count_on "$h")
        case "$_c" in ''|0) continue ;; esac
        if [ "$_c" -lt "$ROWS" ]; then
            printf '  t=%-3s %s has %s of %s - cancelling now\n' \
                   "$_t" "$h" "$_c" "$ROWS"
            psql -X -q -h "$HOME_NODE" -c "$CANCEL_SQL" 2>&1 | sed 's/^/    /'
            FIRED=yes
            break
        fi
    done
    [ "$FIRED" = yes ] && break
    printf '  t=%-3s ' "$_t"
    counts
    _t=$((_t + 1))
    sleep 1
done

if [ "$FIRED" = no ]; then
    say "the fill was never caught in progress"
    echo "Either it finished between two polls - raise ROWS and run again -"
    echo "or it never started. Phase 3 still prints the state, and the job"
    echo "row below says which of the two happened. A cancel issued after"
    echo "the flip should be REFUSED, and that is a different experiment"
    echo "from this one: it tests the refusal, not the leftovers."
    psql -X -q -h "$HOME_NODE" -c "$CANCEL_SQL" 2>&1 | sed 's/^/    /'
fi

sleep "$SETTLE"

say "3. after the cancel - the finding is this line"
printf '  '
counts
echo ""
echo "The job row:"
psql -X -q -h "$HOME_NODE" -c "$JOB_SQL" 2>&1 | sed 's/^/  /'
echo ""
cat <<'TXT'
  Read the counts against phase 1.

  The original holders should be unchanged at ROWS and should own the table
  again - that is the chapter's sentence, and if it fails nothing else here
  matters.

  The targets are the experiment. A PARTIAL count is cancel.py sections 2
  to 5 confirmed: the cancel restored the ownership and left the copied rows
  on nodes that do not own them, which the chapter's own definition makes
  stale, and which nothing deletes until somebody asks. ZERO is the model
  refuted and the book needing a sentence it does not have.
TXT

if [ "$REVERSE" != "1" ]; then
    say "4. skipped (set REVERSE=1 to run it)"
    echo "Phase 4 times a reverse move with the old rows in place against"
    echo "one after a purge. It needs PURGE_SQL and two more full fills."
    exit 0
fi

: "${PURGE_SQL:?phase 4 needs PURGE_SQL - also unnamed in this book}"

say "4. what a reverse move costs, with and without the old rows"
echo "Letting the move complete this time."
set_rule "$CFG_AFTER" || exit 1
_t=0
while [ "$_t" -lt "$TIMEOUT" ]; do
    _done=yes
    for h in $TARGETS; do
        _c=$(count_on "$h")
        [ "$_c" = "$ROWS" ] || _done=no
    done
    [ "$_done" = yes ] && break
    _t=$((_t + 1))
    sleep 1
done
echo "  move complete after ~${_t}s. Reversing it with the old rows still"
echo "  in place:"
_s=$(date +%s)
set_rule "$CFG_BEFORE" || exit 1
sleep "$SETTLE"
printf '  '
counts
echo "  elapsed: $(( $(date +%s) - _s ))s"
echo ""
echo "  Now forward again, then purge, then reverse:"
set_rule "$CFG_AFTER" || exit 1
sleep "$SETTLE"
psql -X -q -h "$HOME_NODE" -c "$PURGE_SQL" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
printf '  after the purge: '
counts
_s=$(date +%s)
set_rule "$CFG_BEFORE" || exit 1
_t=0
while [ "$_t" -lt "$TIMEOUT" ]; do
    _done=yes
    for h in $NODES; do
        case " $TARGETS " in *" $h "*) continue ;; esac
        _c=$(count_on "$h")
        [ "$_c" = "$ROWS" ] || _done=no
    done
    [ "$_done" = yes ] && break
    _t=$((_t + 1))
    sleep 1
done
printf '  '
counts
echo "  elapsed: $(( $(date +%s) - _s ))s"
echo ""
echo "  Two numbers. If the first is a settle and the second is a full"
echo "  fill, then a purge is the commit of a move and the book should say"
echo "  so. If they are the same, the fill does not use what is already"
echo "  there and cancel.py section 5 is wrong."
echo ""
