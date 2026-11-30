#!/bin/sh
# 24-transfer/transfer.sh - one decision landing in two boundaries, with the
# constraint that spans them, under concurrent writers.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# This is the case the mechanism exists for, and the chapter's own table says
# what it costs:
#
#   | one decision landing in two boundaries at once | a two-phase commit
#   | across both | this chapter's mechanism, at about 8 ms of the origin's
#   | waiting on this wire |
#
# A transfer is the stock example and chapter 06 is at pains to say that
# transactions are NOT ABOUT MONEY - the shape is what matters: two rows in
# two boundaries, and an invariant that is a statement about both of them at
# once. This script uses balances because they make the invariant checkable
# in one query, not because the mechanism is financial.
#
# THE INVARIANT IS THE EXPERIMENT. The sum of all balances must be constant,
# and no balance may go negative. Those are exactly the two things that a
# cluster without a two-phase commit cannot hold across a boundary, and the
# chapter's argument is that they are business rules rather than database
# preferences. Phase 4 runs CONCURRENT transfers in both directions and then
# checks both, because a single serial transfer tells you almost nothing - a
# cluster with no coordination at all gets a serial transfer right.
#
# Phase 5 is the one that makes the price concrete, and it is the reason this
# directory is not just a correctness check. The chapter's last row says the
# entire two-phase apparatus costs 0.14 ms at the eventual level "because
# they do not happen", and concludes:
#
#   The price of this chapter's mechanism is not a property of the cluster;
#   it is a property of the table you turned it on for.
#
# So phase 5 runs the SAME transfers against a table configured eventual,
# where the invariant is not defended, and prints both timings. The
# comparison is the chapter's sentence made into two numbers - and the
# eventual run is expected to be fast AND WRONG, which is the point.
#
# Environment, because no lab host belongs in a file:
#
#   NODES    every node, space separated. The first is the origin.
#   TBL      the accounts table (created and dropped)
#   N        transfers per writer, default 200
#   WRITERS  concurrent writers, default 4
#   SETTLE   seconds after a write, default 3
#
# Required, because the rule encoding belongs to the operator tool:
#
#   CFG_SPLIT    place the table so that account 1 and account 2 fall in
#                DIFFERENT boundaries, and set the level that defends a
#                cross-boundary constraint
#   CFG_EVENTUAL the same table at the eventual level, for phase 5
#
#   NODES="a b c" TBL=accounts CFG_SPLIT=... CFG_EVENTUAL=... ./transfer.sh
#
# WARNING. Phase 5 deliberately runs a workload that is expected to CORRUPT
# the invariant, on this script's own table. That is the demonstration. Do
# not point CFG_EVENTUAL at anything else.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the accounts table name}"
: "${CFG_SPLIT:?set CFG_SPLIT - the two accounts must land in different boundaries}"
: "${CFG_EVENTUAL:?set CFG_EVENTUAL - phase 5 needs the same table at eventual}"
N="${N:-200}"
WRITERS="${WRITERS:-4}"
SETTLE="${SETTLE:-3}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"
OTHER="$(echo "$NODES" | awk '{print $2}')"
: "${OTHER:?NODES needs at least two hosts}"

say() { echo ""; echo "=== $*"; }

SET_RULE="insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;"

set_rule() {
    psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
         -v tbl="$TBL" -v cfg="$1" -c "$SET_RULE" 2>&1 | sed 's/^/    /'
}

invariant() {
    psql -X -q -A -t -h "$HOME_NODE" <<SQL 2>/dev/null
select 'sum=' || coalesce(sum(balance), 0)
    || ' min=' || coalesce(min(balance), 0)
    || ' rows=' || count(*)
  from $TBL;
SQL
}

# One transfer, as one transaction, originating on whichever node is given.
# The guard is in the statement: a balance may not go negative.
transfer() {
    psql -X -q -h "$1" -v ON_ERROR_STOP=1 >/dev/null 2>&1 <<SQL
begin;
  update $TBL set balance = balance - 1
   where id = $2 and balance >= 1;
  update $TBL set balance = balance + 1
   where id = $3
     and exists (select 1 from $TBL where id = $2);
commit;
SQL
}

run_writers() {
    _label="$1"
    _start=$(date +%s)
    _w=0
    while [ "$_w" -lt "$WRITERS" ]; do
        (
            _i=0
            while [ "$_i" -lt "$N" ]; do
                if [ $((_i % 2)) -eq 0 ]; then
                    transfer "$HOME_NODE" 1 2
                else
                    transfer "$OTHER" 2 1
                fi
                _i=$((_i + 1))
            done
        ) &
        _w=$((_w + 1))
    done
    wait
    _end=$(date +%s)
    sleep "$SETTLE"
    echo "  $_label: $((WRITERS * N)) transfers in $((_end - _start))s"
    echo "  invariant: $(invariant)"
}

say "0. two accounts, placed in different boundaries"
echo "origin: $HOME_NODE / other: $OTHER / nodes: $NODES"
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, balance int not null check (balance >= 0));
SQL
sleep "$SETTLE"
set_rule "$CFG_SPLIT"
sleep "$SETTLE"
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, balance) values (1, 1000), (2, 1000)"
sleep "$SETTLE"
echo "  invariant at the start: $(invariant)"
echo ""
echo "  sum must be 2000 for the rest of this run, whatever happens to the"
echo "  individual balances. That is the constraint that spans the boundary,"
echo "  and defending it is the only thing the two phases are buying."

say "1. one transfer, serially - the check that proves almost nothing"
transfer "$HOME_NODE" 1 2
sleep "$SETTLE"
echo "  invariant: $(invariant)"
echo ""
echo "  A cluster with no coordination whatsoever gets this right. It is here"
echo "  so that a failure at this point stops the run before the interesting"
echo "  part, not because it is evidence of anything."

say "2. the cost of one transfer, measured"
_s=$(date +%s%N 2>/dev/null || date +%s)
_i=0
while [ "$_i" -lt 20 ]; do
    transfer "$HOME_NODE" 1 2
    transfer "$HOME_NODE" 2 1
    _i=$((_i + 1))
done
_e=$(date +%s%N 2>/dev/null || date +%s)
echo "  40 cross-boundary transfers from one client."
echo "  elapsed(ns or s): $((_e - _s))"
echo ""
echo "  The chapter prices the origin's wait at about 8 ms on its wire. This"
echo "  number includes psql start-up per statement and is therefore an"
echo "  upper bound on it by a wide margin - it is here for the comparison"
echo "  in phase 5, not as a measurement of the protocol."

say "3. concurrent transfers in both directions"
run_writers "cross-boundary, defended"
echo ""
echo "  sum must still be 2000 and min must be >= 0. A sum that moved is the"
echo "  finding: it would mean a decision landed in one boundary and not the"
echo "  other, which is the failure the whole chapter is about."

say "4. the same workload at the eventual level"
echo "Reconfiguring the SAME table to eventual, where nothing defends a"
echo "constraint that spans the boundary."
set_rule "$CFG_EVENTUAL"
sleep "$SETTLE"
psql -X -q -h "$HOME_NODE" \
     -c "update $TBL set balance = 1000 where id in (1, 2)"
sleep "$SETTLE"
echo "  reset: $(invariant)"
run_writers "eventual, undefended"

say "5. the two numbers, and what they are for"
cat <<'TXT'
  Phase 3 against phase 4: the same transfers, the same nodes, the same
  client count, one configuration row apart.

  The eventual run should be FASTER AND WRONG. Faster because, as the
  chapter's table says, at that level the two phases cost 0.14 ms together
  "because they do not happen". Wrong because a sum that is no longer 2000,
  or a balance below zero, is the constraint failing - and the CHECK
  constraint is local to each node, so it cannot see a total that is only
  wrong when the two copies are read together.

  If the eventual run's invariant holds, that is not a refutation but it is
  not a confirmation either: the window is narrow, and a lab fast enough or
  a workload small enough may simply not hit it. Raise WRITERS and N before
  concluding the level makes no difference. A corrupted invariant here is
  definite; an intact one is not.

  And the sentence both numbers exist to support: the price of this
  mechanism is not a property of the cluster, it is a property of the table
  you turned it on for. Phase 3 and phase 4 are the same cluster.
TXT
echo ""
echo "final: $(invariant)"
echo ""
