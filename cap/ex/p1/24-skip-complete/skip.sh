#!/bin/sh
# 24-skip-complete/skip.sh - the round trips that are absent, and the three
# ways a careless version of the same flag would be wrong.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# The chapter's measurement:
#
#   When a write registers nothing on the server - nothing to complete - the
#   reply now says so, and the trigger skips BOTH the prepare and the commit
#   round trips. Measured back to back: 282 to 358 transactions per second at
#   one client (+27%), 803 to 1078 at eight (+34%), with 500 transactions
#   producing 1000 modify calls and ZERO completion calls, and at `half` the
#   flag correctly staying off, all three nodes converging, no
#   prepared-transaction leaks.
#
# And then the part the chapter says is worth more than the speedup - three
# properties of how the flag is built. Each one is a way to get this wrong
# that still passes the obvious test, so each one gets a phase here:
#
#   PHASE 2  it is stamped ONCE in a wrapper around the save, from the
#            transaction map, rather than at each of the five early returns
#            inside - so a return added later cannot forget it.
#
#   PHASE 3  the client ORs IT IN AND NEVER CLEARS IT: a transaction can
#            touch several tables, and one statement that needs no completion
#            must not cancel an earlier one that does. This is the check that
#            matters most, because the failure is silent and it is a LOST
#            COMMIT rather than a slow one.
#
#   PHASE 4  the warning recorded beside it, which is chapter 23's dangerous
#            zero again: the peers' summed affected-row count MUST NOT be
#            used to decide this, because a legitimate zero-row apply is
#            indistinguishable from nothing having happened.
#
# Phase 1 is the speedup, and it is the least interesting phase in the file.
# A faster run with a correct result is pleasant; a faster run that dropped a
# completion is a data loss that looks like an optimisation, and phases 3 and
# 4 are the two shapes that failure takes.
#
# Environment, because no lab host belongs in a file:
#
#   NODES    every node, space separated. The first is the origin.
#   TBL      the table that needs completion (created and dropped)
#   TBL2     a second table, for phase 3. Default "${TBL}_b".
#   N        transactions per measurement, default 500, matching the
#            chapter's own run
#   SETTLE   seconds after a write, default 3
#
# Required, because the rule encoding belongs to the operator tool:
#
#   CFG_COMPLETE  a level for TBL where a write DOES register and the two
#                 phases happen
#   CFG_SKIP      a level where a write registers nothing - the eventual
#                 case the flag was built for
#
# Optional, and without it this script has timings rather than evidence:
#
#   TRACE_SQL  SQL returning the counts of modify calls, completion calls,
#              prepare and commit round trips since a reset. The chapter
#              quotes "1000 modify calls and zero completion calls", so
#              those counters exist somewhere - but no surface for them is
#              printed in this book.
#   RESET_SQL  SQL zeroing those counters, so each phase can be read on its
#              own.
#
#   NODES="a b c" TBL=skipped CFG_COMPLETE=... CFG_SKIP=... \
#     TRACE_SQL="..." RESET_SQL="..." ./skip.sh
#
# WARNING. It creates two tables and leaves them. Drop them afterwards.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name}"
: "${CFG_COMPLETE:?set CFG_COMPLETE - a level where the two phases happen}"
: "${CFG_SKIP:?set CFG_SKIP - a level where a write registers nothing}"
TBL2="${TBL2:-${TBL}_b}"
N="${N:-500}"
SETTLE="${SETTLE:-3}"
TRACE_SQL="${TRACE_SQL:-}"
RESET_SQL="${RESET_SQL:-}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"

say() { echo ""; echo "=== $*"; }

SET_RULE="insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;"

set_rule() {
    psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
         -v tbl="$1" -v cfg="$2" -c "$SET_RULE" 2>&1 | sed 's/^/    /'
}

reset_counters() {
    [ -n "$RESET_SQL" ] && psql -X -q -h "$HOME_NODE" -c "$RESET_SQL" \
        >/dev/null 2>&1
    return 0
}

trace() {
    if [ -n "$TRACE_SQL" ]; then
        psql -X -q -h "$HOME_NODE" -c "$TRACE_SQL" 2>&1 | sed 's/^/      /'
    else
        echo "      (TRACE_SQL not set - the round trips cannot be counted,"
        echo "       so this phase has timings and no direct evidence)"
    fi
}

prepared_xacts() {
    for h in $NODES; do
        _c=$(psql -X -q -A -t -h "$h" \
                  -c "select count(*) from pg_prepared_xacts" 2>/dev/null)
        case "$_c" in '') _c=x ;; esac
        printf '%s=%s ' "$h" "$_c"
    done
    echo ""
}

sums() {
    for h in $NODES; do
        _c=$(psql -X -q -A -t -h "$h" \
                  -c "select coalesce(sum(n), 0) from $1" 2>/dev/null)
        case "$_c" in '') _c=x ;; esac
        printf '%s=%s ' "$h" "$_c"
    done
    echo ""
}

run_n() {
    _tbl="$1"
    _s=$(date +%s)
    _i=1
    while [ "$_i" -le "$N" ]; do
        psql -X -q -h "$HOME_NODE" \
             -c "insert into $_tbl (id, n) values ($_i, 1)" >/dev/null 2>&1
        _i=$((_i + 1))
    done
    _e=$(date +%s)
    echo "$((_e - _s))"
}

say "0. two tables"
echo "origin: $HOME_NODE / nodes: $NODES"
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
drop table if exists $TBL2;
create table $TBL  (id int primary key, n int);
create table $TBL2 (id int primary key, n int);
SQL
sleep "$SETTLE"
echo "  prepared transactions before anything: $(prepared_xacts)"
echo "  Any non-zero here is a leak from an earlier run and has to be"
echo "  cleared before the numbers below mean anything."

say "1. the speedup - the least interesting phase here"
set_rule "$TBL" "$CFG_COMPLETE"
sleep "$SETTLE"
reset_counters
T_COMPLETE=$(run_n "$TBL")
sleep "$SETTLE"
echo "  with completion   : $N inserts in ${T_COMPLETE}s"
trace
psql -X -q -h "$HOME_NODE" -c "truncate $TBL" >/dev/null 2>&1
set_rule "$TBL" "$CFG_SKIP"
sleep "$SETTLE"
reset_counters
T_SKIP=$(run_n "$TBL")
sleep "$SETTLE"
echo "  with the skip     : $N inserts in ${T_SKIP}s"
trace
echo ""
echo "  The chapter measured +27% at one client and +34% at eight, back to"
echo "  back, with a real client. These numbers include a psql start-up per"
echo "  insert and will not reproduce those figures - read the ratio, and"
echo "  read the trace's completion count, which should be ZERO for the"
echo "  second run and N for the first."
echo ""
echo "  prepared transactions after: $(prepared_xacts)"
echo "  Zero on every node. The chapter lists no prepared-transaction leaks"
echo "  as part of the same result, and a leak here would mean the skip"
echo "  skipped a commit rather than a whole protocol."

say "2. the five early returns - a write that takes an unusual path"
echo "The flag is stamped once in a wrapper around the save rather than at"
echo "each early return inside, so that a return added later cannot forget"
echo "it. Exercising three paths that return early for different reasons:"
echo ""
reset_counters
echo "  an insert that conflicts and does nothing:"
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n) values (1, 1)
         on conflict (id) do nothing" 2>&1 | sed 's/^/    /'
echo "  an update matching no row:"
psql -X -q -h "$HOME_NODE" \
     -c "update $TBL set n = 2 where id = -1" 2>&1 | sed 's/^/    /'
echo "  a delete matching no row:"
psql -X -q -h "$HOME_NODE" \
     -c "delete from $TBL where id = -1" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
trace
echo ""
echo "  None of these should leave a prepared transaction behind, and none"
echo "  should hang: $(prepared_xacts)"
echo "  A path that returns early without the flag stamped is the defect"
echo "  this design avoids by construction, and the symptom would be a"
echo "  completion call for a write that registered nothing - visible in the"
echo "  trace as a count that is not zero."

say "3. two tables in one transaction - the OR that must never clear"
echo "THIS IS THE PHASE THAT MATTERS. $TBL is at the skip level and $TBL2"
echo "needs completion. One transaction touches both. The chapter's rule:"
echo "the client ORs the flag in and never clears it, because one statement"
echo "that needs no completion must not cancel an earlier one that does."
echo ""
set_rule "$TBL2" "$CFG_COMPLETE"
sleep "$SETTLE"
reset_counters
echo "  order A - the completing table first, then the skipping one:"
psql -X -q -h "$HOME_NODE" -v ON_ERROR_STOP=1 <<SQL 2>&1 | sed 's/^/    /'
begin;
  insert into $TBL2 (id, n) values (9001, 1);
  insert into $TBL  (id, n) values (9001, 1);
commit;
SQL
sleep "$SETTLE"
trace
echo "  $TBL2 sums: $(sums "$TBL2")"
echo ""
reset_counters
echo "  order B - the skipping table first, then the completing one:"
psql -X -q -h "$HOME_NODE" -v ON_ERROR_STOP=1 <<SQL 2>&1 | sed 's/^/    /'
begin;
  insert into $TBL  (id, n) values (9002, 1);
  insert into $TBL2 (id, n) values (9002, 1);
commit;
SQL
sleep "$SETTLE"
trace
echo "  $TBL2 sums: $(sums "$TBL2")"
echo ""
cat <<'TXT'
    BOTH ORDERS MUST COMPLETE, and $TBL2 must agree on every node in both.
    If order A completes and order B does not, the flag is being SET by the
    last statement rather than ORed across the transaction - which is the
    exact defect the chapter says the design forecloses, and it is a lost
    commit, not a slow one.

    An ordering-dependent result here is the most serious thing this
    directory could find, and it is invisible to any test that uses one
    table per transaction. Note that the obvious test - the one in phase 1 -
    uses one table per transaction.
TXT

say "4. the dangerous zero - a write that legitimately affects no rows"
echo "The chapter records the warning explicitly: the peers' summed"
echo "affected-row count must NOT decide the skip, because a legitimate"
echo "zero-row apply is indistinguishable from nothing having happened."
echo ""
echo "So: a write to $TBL2 - which needs completion - whose effect on the"
echo "peers is zero rows, while still registering something."
reset_counters
psql -X -q -h "$HOME_NODE" -v ON_ERROR_STOP=1 <<SQL 2>&1 | sed 's/^/    /'
begin;
  update $TBL2 set n = n where id = 9001;
commit;
SQL
sleep "$SETTLE"
trace
echo ""
echo "  An update setting a column to its own value changes no data and is"
echo "  still a write that registers. The completion call must be PRESENT."
echo "  If the trace shows zero completions here, the decision is being made"
echo "  from an affected-row count somewhere, and the chapter's warning has"
echo "  been re-introduced."
echo ""
echo "  prepared transactions: $(prepared_xacts)"

say "5. what a version skew would show, and why it is not here"
cat <<'TXT'
  The third property is that the flag's sense is deliberately negative, so
  the protocol default - false, "do call complete" - is the OLD behaviour.
  That is what makes it safe across a version skew: a peer that has never
  heard of the flag sends nothing, the field reads false, and the cluster
  does the two phases as it always did.

  Testing it needs two builds in one cluster, one of them predating the
  flag, which is a release-engineering exercise rather than a shell script -
  so it is NOT tested here and should not be reported as passing. The
  chapters make the same argument about hashes and checksums in 21 and 23,
  and the shape is worth recognising: a default that means "the old way"
  turns a protocol addition into something that cannot break a mixed
  cluster.
TXT
echo ""
echo "final prepared transactions: $(prepared_xacts)"
echo "final $TBL2 sums: $(sums "$TBL2")"
echo ""
