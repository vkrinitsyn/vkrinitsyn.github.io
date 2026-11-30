#!/bin/sh
# 22-purge-keeps-last-copy/purge.sh - build the three rows a purge refuses to
# delete, run the purge, and see which of the three the reason tells apart.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# The chapter's rule, read as a condition rather than as a reassurance:
#
#   A PURGE NEVER DELETES THE LAST COPY. A stale row goes only once a LIVE
#   holder inside the table's scope answers WITH THE SAME CHECKSUM for that
#   key. A row no other node holds is kept and counted in the job's reason.
#
# That is a conjunction - live, and same checksum - so it has three ways to
# fail, and the chapter names one of them. This script constructs all three
# on purpose and then asks the cleanup what it says about each:
#
#   MATCHING    a stale row an owner also holds, same content. Should be
#               deleted. It is the control: if this survives, the purge did
#               not run and the rest of the output means nothing.
#   LAST COPY   a row no owner holds at all. The chapter says it is kept and
#               counted in the reason. This is the named case.
#   DIVERGENT   a row an owner holds with DIFFERENT content. The rule keeps
#               it too, by the same clause, and the chapter does not say so.
#               Whether the reason distinguishes it from a last copy is the
#               question this directory exists to ask, because the two want
#               opposite responses: a last copy is working as designed, and
#               a divergent row is chapter 23's business.
#
# The three are built by writing DIRECTLY ON A DETACHED OLD HOLDER after the
# move has flipped. Once the rule changes, that node is outside the table's
# fan-out, so a local insert or update there does not replicate - which is
# the chapter's own mechanism used as a construction tool. If local writes on
# a detached holder DO replicate on this build, phase 2 will say so and the
# experiment stops there, having found something better than it went looking
# for.
#
# Phase 6 is the second question: the rule says a LIVE holder, so a purge run
# while a node is down must keep rows it would otherwise delete. The effect
# stays safe; the REPORTED COUNT moves. Two runs a week apart are then not
# two measurements of the same thing, and nothing in the chapter says the
# reason records which nodes answered.
#
# Environment, because no lab host belongs in a file:
#
#   NODES       every node, space separated. The first is the origin.
#   TBL         the table (created and dropped)
#   ROWS        rows to load, default 1000
#   SETTLE      seconds after a write, default 3
#   TIMEOUT     seconds to wait for the move, default 120
#   CFG_BEFORE  placement rule, encoded by the operator tool: the first set
#   CFG_AFTER   placement rule: a DISJOINT second set
#
# Required, and this is the honest part: THIS BOOK NAMES NEITHER THE CLEANUP
# JOB NOR ITS REPORT. Chapter 22 says a separate cleanup job reports how many
# stale rows exist, summed across members, and purges when asked; chapter 29
# is the operator's surface. No call is printed in either. Supply them:
#
#   REPORT_SQL  SQL reporting stale rows for this table without deleting
#   PURGE_SQL   SQL running the cleanup WITH purge for this table
#   JOB_SQL     SQL returning the cleanup job's rows including its reason -
#               the reason is the whole subject of phases 4 and 5
#
# Optional, for phase 6:
#
#   DOWN_NODE   a node to stop and start
#   STOP_CMD    command to stop it, with %s for the host
#   START_CMD   command to start it, with %s for the host
#
#   NODES="a b c d" TBL=purged CFG_BEFORE=... CFG_AFTER=... \
#     REPORT_SQL="..." PURGE_SQL="..." JOB_SQL="..." ./purge.sh
#
# WARNING. This script DELETES ROWS, which no other example in this tree
# does - that is what a purge is. It deletes them only from the table it
# created itself. It leaves that table in place at the end, with whatever the
# purge kept, so the final state can be inspected. Drop it and remove its
# yt_config row afterwards.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name}"
: "${CFG_BEFORE:?set CFG_BEFORE to the first placement rule, encoded}"
: "${CFG_AFTER:?set CFG_AFTER to the second placement rule - a DISJOINT set}"
: "${REPORT_SQL:?set REPORT_SQL - this book does not name the cleanup report}"
: "${PURGE_SQL:?set PURGE_SQL - this book does not name the purge call}"
: "${JOB_SQL:?set JOB_SQL - the reason is what phases 4 and 5 are about}"
ROWS="${ROWS:-1000}"
SETTLE="${SETTLE:-3}"
TIMEOUT="${TIMEOUT:-120}"
DOWN_NODE="${DOWN_NODE:-}"
STOP_CMD="${STOP_CMD:-}"
START_CMD="${START_CMD:-}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"

# The three ids under study, outside the loaded range so they cannot collide.
ID_MATCH=$((ROWS + 1))
ID_LAST=$((ROWS + 2))
ID_DIVERGE=$((ROWS + 3))

say() { echo ""; echo "=== $*"; }

SET_RULE="insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;"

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

count_on() {
    psql -X -q -A -t -h "$1" -c "select count(*) from $TBL" 2>/dev/null
}

# What each node answers for one id: the value, a dash for no such row, x for
# a node that could not be asked. The difference between dash and x carries
# the whole of phase 6.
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

counts() {
    for h in $NODES; do
        _c=$(count_on "$h")
        case "$_c" in '') _c=x ;; esac
        printf '%s=%s ' "$h" "$_c"
    done
    echo ""
}

holders_now() {
    for h in $NODES; do
        _c=$(count_on "$h")
        case "$_c" in ''|0) continue ;; esac
        printf '%s ' "$h"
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
OLD_HOLDERS="$(holders_now)"
echo "holders under the first rule: $OLD_HOLDERS"
printf '  '
counts

say "1. the move, run to completion"
set_rule "$CFG_AFTER" || exit 1
_t=0
while [ "$_t" -lt "$TIMEOUT" ]; do
    _new="$(holders_now)"
    _n=0
    for h in $_new; do _n=$((_n + 1)); done
    _o=0
    for h in $OLD_HOLDERS; do _o=$((_o + 1)); done
    [ "$_n" -gt "$_o" ] && break
    _t=$((_t + 1))
    sleep 1
done
sleep "$SETTLE"
printf '  '
counts
echo ""
echo "Every node should still hold $ROWS - the move deletes nothing. The"
echo "old holders are now stale holders: rows on nodes the routing does not"
echo "place them on."

# The first old holder is where the three cases are built.
STALE_NODE="$(echo "$OLD_HOLDERS" | awk '{print $1}')"
OWNER=""
for h in $NODES; do
    case " $OLD_HOLDERS " in *" $h "*) continue ;; esac
    OWNER="$h"
    break
done
if [ -z "$OWNER" ]; then
    echo "no node outside the old holder set, so CFG_AFTER was not disjoint."
    exit 1
fi
echo "building the three cases on $STALE_NODE; owner side read from $OWNER"

say "2. build the three cases, by writing locally on a detached holder"
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n) values ($ID_MATCH, 1)"
sleep "$SETTLE"
echo "MATCHING   id=$ID_MATCH written through the cluster, so every holder has it:"
printf '  '
values "$ID_MATCH"

psql -X -q -h "$STALE_NODE" \
     -c "insert into $TBL (id, n) values ($ID_LAST, 1)" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
echo "LAST COPY  id=$ID_LAST inserted only on $STALE_NODE:"
printf '  '
values "$ID_LAST"
echo "  If any other node answers 1, the local write replicated, $STALE_NODE"
echo "  is not detached, and this experiment cannot be built this way. Stop"
echo "  and report that instead - it is a bigger finding than the one here."

psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n) values ($ID_DIVERGE, 1)"
sleep "$SETTLE"
psql -X -q -h "$STALE_NODE" \
     -c "update $TBL set n = 99 where id = $ID_DIVERGE" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
echo "DIVERGENT  id=$ID_DIVERGE is 1 on the owners and 99 on $STALE_NODE:"
printf '  '
values "$ID_DIVERGE"

say "3. what the cleanup REPORTS before deleting anything"
psql -X -q -h "$HOME_NODE" -c "$REPORT_SQL" 2>&1 | sed 's/^/  /'
echo ""
echo "A count, summed across members. Note what it is NOT: a breakdown by"
echo "why each row would survive."

say "4. the purge"
psql -X -q -h "$HOME_NODE" -c "$PURGE_SQL" 2>&1 | sed 's/^/  /'
sleep "$SETTLE"
echo ""
echo "The job row, which is where the reason lives:"
psql -X -q -h "$HOME_NODE" -c "$JOB_SQL" 2>&1 | sed 's/^/  /'

say "5. which of the three survived, and where"
for _id in "$ID_MATCH:MATCHING" "$ID_LAST:LAST COPY" "$ID_DIVERGE:DIVERGENT"
do
    _i=$(echo "$_id" | cut -d: -f1)
    _l=$(echo "$_id" | cut -d: -f2)
    printf '  %-10s id=%-6s ' "$_l" "$_i"
    values "$_i"
done
echo ""
echo "Then the same three read from an owner only, which is what an"
echo "application sees:"
for _i in "$ID_MATCH" "$ID_LAST" "$ID_DIVERGE"; do
    _v=$(psql -X -q -A -t -h "$OWNER" \
              -c "select coalesce(max(n)::text, '(nothing)') from $TBL
                   where id = $_i" 2>/dev/null)
    printf '  id=%-6s on %s: %s\n' "$_i" "$OWNER" "${_v:-x}"
done

if [ -z "$DOWN_NODE" ] || [ -z "$STOP_CMD" ] || [ -z "$START_CMD" ]; then
    say "6. skipped (needs DOWN_NODE, STOP_CMD and START_CMD)"
    echo "Phase 6 runs the same purge with one node stopped, to see whether"
    echo "the reported count depends on who answered."
else
    say "6. the same purge with $DOWN_NODE stopped"
    # shellcheck disable=SC2059
    printf "$STOP_CMD\n" "$DOWN_NODE" | sh 2>&1 | sed 's/^/    /'
    sleep "$SETTLE"
    echo "  report with $DOWN_NODE down:"
    psql -X -q -h "$HOME_NODE" -c "$REPORT_SQL" 2>&1 | sed 's/^/    /'
    psql -X -q -h "$HOME_NODE" -c "$PURGE_SQL" 2>&1 | sed 's/^/    /'
    sleep "$SETTLE"
    psql -X -q -h "$HOME_NODE" -c "$JOB_SQL" 2>&1 | sed 's/^/    /'
    # shellcheck disable=SC2059
    printf "$START_CMD\n" "$DOWN_NODE" | sh 2>&1 | sed 's/^/    /'
    sleep "$SETTLE"
    echo "  after $DOWN_NODE is back:"
    printf '    '
    counts
    echo "  $DOWN_NODE deleted nothing on its own behalf while it was down, so"
    echo "  it rejoins holding whatever it held. A purge is local - each"
    echo "  member deletes its own rows and nothing replicates - which makes"
    echo "  purged a per-node fact rather than a cluster-wide one."
fi

say "7. what to read from it"
cat <<'TXT'
  Phase 5 is the finding, in two blocks.

  THE CONTROL FIRST. The matching row must be gone from the stale holder and
  present on the owners. If it survived, the purge did not run and nothing
  else in the output is evidence.

  THEN THE TWO KEPT ROWS, and the question is not whether they survived -
  the rule says they must - but whether the JOB'S REASON in phase 4 tells
  them apart. A last copy is the rule working as designed and wants no
  action. A divergent row is a different situation with a different owner:
  chapter 23's repair, not the cleanup's. If both appear in one count of
  rows kept, an operator reading that number cannot tell a healthy cluster
  from one with divergence in it, and the chapter's sentence about a row no
  other node holds being counted in the reason covers only the first.

  THE OWNER-SIDE READS are the uncomfortable part. The last-copy row now
  exists on exactly one node, and that node is not allowed to serve it. It
  is protected from deletion by the rule, invisible to any read that
  respects the placement, and reported as lost by nothing, because it was
  not lost. A purge that deleted it would have been data loss; a purge that
  keeps it produces a row that exists and cannot be found. Nothing in this
  chapter moves it to an owner. The rule is right - the state it leaves is
  not a resting place, and the chapter presents it as one.

  WHAT A CLEAN RUN DOES NOT PROVE. Phase 2 constructs its cases by writing
  on a detached holder, which is not how divergence or an orphan arises in
  production - those come from the fill losing a race, a node missing
  subterms, or a repair interrupted. The purge's decision should not care
  how a row got there, and that is the assumption this script makes.
TXT
echo ""
