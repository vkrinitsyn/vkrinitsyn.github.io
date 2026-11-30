#!/usr/bin/env bash
# 01-cap-partition/partition.sh - isolate this node from the other two, or heal.
#
# Illustrative: run on node 3 of a three-node lab. It needs the addresses of the
# other two nodes and the privilege to change packet filter rules. Every command
# is printed before it runs, and `heal` is idempotent.
#
#   export NODE1=... NODE2=...
#   ./partition.sh isolate
#   ./partition.sh heal
#
# The cluster speaks on one port per node; set YT_PORT if the lab does not use
# the default. Only cluster traffic is dropped, so psql on this node keeps
# working - which is the point: the minority side must stay reachable for a
# reader, or there is nothing to observe.
set -euo pipefail

N1=${NODE1:?set NODE1 to the address of node 1}
N2=${NODE2:?set NODE2 to the address of node 2}
PORT=${YT_PORT:-28771}
CHAIN=ytcap

say() { printf '+ %s\n' "$*"; }
run() { say "$*"; "$@"; }

case "${1:-}" in
isolate)
    run sudo iptables -N "$CHAIN" 2>/dev/null || true
    run sudo iptables -F "$CHAIN"
    for h in "$N1" "$N2"; do
        run sudo iptables -A "$CHAIN" -s "$h" -p tcp --dport "$PORT" -j DROP
        run sudo iptables -A "$CHAIN" -d "$h" -p tcp --dport "$PORT" -j DROP
    done
    run sudo iptables -C INPUT  -j "$CHAIN" 2>/dev/null \
        || run sudo iptables -I INPUT  -j "$CHAIN"
    run sudo iptables -C OUTPUT -j "$CHAIN" 2>/dev/null \
        || run sudo iptables -I OUTPUT -j "$CHAIN"
    echo "isolated: cluster traffic to and from $N1 and $N2 is dropped"
    echo "this node is now the minority side; psql here still works"
    ;;
heal)
    run sudo iptables -D INPUT  -j "$CHAIN" 2>/dev/null || true
    run sudo iptables -D OUTPUT -j "$CHAIN" 2>/dev/null || true
    run sudo iptables -F "$CHAIN" 2>/dev/null || true
    run sudo iptables -X "$CHAIN" 2>/dev/null || true
    echo "healed: no rules left behind"
    echo "watch this node catch up on its own - it is not told to (ch13)"
    ;;
*)
    echo "usage: $0 isolate|heal" >&2
    exit 2
    ;;
esac
