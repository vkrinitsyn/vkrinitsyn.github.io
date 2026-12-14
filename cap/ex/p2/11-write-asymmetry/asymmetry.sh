#!/bin/sh
# 11-write-asymmetry/asymmetry.sh - the rule at its smallest: one nullable
# column, added on one member, a write from each side of the window.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory for this script - the authoring machine has no cluster. window.py
# is the half that was run, and it is a model of the rule rather than a run of
# the product.
#
# Five phases, and the assertions are a pair rather than a single outcome:
#
#   1  a table on every node, agreeing, with rows in it
#   2  ADD COLUMN on ONE follower only, out of band. That node is now ahead of
#      the cluster on purpose, which is exactly the state a roll passes through
#      between nodes.
#   3  a write from the node that has the column. It must FAIL, and the text of
#      the failure is what to record: the chapter cites "party short" and "no
#      response from any nodes", and whether it is one of those, or another, or
#      carries a SQL state at all, is the single most useful thing a run of
#      this script would settle.
#   4  a write from a node that does NOT have the column. It must COMMIT, and
#      its row must reach the node that does, where the column's DEFAULT fills.
#      Phases 3 and 4 are the example: either half alone is only half of it.
#   5  the failed write left NOTHING anywhere - the id it used is on no node -
#      and once the column is on every node the same write succeeds.
#
# Phase 5's first half is the assertion worth the most. A refusal that leaves a
# row on one node is divergence, and it would be invisible to anybody reading
# the error alone.
#
# WARNING. Phase 2 puts one node's schema out of step with the cluster on
# purpose. Phase 5 finishes the roll, so an interrupted run can leave the table
# with a column on some nodes and not others - the table is this script's own,
# so dropping it everywhere is the way out.
#
# Requires: a three-node lab - three PostgreSQL 18 instances with the cluster
# extension installed and the service running, reachable from one another,
# max_prepared_transactions raised, and the table registered for synchronisation
# (yt-cluster-lite/tests/it_init.sql is the reference for the rows a fresh node
# needs). `psql` on this host reaching every node. A user who may create and
# drop a table in the target schema and write the registration row.
#
# Environment, because no lab host belongs in a file:
#
#   NODE1 NODE2 NODE3   the nodes. NODE2 is the one that gets the column first.
#   DB                  the database, default app
#   TBL                 the table, created and dropped, default public.aw_t
#   CFG                 the encoded table configuration from the operator tool.
#                       This book prints no encoded value, so it has to be
#                       passed in; ex/p1/01-cap-partition/ says the same.
#   SETTLE              seconds after a write, default 3

set -u

: "${NODE1:?set NODE1, NODE2, NODE3 to the nodes - this script guesses none}"
: "${NODE2:?set NODE2 - the node that gets the column first}"
: "${NODE3:?set NODE3}"
: "${CFG:?set CFG to the encoded table configuration from the operator tool}"
DB="${DB:-app}"
TBL="${TBL:-public.aw_t}"
SETTLE="${SETTLE:-3}"
NODES="$NODE1 $NODE2 $NODE3"
SCHEMA="${TBL%%.*}"
TABLE="${TBL##*.}"
ID_FAIL=9001
ID_OK=9002

say() { echo ""; echo "=== $*"; }
q() { psql -X -q -A -t -h "$1" -d "$DB" -c "$2" 2>&1; }

# cw <node> <statements>: a cluster write. Prints nothing when it committed,
# and the error text when it did not.
cw() {
    psql -X -q -A -t -h "$1" -d "$DB" -v ON_ERROR_STOP=1 \
         -c "begin; $2; select yt_complete(true); commit;" 2>&1 \
    | grep -m1 -E 'ERROR:|FATAL:|party short|no response|server closed' || true
}

columns() {
    for n in $NODES; do
        printf '    %-20s %s\n' "$n" \
          "$(q "$n" "select string_agg(column_name, ',' order by ordinal_position)
                       from information_schema.columns
                      where table_schema = '$SCHEMA' and table_name = '$TABLE'")"
    done
}

rows_for() {
    for n in $NODES; do
        printf '    %-20s id %s: %s row(s)\n' "$n" "$1" \
          "$(q "$n" "select count(*) from $TBL where id = $1")"
    done
}

say "1. one table, every node agreeing, three rows"
TRG="zytsync_${TABLE}_trigger"
for n in $NODES; do
    # the table, and the trigger that synchronises it. Both are DDL, so both
    # are done on every node: this is the same reason the chapter gives for a
    # migration being a second distributed protocol beside replication.
    q "$n" "drop table if exists $TBL;
            create table $TBL (id bigint primary key, v text);
            create trigger $TRG after insert or update or delete on $TBL
            for each row execute procedure yt_synchronize();" >/dev/null
done
# the table's configuration is a ROW, not a file, and the configuration table
# is itself synchronised - so one cluster write on one node reaches every node.
cw "$NODE1" "delete from public.yt_config where module = 'A' and name = '$TBL';
             insert into public.yt_config (name, module, value)
             values ('$TBL', 'A', '$CFG')" | sed 's/^/    /'
sleep "$SETTLE"
for i in 1 2 3; do
    e=$(cw "$NODE1" "insert into $TBL (id, v) values ($i, 'seed-$i')")
    [ -z "$e" ] || echo "    seed $i failed: $e"
done
sleep "$SETTLE"
columns
echo "    every line should read id,v"

say "2. add the column on $NODE2 only - out of band, on purpose"
echo "  DDL does not travel the replication path, so this statement changes"
echo "  one node and one node only. That is a divergence rather than a step"
echo "  towards agreement, and it is the state a roll is in between nodes."
q "$NODE2" "alter table $TBL add column note text" | sed 's/^/    /'
sleep "$SETTLE"
columns
echo "    $NODE2 should read id,v,note and the other two id,v"

say "3. a write from $NODE2, which HAS the column - this must fail"
echo "  The statement names note, because the row carries every column of the"
echo "  node it was written on. The members that lack it refuse it, and a"
echo "  commit needs the party."
E3=$(cw "$NODE2" "insert into $TBL (id, v) values ($ID_FAIL, 'from the migrated node')")
if [ -n "$E3" ]; then
    echo "    refused, as expected. The text, verbatim:"
    echo "      $E3"
else
    echo "    IT COMMITTED. That contradicts the decision of 2026-10-12 being"
    echo "    strict, and is the most valuable outcome this script has. Record"
    echo "    the versions of ytserv and the extension on every node."
fi
echo ""
echo "  Note that the INSERT does not set note. It does not have to: the"
echo "  refusal is about the statement NAMING the column, not about the value."

say "4. a write from $NODE1, which has NOT migrated - this must commit"
E4=$(cw "$NODE1" "insert into $TBL (id, v) values ($ID_OK, 'from the old shape')")
if [ -z "$E4" ]; then
    echo "    committed, as expected"
else
    echo "    IT FAILED: $E4"
    echo "    The asymmetry is the example; a failure here means there is none."
fi
sleep "$SETTLE"
rows_for "$ID_OK"
echo "    all three counts should be 1: the write reached the migrated node"
printf '    note on %s for id %s: [%s]\n' "$NODE2" "$ID_OK" \
  "$(q "$NODE2" "select coalesce(note, '<null>') from $TBL where id = $ID_OK")"
echo "    the column has no DEFAULT here, so <null> is the right answer. With"
echo "    a DEFAULT on the migrated node it would hold that instead, which is"
echo "    what the subsystem means by the DEFAULT filling."

say "5. the failed write left nothing, and finishing the roll clears it"
rows_for "$ID_FAIL"
echo "    every count must be 0. A row on any node here is divergence that"
echo "    reading the error would never have shown."
echo ""
echo "  now the rest of the roll: the column on the other two nodes"
for n in $NODE1 $NODE3; do
    q "$n" "alter table $TBL add column note text" | sed 's/^/    /'
done
sleep "$SETTLE"
columns
E5=$(cw "$NODE2" "insert into $TBL (id, v, note) values ($ID_FAIL, 'retried', 'now set')")
if [ -z "$E5" ]; then
    echo "    the same write from $NODE2 now commits, and sets the column too"
else
    echo "    it still fails: $E5"
fi
sleep "$SETTLE"
rows_for "$ID_FAIL"
echo "    all three counts should now be 1. Nothing fails once every node has"
echo "    the change."

say "6. clean up"
for n in $NODES; do q "$n" "drop table if exists $TBL" >/dev/null; done
echo "  the table was this script's own and is gone from every node"
