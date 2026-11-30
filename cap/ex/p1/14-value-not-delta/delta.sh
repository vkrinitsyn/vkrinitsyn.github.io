#!/bin/sh
# 14-value-not-delta/delta.sh - the delta setting changes the refusal, not the
# wire.
#
# Illustrative: needs a cluster of at least two reachable nodes. Nothing here
# was run for the book. Hosts come from the environment; no host, key or path
# from anybody's cluster appears in this file.
#
# The chapter:
#
#   A session may declare that its statements are increments
#   (yt_cluster.delta = on, off by default), and that changes the refusal code
#   for a changed row from 55409 to the retryable 40001. It does NOT change
#   what crosses the wire.
#
# Two claims, so two checks, and the second is the one worth the trouble:
#
#   1 the error code differs between the two settings
#   2 the change stream on a receiving node does NOT
#
# A reader who takes the setting for a change in the protocol will expect
# peers to be able to re-apply an increment, and from there to expect that
# apply order does not matter. It does. The setting is about what the ORIGIN
# is told when its row moved under it, and nothing else.
#
# Usage:
#   export NODES="host-a host-b host-c"
#   export PGDATABASE=... PGUSER=...
#   export CFG_TWO=...        # from the operator tool, never hand-written
#   ./delta.sh

set -eu

: "${NODES:?set NODES to a space-separated list of hosts}"
: "${CFG_TWO:?set CFG_TWO from the operator tool, do not hand-write it}"

A=$(echo "$NODES" | awk '{print $1}')
B=$(echo "$NODES" | awk '{print $2}')
: "${B:?this example needs at least two hosts in NODES}"

say() { printf '\n== %s\n' "$*"; }

say "setup, on $A"
psql -h "$A" -v two="$CFG_TWO" -f setup.sql

# One round: hold a transaction open on A past a committed write on B, so A's
# row has moved under it, then let A commit and record the SQLSTATE.
#
# VERBOSITY verbose makes psql print the SQLSTATE, which is the entire output
# this example needs.
round() {
    setting="$1"
    work=$(mktemp -d)
    fifo="$work/in"
    mkfifo "$fifo"
    ( psql -X -h "$A" -v ON_ERROR_STOP=0 -f "$fifo" ) \
        > "round-$setting.log" 2>&1 &
    client=$!
    exec 4>"$fifo"
    tell() { printf '%s\n' "$*" >&4; }

    tell "\\set VERBOSITY verbose"
    tell "set yt_cluster.delta = $setting;"
    tell "show yt_cluster.delta;"
    tell "begin;"
    tell "update accounts set amount = amount - 10, last_by = 'A' where id = 7;"

    sleep 2

    psql -X -h "$B" -At -c \
        "update accounts set amount = amount - 1, last_by = 'B' where id = 7" \
        >> "round-$setting.log" 2>&1

    sleep 2

    tell "commit;"
    tell "select amount, last_by from accounts where id = 7;"
    sleep 2
    exec 4>&-
    wait "$client" || true
    rm -rf "$work"

    echo "--- yt_cluster.delta = $setting ---"
    grep -E "SQLSTATE|ERROR|amount|delta" "round-$setting.log" || true
}

say "round 1: yt_cluster.delta = off (the default)"
echo "   expect a refusal that says DO NOT RETRY - 55409, a conflicting row."
round off

say "resetting the row"
psql -h "$A" -At \
     -c "update accounts set amount = 80, last_by = null where id = 7" \
     > /dev/null

say "round 2: yt_cluster.delta = on"
echo "   expect 40001 - the same situation, declared retryable."
round on

cat <<'MSG'

What to read in the two rounds:

  1. The SQLSTATE differs: 55409 with the setting off, 40001 with it on. One
     says review this, the other says retry it, and the difference is the
     session's declaration that its statements are increments.
  2. Nothing else differs. In particular, run on-the-wire.sql on a receiving
     node across both rounds: the change stream carries a row image with a
     computed amount in it both times. If the setting had changed the
     protocol, the second round's stream would carry an operation.
  3. Which makes the setting a PROMISE, not a mechanism. It tells the cluster
     that re-running this statement against a changed row is safe, so a
     conflict may be surfaced as retryable. Whether that is true of your
     statement is your claim and not the cluster's: `amount = amount - 10` is
     safe to retry and `amount = 70` is not, and the setting is per session
     rather than per statement.
  4. ex/p1/09-the-refusal/refusals.sql is the full list of codes and which two
     may be retried. This setting changes which of them a changed row
     produces.

If the codes come back the other way round, or the same in both rounds, keep
the logs: that contradicts the chapter.
MSG
