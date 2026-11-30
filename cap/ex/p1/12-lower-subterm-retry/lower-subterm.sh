#!/bin/sh
# 12-lower-subterm-retry/lower-subterm.sh - the refusal, and the retry.
#
# Illustrative: needs a cluster of three or more nodes. Nothing here was run
# for the book. Hosts come from the environment; no host, key or path from
# anybody's cluster appears in this file.
#
# The chapter's rule:
#
#   A write arriving with a lower subterm after a higher one has already
#   committed on that node is refused with 40001, and the origin retries with
#   a higher subterm.
#
# A subterm is taken at a transaction's FIRST statement. So the shape that
# produces a lower subterm arriving later is simply a slow transaction:
#
#   session A   first statement at t0   ->  subterm S
#   session B   first statement at t1   ->  subterm S+k   (t1 > t0)
#   session B   commits at t2
#   session A   commits at t3           ->  arrives with S, after S+k landed
#
# Holding A open across B's whole transaction is the entire trick, and the
# fifo is how one shell script holds a psql session open while running another.
#
# Usage:
#   export NODES="host-a host-b host-c"
#   export PGDATABASE=... PGUSER=...
#   export CFG_TWO=...          # from the operator tool, never hand-written
#   ./lower-subterm.sh

set -eu

: "${NODES:?set NODES to a space-separated list of hosts}"
: "${CFG_TWO:?set CFG_TWO from the operator tool, do not hand-write it}"

A=$(echo "$NODES" | awk '{print $1}')
B=$(echo "$NODES" | awk '{print $2}')
: "${B:?this example needs at least two hosts in NODES}"

say() { printf '\n== %s\n' "$*"; }

say "setup, on $A"
psql -h "$A" -v two="$CFG_TWO" -f setup.sql

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fifo="$work/a-in"
mkfifo "$fifo"

say "session A opens on $A and takes its subterm"
# ON_ERROR_STOP off: the refusal is the expected result, and stopping on it
# would throw away the output that is the point of the example.
( psql -X -h "$A" -v ON_ERROR_STOP=0 -f "$fifo" ) &
a_pid=$!
exec 3>"$fifo"
tell() { printf '%s\n' "$*" >&3; }

tell "\echo '--- A: opening, and taking a subterm at the first statement ---'"
tell "begin;"
tell "select pg_backend_pid() as a_backend;"
# This is A's first statement in the transaction, so A's subterm is fixed here.
tell "update ledger set balance = balance - 10, last_by = 'A', attempts = attempts + 1 where id = 1;"
tell "select balance as a_sees_now from ledger where id = 1;"

sleep 2

say "session B runs a whole transaction on $B and commits"
echo "   B starts after A's first statement, so B's subterm is higher."
psql -X -h "$B" -v ON_ERROR_STOP=0 <<'SQL'
\echo '--- B: later subterm, and it commits first ---'
begin;
update ledger set balance = balance - 20, last_by = 'B', attempts = attempts + 1
 where id = 1;
commit;
select balance as b_committed, last_by, attempts from ledger where id = 1;
SQL

say "session A commits - with the lower subterm, after B's landed"
echo "   Expect 40001. Anything else is reported below, not hidden."
tell "\echo '--- A: committing a subterm lower than one already applied ---'"
tell "commit;"
tell "select balance as a_sees_after_commit, last_by, attempts from ledger where id = 1;"

sleep 2

say "A retries - in a NEW transaction, which is what takes a new subterm"
# This is the chapter's sentence made operational. The retry is not a repeat
# of the statement inside the same transaction: the subterm was taken at the
# first statement, so the transaction has to end before a higher one exists
# to retry under. See why-not-in-plpgsql.sql for why that rules out the
# obvious place to put the loop.
tell "\echo '--- A: second attempt, new transaction, new subterm ---'"
tell "begin;"
tell "update ledger set balance = balance - 10, last_by = 'A-retry', attempts = attempts + 1 where id = 1;"
tell "commit;"
tell "select balance, last_by, attempts from ledger where id = 1;"

sleep 2
exec 3>&-
wait "$a_pid" || true

say "the row, on every node"
for h in $NODES; do
    printf '%-24s ' "$h"
    psql -h "$h" -At -F ' | ' \
         -c "select balance, last_by, attempts from ledger where id = 1"
done

cat <<'MSG'

What to read in the above:

  1. Did A's first commit fail, and with 40001? That is the chapter's rule.
     40P01 instead means a deadlock was detected, which is also retryable and
     is a different mechanism. A clean commit means the two transactions did
     not actually overlap - lengthen the sleep and run it again.
  2. Did the retry succeed? It is a new transaction, so a new subterm.
  3. Is the balance 970 on every node, with attempts = 2?
     1000 - 20 (B) - 10 (A's retry) = 970, and two increments of `attempts`
     survived - B's and the retry's. A's first attempt incremented it too and
     that increment rolled back with the rest of the transaction, which is
     what a refusal is supposed to look like. If some node reads 960, or
     attempts = 3, a refused write was applied somewhere: that contradicts the
     chapter and is worth keeping every log for.
MSG
