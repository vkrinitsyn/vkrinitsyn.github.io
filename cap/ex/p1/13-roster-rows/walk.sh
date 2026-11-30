#!/bin/sh
# 13-roster-rows/walk.sh - the roster through four states.
#
# Illustrative: needs a cluster of three or more nodes. Nothing here was run
# for the book. Hosts come from the environment; no host, key or path from
# anybody's cluster appears in this file.
#
# The four states, and what the chapter says each one does to the roster:
#
#   1 baseline        every member has a row
#   2 one node down   NOTHING CHANGES. Going quiet changes a node's state,
#                     which is measured; it does not change the roster, which
#                     is declared. There is no timeout that retires anyone.
#   3 a join          the node's row appears in module J first, and in module
#                     N only when an operator approves it
#   4 a retirement    the row is deleted and it takes effect AT ONCE - no
#                     drain interval, no tombstone to expire
#
# State 2 is the one worth the trouble. It is a non-event, and a non-event is
# exactly what has to be checked, because every system that gets this wrong
# gets it wrong by doing something sensible-looking here.
#
# The steps that WRITE the roster are the operator tool's - only the leader
# writes module N, and a member that wants to join or change its own row asks
# rather than writes. They are left as named placeholders below rather than as
# commands, because inventing the tool's flags would be writing fiction.
#
# Usage:
#   export NODES="host-a host-b host-c"
#   export PGDATABASE=... PGUSER=...
#   ./walk.sh

set -eu

: "${NODES:?set NODES to a space-separated list of hosts}"

snap() {
    state="$1"
    echo
    echo "################################################################"
    echo "# STATE $state"
    echo "################################################################"
    for h in $NODES; do
        echo
        echo "--- $h ---"
        psql -h "$h" -f roster.sql || echo "(unreachable - which is a result)"
    done
    echo
    echo "--- digests, state $state ---"
    for h in $NODES; do
        printf '%-24s ' "$h"
        psql -h "$h" -At -f digest.sql 2>/dev/null \
            || echo "unreachable"
    done
}

pause_for() {
    echo
    echo "================================================================"
    echo "DO THIS NOW, then press Return:"
    echo
    printf '%s\n' "$1"
    echo "================================================================"
    # shellcheck disable=SC2034
    read -r _ignored
}

snap "1: baseline"

pause_for "  Stop the cluster service on ONE node - the last one in NODES is
  the least disruptive choice. Do NOT delete its roster row and do NOT run
  anything that retires it. Leave PostgreSQL itself running if you can, so
  roster.sql still answers there.

  The claim under test: every OTHER node's roster is unchanged, including the
  row for the node you just stopped, and the majority number is unchanged."

snap "2: one node unreachable, roster untouched"

pause_for "  Start the stopped node again, then present a NEW node to the
  cluster - a fourth server with the extension installed and its uuid set,
  started so that it asks to join - and DO NOT approve it yet.

  The claim under test: its uuid is in module J on every node, it is in
  module N on none of them, and the majority number has not moved."

snap "3: a join waiting, Unconfirmed"

pause_for "  Approve the join with the operator tool. Approval writes the row
  in module N and the key in module K.

  The claim under test: the row is now in N on every node, J no longer holds
  it, the roster digest changed on every node and is still the same on every
  node, and the majority number went up."

snap "4: approved, a member"

pause_for "  Retire the node you just added, with the operator tool, by
  deleting its roster row.

  The claim under test: the row is gone from N on every node AT ONCE, with no
  drain interval and nothing left behind to expire, and the majority number
  went back down."

snap "5: retired"

cat <<'MSG'

What to read in the five states:

  * State 2 is the important one and it should be BORING. If any node's
    roster lost the row for the node you stopped, or its majority number
    fell, the roster is being inferred from reachability and the whole of
    chapter 13 is contradicted. Keep the output.
  * The digests should agree WITHIN each state and differ BETWEEN states 3
    and 4, and between 4 and 5. A digest that differs between two nodes in
    the same state means two nodes hold different denominators.
  * Between states 3 and 4 the majority number moves, and that is the only
    thing in this walk that changes who may elect. Being unreachable did not.
  * State 5 should look exactly like state 1 again, digest included, if the
    node you added and retired is the only difference.
MSG
