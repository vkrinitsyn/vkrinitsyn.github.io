#!/bin/sh
# 25-log-on-change/log-on-change.sh - two assertions in tension, which is why
# "log on change" is the answer rather than "log more".
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# The chapter's section, which it is careful to call a fix rather than a
# nicety:
#
#   Three times the correct response to a defect was NOT TO CHANGE THE LOGIC
#   but to make the system able to say what it was doing. The backfill's
#   result, the comparison's verdict and the refusal to start a requested move
#   were all logged BELOW THE LEVEL PRODUCTION NODES RUN AT. A move stuck for
#   three minutes produced a configuration row, a hundred lines of activity,
#   and NOT ONE WORD ABOUT THE BLOCKAGE.
#
#   The general form, which is a rule rather than an anecdote: A
#   ONCE-PER-OPERATION RESULT THAT A HUMAN OR A TEST NEEDS TO READ MUST BE
#   LOGGED AT THE LEVEL THE SYSTEM ACTUALLY RUNS AT, and state transitions
#   should log ON CHANGE - so a long healthy operation stays quiet while a
#   stuck one says what it is waiting for, ONCE.
#
# And the left-behind rule, which is the one to quote at a review:
#
#   LOG AT THE LEVEL YOU ACTUALLY RUN AT. A subsystem that cannot explain why
#   it is waiting will eventually wait forever in production, and you will
#   hear about it from a customer rather than from a dashboard.
#
# WHY THIS NEEDS THREE ASSERTIONS AND NOT ONE. The rule has two halves that
# pull against each other, and each half alone is satisfiable by a build that
# is obviously wrong:
#
#   quiet when healthy, alone   satisfied by logging NOTHING, EVER. This is
#                               the defect, scoring a perfect pass.
#
#   loud when stuck, alone      satisfied by logging every tick. The chapter's
#                               stuck move already produced a hundred lines;
#                               more of them is not the fix.
#
#   both, on the same build     only satisfiable by logging on CHANGE, which
#                               is the actual requirement.
#
# So phases 4 and 5 must both run and must both pass, and this script's own
# finding is that structure rather than any number it prints.
#
# Phases:
#   1  what level is the node actually running at
#   2  a healthy operation at the production level - is its result there?
#   3  the same operation one level down. THE DIFF IS THE DEFECT.
#   4  quiet when healthy: lines per unit of work, over a long operation
#   5  loud when stuck: does it name what it waits for, and once?
#   6  the three specific places the chapter names
#   7  the open item, and why instrumentation closed it without fixing it
#
# Environment:
#
#   NODES    every node, space separated
#   TBL      the table (created and dropped)
#   SETTLE   seconds after a write, default 3
#   STUCK    seconds to leave the operation blocked in phase 5, default 180.
#            The chapter's move was stuck for THREE MINUTES and said nothing,
#            so three minutes is the honest duration to wait before deciding
#            the silence is real.
#
# Required, because no log destination or level control belongs in a file:
#
#   LOG_CMD    a command that prints this node's recent log, with %s for the
#              host. Everything below is a line count over its output, so
#              without it nothing in this directory runs.
#
#   MOVE_SQL   SQL that starts a move of $TBL to a new placement, with %s for
#              the table. This book names yt_cluster and yt_pullshard and
#              describes moves at length, but PRINTS NO SIGNATURE for the
#              call that starts one.
#
# Optional:
#
#   LEVEL_CMD  a command that sets the server's log level and reloads, with
#              %s for the level. Phase 3 is skipped without it, and phase 3
#              is the one that reproduces the defect directly.
#   PROD_LEVEL the level production nodes run at, default info
#   DEBUG_LEVEL the level the hidden lines were at, default debug
#   GXID_SQL   SQL that creates a prepared transaction holding a row of $TBL,
#              to block the backfill in phase 5. Defaults to a plain
#              PREPARE TRANSACTION, which needs max_prepared_transactions
#              above zero - see ex/p1/24-stuck-prepared/.
#
#   NODES="a b c" TBL=movedemo LOG_CMD="docker logs --tail 2000 %s" \
#     MOVE_SQL="..." ./log-on-change.sh
#
# WARNING. Phase 5 deliberately wedges a move by holding a prepared
# transaction on a row the backfill must copy, and waits $STUCK seconds. Phase
# 5 releases it by name. IF INTERRUPTED, finish it by hand:
#
#   ROLLBACK PREPARED 'cap_log_demo';
#
# and expect a half-finished move to need cancelling. Phase 3 changes the
# server's log level if LEVEL_CMD is set, and restores it; an interrupted run
# leaves the node at the debug level.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name}"
: "${LOG_CMD:?set LOG_CMD - every assertion here is a count over the log}"
: "${MOVE_SQL:?set MOVE_SQL - this book prints no signature for the move call}"
SETTLE="${SETTLE:-3}"
STUCK="${STUCK:-180}"
LEVEL_CMD="${LEVEL_CMD:-}"
PROD_LEVEL="${PROD_LEVEL:-info}"
DEBUG_LEVEL="${DEBUG_LEVEL:-debug}"
GXID="cap_log_demo"
GXID_SQL="${GXID_SQL:-}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"
WORK="${TMPDIR:-/tmp}/cap-log-$$"
mkdir -p "$WORK" || exit 1

say() { echo ""; echo "=== $*"; }

logs() {
    # shellcheck disable=SC2059
    printf "$LOG_CMD\n" "$1" | sh 2>/dev/null
}

# Capture the log, run something, capture again, and keep only what is new.
# Every assertion below is a count over one of these windows, which is the
# only way to ask "did this operation say anything" rather than "is there
# anything in the log".
window() {
    _out="$1"; shift
    logs "$HOME_NODE" | wc -l > "$WORK/before"
    "$@"
    sleep "$SETTLE"
    _b=$(cat "$WORK/before")
    logs "$HOME_NODE" | tail -n "+$((_b + 1))" > "$_out"
    wc -l < "$_out" | tr -d ' '
}

start_move() {
    # shellcheck disable=SC2059
    psql -X -q -h "$HOME_NODE" -c "$(printf "$MOVE_SQL\n" "$TBL")" \
        2>&1 | sed 's/^/      /'
}

set_level() {
    [ -z "$LEVEL_CMD" ] && return 1
    # shellcheck disable=SC2059
    printf "$LEVEL_CMD\n" "$1" | sh >/dev/null 2>&1
    sleep "$SETTLE"
    return 0
}

say "0. the estate, and the one thing that must be true before any of this"
echo "nodes: $NODES / origin: $HOME_NODE / table: $TBL"
echo ""
echo "  checking LOG_CMD returns something:"
_n=$(logs "$HOME_NODE" | wc -l | tr -d ' ')
echo "    $_n line(s) available from $HOME_NODE"
if [ "${_n:-0}" -lt 1 ]; then
    echo ""
    echo "  NO LOG. Every phase below is a line count, so a run from here"
    echo "  would report zero lines everywhere and every assertion about"
    echo "  silence would pass. That is a counted no-op of the purest kind -"
    echo "  see ex/p1/25-counted-no-op/ - so the script stops instead."
    exit 1
fi

psql -X -q -h "$HOME_NODE" <<SQL 2>&1 | sed 's/^/    /'
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
insert into $TBL (id, n) select g, g from generate_series(1, 2000) g;
SQL
sleep "$SETTLE"

say "1. what level is this node running at"
echo "  as the server reports it:"
psql -X -q -A -t -h "$HOME_NODE" \
     -c "select name, setting from pg_settings
          where name in ('log_min_messages', 'client_min_messages')" \
    2>/dev/null | sed 's/^/    /'
echo ""
echo "  production level assumed: $PROD_LEVEL"
echo ""
cat <<'TXT'
  This phase is not decoration. The defect is a MISMATCH between the level a
  line is written at and the level a node runs at, so neither number means
  anything alone - and a lab node left at debug cannot reproduce the defect
  at all. If this node is more verbose than production, phase 2 will pass and
  production will still be blind.
TXT

say "2. a healthy operation at the production level"
set_level "$PROD_LEVEL" && echo "  level set to $PROD_LEVEL" \
    || echo "  LEVEL_CMD unset - running at whatever the node is already at"
_lines=$(window "$WORK/prod.log" start_move)
echo "  $_lines new log line(s) during the move"
echo ""
echo "  the first few:"
head -5 "$WORK/prod.log" | sed 's/^/    |/'
echo ""
cat <<'TXT'
  The question is not how many lines there are. It is whether the
  ONCE-PER-OPERATION RESULT is one of them - did the move say what it did?
  The chapter's three cases were all results that existed and were invisible:
  the backfill's result, the comparison's verdict, and the refusal to start a
  requested move.

  Grep this window for the outcome. If the move finished and nothing here
  says so, the result is below this level, and phase 3 proves it.
TXT

say "3. the same operation one level down - the diff is the defect"
if [ -z "$LEVEL_CMD" ]; then
    cat <<'TXT'
  skipped - needs LEVEL_CMD, because this phase has to change the server's
  level and put it back.

  What a run would do: repeat the identical move at the debug level, capture
  that window, and diff the two. Everything in the second window and not the
  first is a line production never sees, and the chapter's defect is exactly
  the case where THE RESULT IS IN THAT DIFF.

  It is the most direct reproduction available, because it does not depend on
  guessing what the result line says - whatever appears only at debug is, by
  definition, hidden from production.
TXT
else
    psql -X -q -h "$HOME_NODE" -c "truncate $TBL" >/dev/null 2>&1
    psql -X -q -h "$HOME_NODE" \
         -c "insert into $TBL (id, n) select g, g from generate_series(1, 2000) g" \
         >/dev/null 2>&1
    sleep "$SETTLE"
    set_level "$DEBUG_LEVEL"
    echo "  level set to $DEBUG_LEVEL"
    _dlines=$(window "$WORK/debug.log" start_move)
    echo "  $_dlines new log line(s) at $DEBUG_LEVEL, against $_lines at $PROD_LEVEL"
    echo ""
    echo "  what only $DEBUG_LEVEL said - strip timestamps before reading this:"
    sed -E 's/^[0-9: .TZ+-]+//' "$WORK/debug.log" | sort -u > "$WORK/d.s"
    sed -E 's/^[0-9: .TZ+-]+//' "$WORK/prod.log" | sort -u > "$WORK/p.s"
    comm -23 "$WORK/d.s" "$WORK/p.s" | head -30 | sed 's/^/    +/'
    echo ""
    echo "  ANY ONCE-PER-OPERATION RESULT IN THAT LIST IS THE DEFECT. Not a"
    echo "  weakness, not a tuning preference - the chapter's own finding,"
    echo "  three times over."
    set_level "$PROD_LEVEL"
    echo "  level restored to $PROD_LEVEL"
fi

say "4. quiet when healthy - the half a test usually forgets"
echo "  A long healthy operation should stay quiet. Measuring it as lines per"
echo "  row moved, so the number means something across table sizes:"
psql -X -q -h "$HOME_NODE" -c "truncate $TBL" >/dev/null 2>&1
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n) select g, g from generate_series(1, 20000) g" \
     >/dev/null 2>&1
sleep "$SETTLE"
_big=$(window "$WORK/big.log" start_move)
echo ""
printf "    20000 rows moved, %s log line(s) = %s line(s) per 1000 rows\n" \
    "$_big" "$(echo "$_big" | awk '{printf "%.2f", $1/20}')"
echo ""
cat <<'TXT'
  Compare against phase 2, which moved 2000 rows. LOG ON CHANGE means the
  count tracks TRANSITIONS, not work, so ten times the rows should produce
  roughly THE SAME NUMBER OF LINES. A count that scaled with the rows is
  per-tick logging, and the chapter's stuck move - "a hundred lines of
  activity, and not one word about the blockage" - is what that looks like
  when it matters.

  AND NOTE WHAT THIS PHASE ALONE WOULD REWARD: a build that logs nothing
  scores perfectly. On its own this assertion endorses the defect. It is only
  worth anything beside phase 5.
TXT

say "5. loud when stuck - and once"
echo "  Wedging the move by holding a row it must copy. This is chapter 24's"
echo "  mechanism used as a tool - see ex/p1/24-stuck-prepared/ for what it"
echo "  is and why it survives a restart."
echo ""
if [ -n "$GXID_SQL" ]; then
    # shellcheck disable=SC2059
    psql -X -q -h "$HOME_NODE" -c "$(printf "$GXID_SQL\n" "$TBL")" \
        2>&1 | sed 's/^/    /'
else
    psql -X -q -h "$HOME_NODE" <<SQL 2>&1 | sed 's/^/    /'
begin;
  update $TBL set n = -1 where id = 1;
prepare transaction '$GXID';
SQL
fi
echo ""
echo "  prepared transaction held:"
psql -X -q -A -t -h "$HOME_NODE" \
     -c "select gid from pg_prepared_xacts where gid = '$GXID'" \
     2>/dev/null | sed 's/^/    /'
echo ""
echo "  starting a move that cannot finish, then waiting ${STUCK}s - the"
echo "  chapter's three minutes, because a shorter wait cannot distinguish"
echo "  'says nothing' from 'has not got there yet':"
logs "$HOME_NODE" | wc -l > "$WORK/before"
start_move
sleep "$STUCK"
_b=$(cat "$WORK/before")
logs "$HOME_NODE" | tail -n "+$((_b + 1))" > "$WORK/stuck.log"
_slines=$(wc -l < "$WORK/stuck.log" | tr -d ' ')
echo ""
echo "  $_slines log line(s) in ${STUCK}s while blocked"
echo ""
echo "  the distinct messages, with timestamps stripped and repeats counted:"
sed -E 's/^[0-9: .TZ+-]+//' "$WORK/stuck.log" | sort | uniq -c \
    | sort -rn | head -12 | sed 's/^/    /'
echo ""
cat <<'TXT'
  THREE THINGS TO READ, IN THIS ORDER:

  1. IS THE BLOCKAGE NAMED AT ALL? A line saying what it waits for - a lock,
     a row, a peer - is the pass. Zero such lines is the chapter's defect
     verbatim: "a configuration row, a hundred lines of activity, and not one
     word about the blockage".

  2. IS IT SAID ONCE? The rule is ON CHANGE. A blockage line repeated a
     hundred times in three minutes satisfies 1 and breaks the rule, and it
     is how a log becomes unreadable at exactly the moment somebody needs to
     read it. The repeat counts above are the measurement.

  3. IS ANYTHING ELSE REPEATING? The hundred lines in the chapter's case
     were real activity - a monitor ticking. Per-tick lines with no state
     change are the noise the blockage line has to be found in.

  Phase 4 asked for silence and this phase asks for speech. A build can only
  pass both by logging on change, and that is the finding - neither
  assertion is worth anything without the other.
TXT

say "releasing the block"
psql -X -q -h "$HOME_NODE" -c "rollback prepared '$GXID'" 2>&1 | sed 's/^/    /'
echo "  prepared transactions remaining:"
psql -X -q -A -t -h "$HOME_NODE" \
     -c "select gid from pg_prepared_xacts" 2>/dev/null | sed 's/^/    /'
sleep "$SETTLE"
echo ""
echo "  and whether the move resumed or has to be cancelled by hand:"
for h in $NODES; do
    printf "    %-18s %s\n" "$h" \
        "$(psql -X -q -A -t -h "$h" -c "select count(*) from $TBL" 2>/dev/null)"
done

say "6. the three places the chapter names"
cat <<'TXT'
  The section says three results were below the production level. Each is a
  separate check and only the third is exercised above:

    the backfill's result      a move's bulk copy, once per move. Chapter 22
                               is where the backfill lives; its peer race -
                               "the move stalls, with no log line at all" -
                               is the silent class in the chapter's table.

    the comparison's verdict   the frame comparison of chapter 23, once per
                               run. ex/p1/23-corrupt-and-heal/ asserts on the
                               repaired counter instead, precisely because a
                               verdict that is not logged cannot be read.

    the refusal to start a     a move that will not begin. This one is the
    requested move             worst of the three, because a refusal is a
                               DECISION and the operator's next action
                               depends on knowing it was made.

  A complete run of this directory would repeat phases 2 and 3 for each. The
  diff method in phase 3 is the reusable part: whatever appears only at the
  debug level is hidden from production, whichever subsystem wrote it.
TXT

say "7. the open item"
cat <<'TXT'
  The chapter leaves one thing unresolved, and how it leaves it is the point:

    a move that once refused to flip, survived a three-minute wait, and has
    not recurred across repeated runs since. THE INSTRUMENTATION ADDED
    AFTERWARDS MEANS A RECURRENCE WILL NAME ITS OWN CAUSE, which is the
    useful state for something that happens rarely and cannot be summoned on
    demand.

  That is observability doing something a fix could not: the defect is still
  there, unfound, and it has been made cheap. An intermittent failure that
  explains itself on recurrence costs one incident. One that does not costs a
  diagnostic cycle every time.

  Which is why this directory tests the logging and not the move. A script
  cannot summon a defect that appears once in many runs. It can check that
  the system would be able to say what happened.
TXT

say "cleanup"
rm -rf "$WORK"
echo "  drop table $TBL, remove its configuration rows, and check that no"
echo "  move for it is still outstanding. If LEVEL_CMD was set, confirm the"
echo "  node is back at $PROD_LEVEL."
echo ""
