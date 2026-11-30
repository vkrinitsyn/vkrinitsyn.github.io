#!/bin/sh
# 12-subterm-order/run.sh - the whole example, across the nodes.
#
# Illustrative: needs a cluster of three or more nodes. Nothing here was run
# for the book.
#
# Hosts come from the environment. No host, path or key belonging to anybody's
# cluster is written into this file.
#
#   export NODES="host-a host-b host-c"     # reachable by psql
#   export PGDATABASE=... PGUSER=...        # and PGPASSWORD or ~/.pgpass
#   export CFG_TWO=...                      # the encoded level, from the
#                                           # operator tool - never by hand
#   ./run.sh

set -e

: "${NODES:?set NODES to a space-separated list of hosts}"
: "${CFG_TWO:?set CFG_TWO from the operator tool, do not hand-write it}"

ROUNDS="${ROUNDS:-200}"
FIRST=$(echo "$NODES" | awk '{print $1}')

echo "=== 1. setup, on $FIRST only ==="
psql -h "$FIRST" -v two="$CFG_TWO" -f setup.sql

echo
echo "=== 2. $ROUNDS single-statement transactions from every node at once ==="
# Started together and waited for together. Each psql pauses a random
# fraction of a second first, so the bursts overlap rather than queue.
for h in $NODES; do
    psql -h "$h" -v origin="$h" -v rounds="$ROUNDS" -f interleave.sql \
         > "order-burst-$h.log" 2>&1 &
done
wait
grep -h 'mine_here' -A2 order-burst-*.log || true

echo
echo "=== 3. the order each node applied in ==="
for h in $NODES; do
    echo "--- $h ---"
    psql -h "$h" -f order.sql
done

echo
echo "=== 4. the digests, side by side ==="
# The one line that answers the chapter. Every node should print the same
# 32-character digest.
for h in $NODES; do
    printf '%-24s ' "$h"
    psql -h "$h" -At -c "select md5(string_agg(origin || ':' || n, ',' order by ctid)) from ordered_write"
done

echo
echo "=== 5. three writes to one key, from two nodes at once ==="
SECOND=$(echo "$NODES" | awk '{print $2}')
if [ -z "$SECOND" ]; then
    echo "only one node in NODES - skipping"
else
    psql -h "$FIRST"  -v tag=a -f one-key.sql > one-key-a.log 2>&1 &
    psql -h "$SECOND" -v tag=b -f one-key.sql > one-key-b.log 2>&1 &
    wait
    cat one-key-a.log one-key-b.log
    echo
    echo "--- the row, on every node ---"
    for h in $NODES; do
        printf '%-24s ' "$h"
        psql -h "$h" -At -c "select v from one_key where k = 'x'"
    done
fi

echo
echo "If the digests in step 4 differ, or step 5 ends at a value not ending"
echo "in 3, or two nodes disagree about it, that contradicts the chapter."
echo "Keep the logs and say which nodes."
