#!/bin/sh
# 11-three-rolls/roll.sh - expand, deploy, contract as three separate rolls,
# with the history rows of each.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster, no container runtime
# and no local PostgreSQL.
#
# The script's own shape is the argument. It has three phases and it STOPS
# between them, twice, and refuses to go on by itself:
#
#   phase 1  EXPAND     a roll. This script starts it and waits for it.
#   phase 2  DEPLOY     NOT a roll. The application's release, plus a backfill.
#                       This script stops here and will not continue.
#   phase 3  CONTRACT   a roll. Only safe because phase 2 FINISHED, which is a
#                       fact about deployed code that no query here can learn.
#
# The two stops are the example. A script that ran all three phases in one go
# would be a lie about what the sequence is: the second roll has to be
# finished rather than merely started, and the thing that makes the third roll
# compatible is not in any database.
#
# Phase 2 is also the one step of the sequence with no source behind it.
# Backfilling a new column at size on a running cluster is described nowhere in
# the material this book is written from, so this script will not pretend to do
# it: it prints what has to be true and exits.
#
# Requires: a three-node lab or larger - three or more PostgreSQL 18 instances
# with the cluster extension installed and the service running, reachable from
# one another, max_prepared_transactions raised. `psql` on this host, reaching
# each node. A database user who may write the history table. The scripts of
# this directory reachable by the nodes as module M's source: each node runs an
# ordinary sge deploy on its own database, so every node must be able to read
# `expand/` and `contract/`. No shell access to the other nodes is needed.
#
# Environment, because no lab host belongs in a file:
#
#   NODE1 NODE2 NODE3   the nodes' addresses. NODE1 is where the operator's
#                       row is written, so NODE1 is the roll's ORIGIN.
#   DB                  the database, default app
#   HIST                the history table, default public.sge_history
#   WAIT                seconds to wait for a roll, default 1800
#
# Nothing here installs anything or writes outside the one table named above
# and the one schema the migrations touch.

set -u

: "${NODE1:?set NODE1, NODE2, NODE3 to the nodes - this script guesses none}"
: "${NODE2:?set NODE2}"
: "${NODE3:?set NODE3}"
DB="${DB:-app}"
HIST="${HIST:-public.sge_history}"
WAIT="${WAIT:-1800}"
NODES="$NODE1 $NODE2 $NODE3"

q() { psql -X -q -A -t -h "$1" -d "$DB" -c "$2"; }
say() { echo ""; echo "=== $*"; }

# the sge row of yt_info('E'): off, idle, rolling <db> version <v>: <n> of <m>
# nodes, or halted ...
sge_state() {
    q "$1" "select value from json_to_recordset(yt_info('E')::json)
              as r(name text, value text) where name = 'sge'"
}

# every yt: row on one node: the operator's row has an empty target, a node's
# own row names itself
yt_rows() {
    psql -X -h "$1" -d "$DB" -c \
      "select id, target, source, version, msg, executed_on
         from $HIST where msg like 'yt:%' order by id"
}

blockers() {
    for n in $NODES; do
        _b=$(q "$n" "select count(*) from $HIST where msg like 'yt:failed%'")
        printf '    %-20s yt:failed rows: %s\n' "$n" "${_b:-?}"
    done
}

# start_roll <version>: the operator's row, and its id
start_roll() {
    q "$NODE1" "insert into $HIST (source, source_type, version, msg)
                values ('roll', 'Y', '$1', 'yt:roll') returning id"
}

# await_roll <id> <version>: poll the operator's row until it leaves yt:roll
await_roll() {
    _i=0
    while [ "$_i" -lt "$WAIT" ]; do
        _m=$(q "$NODE1" "select msg from $HIST where id = $1")
        case "$_m" in
            yt:roll) ;;
            yt:done) echo "    $2: yt:done"; return 0 ;;
            *) echo "    $2: $_m"; return 1 ;;
        esac
        [ $((_i % 30)) -eq 0 ] && echo "    $2: $(sge_state "$NODE1")"
        sleep 5
        _i=$((_i + 5))
    done
    echo "    $2: still rolling after ${WAIT}s - a roll has no deadline, so"
    echo "    this is a timeout in THIS SCRIPT and not a failure of the roll."
    return 1
}

say "0. before anything: is a roll in progress, halted or abandoned?"
echo "  The worker refuses to start one if there is, and so does this script."
for n in $NODES; do printf '    %-20s %s\n' "$n" "$(sge_state "$n")"; done
blockers
echo ""
echo "  Every node should read idle, and every count should be 0. A yt:failed"
echo "  row blocks the next migration by design: resolve it or abandon the"
echo "  migration explicitly, and never clear the row to unblock yourself."

say "1. EXPAND - roll to 1.1 (expand/S1_1__orders.yaml)"
echo "  Classification, before the roll starts:"
echo "    Adds a nullable column app.orders.city_id and the table app.cities -"
echo "    category (1), backward compatible. No question about application"
echo "    code arises, because old code cannot name a column it does not know."
ID1=$(start_roll 1.1)
echo "  operator's row: id $ID1 on $NODE1 (the origin)"
await_roll "$ID1" "1.1" || { echo "  halted. Stopping."; exit 1; }
echo ""
echo "  every node's rows for 1.1:"
for n in $NODES; do echo "    -- $n"; yt_rows "$n" | sed 's/^/    /'; done

say "2. DEPLOY - and this script stops here"
cat <<'STOP'
    Phase 2 is not a roll. It is the application's own release, and three
    things have to happen in it before phase 3 is safe:

      a. the code that writes BOTH columns and reads city_id with a fallback
         to city is deployed to every instance;
      b. the existing rows are backfilled, city -> city_id;
      c. the fallback stops being taken, which is how you know (a) is really
         everywhere rather than mostly everywhere.

    (b) has no source behind it. Backfilling a new column at size on a running
    cluster - in what batch size, under what level, with what effect on the
    party commits going on beside it - is described nowhere in the material
    this book is written from, and no chapter of this part owns it. This
    script will not invent a backfill, so it ends here.

    When (a), (b) and (c) are done, run:  sh roll.sh contract
STOP
[ "${1:-}" = "contract" ] || exit 0

say "3. CONTRACT - roll to 1.3 (contract/V1_3__orders_drop_city.sql)"
echo "  Classification, before the roll starts:"
echo "    Drops app.orders.city - category (1), backward compatible, ON THE"
echo "    CONDITION that nothing reads the column. That condition is phase 2"
echo "    having FINISHED. It is a fact about deployed code; no query in this"
echo "    script establishes it, and whoever runs this line is asserting it."
ID3=$(start_roll 1.3)
echo "  operator's row: id $ID3 on $NODE1"
await_roll "$ID3" "1.3" || { echo "  halted. Stopping."; exit 1; }
echo ""
echo "  every node's rows, all three rolls:"
for n in $NODES; do echo "    -- $n"; yt_rows "$n" | sed 's/^/    /'; done
echo ""
echo "  Now run compare.sh: the drop is the roll whose result is worth"
echo "  checking column by column on every node."
