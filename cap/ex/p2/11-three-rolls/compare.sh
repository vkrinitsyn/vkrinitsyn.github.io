#!/bin/sh
# 11-three-rolls/compare.sh - after the drop, compare every node's schema, and
# then write to the table.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory.
#
# Four phases, and the fourth is the one the chapter's defect story is about.
#
#   1. a yt:snapshot check row: every node's sge snapshot, compared by the
#      cluster itself, grouped by md5. This is the cheap answer.
#   2. a yt:dump check row: pg_dump --schema-only on each node, so an index, a
#      constraint, a trigger, a function, a view, a grant or a policy made on
#      one node alone shows too. The deeper answer, and the one that finds a
#      hand-made change.
#   3. column by column, read directly off each node, because a digest that
#      agrees is not the same as seeing the column gone.
#   4. one INSERT, one UPDATE and one DELETE through the cluster, each from a
#      different origin. A drop that every reader survives is not necessarily a
#      drop the write path survives: before the fix published 2026-10-13 the
#      dropped column stayed in the tuple descriptor and the extension sent it,
#      so after a statement like this no write to the table committed anywhere.
#      Phase 4 is the only phase that would have caught that.
#
# Requires: the same lab as roll.sh, after roll.sh has reached yt:done for
# 1.3. `psql` on this host reaching every node. A pg_dump of the server's major
# or newer on every node for phase 2, as the cluster requires for a yt:dump.
#
# Environment: NODE1 NODE2 NODE3, DB (default app), HIST (default
# public.sge_history), TBL (default app.orders), SETTLE (default 3).

set -u

: "${NODE1:?set NODE1, NODE2, NODE3 to the nodes}"
: "${NODE2:?set NODE2}"
: "${NODE3:?set NODE3}"
DB="${DB:-app}"
HIST="${HIST:-public.sge_history}"
TBL="${TBL:-app.orders}"
SETTLE="${SETTLE:-3}"
NODES="$NODE1 $NODE2 $NODE3"
SCHEMA="${TBL%%.*}"
TABLE="${TBL##*.}"

q() { psql -X -q -A -t -h "$1" -d "$DB" -c "$2"; }
say() { echo ""; echo "=== $*"; }

# a check row of one kind, awaited, and its groups printed
check() { # check <kind> <version> <label>
    _id=$(q "$NODE1" "insert into $HIST (source, source_type, version, msg)
                      values ('check', 'Y', '$2', '$1') returning id")
    echo "  $3: row id $_id on $NODE1"
    _i=0
    while [ "$_i" -lt 600 ]; do
        _m=$(q "$NODE1" "select msg from $HIST where id = $_id")
        [ "$_m" = "$1" ] || break
        sleep 5
        _i=$((_i + 5))
    done
    echo "  $3: $_m"
    psql -X -h "$NODE1" -d "$DB" -c \
      "select md5, nodes, reference, texts
         from ${HIST}_check_groups where history_id = $_id order by reference desc" \
      | sed 's/^/    /'
    echo "    one group means every node agreed. Two or more: the diff between"
    echo "    their bodies is the reader's, and the bodies are in"
    echo "    ${HIST}_check_groups.body for row $_id."
}

say "1. yt:snapshot - every node's sge snapshot, compared by the cluster"
check "yt:snapshot" "0" "snapshot"

say "2. yt:dump - pg_dump --schema-only on every node"
echo "  Wider than a snapshot: a snapshot keeps columns, their types, defaults,"
echo "  keys and owners, and no CHECK constraint, function, trigger, view query"
echo "  or index expression. A dump shows all of those."
check "yt:dump" "0" "dump"

say "3. the columns of $TBL, read off each node directly"
for n in $NODES; do
    printf '    %-20s %s\n' "$n" \
      "$(q "$n" "select string_agg(column_name || ' ' || data_type
                                   || case when is_nullable = 'NO' then ' NOT NULL' else '' end,
                                   ', ' order by ordinal_position)
                   from information_schema.columns
                  where table_schema = '$SCHEMA' and table_name = '$TABLE'")"
done
echo ""
echo "    Every line should be identical, and none should contain 'city '."
echo "    'city_id' is the column that stays. A line that still has 'city' is"
echo "    a node the contract roll did not reach: read its yt: rows."

say "3b. the schema gate: is any table still held out of the comparison?"
# yt_info takes the letters only and answers as JSON name/value rows, so the
# table is matched here rather than passed in. The name may or may not carry
# the database in front of it, hence the LIKE.
for n in $NODES; do
    printf '    %-20s %s\n' "$n" \
      "$(q "$n" "select coalesce(string_agg(name || ': ' || value, '; '), 'clear')
                   from json_to_recordset(yt_info('W')::json)
                     as r(name text, value text)
                  where name like '%$TBL'")"
done
echo ""
echo "    While the drop was rolling, a node that had already dropped the"
echo "    column reported the table as a schema difference, naming the column."
echo "    After the roll every node should read clear. A node still reporting"
echo "    one is the signal that the roll is not finished, whatever the rows"
echo "    say."

say "4. a write from each origin, after the drop"
echo "  This is the phase the extension's dropped-column defect would fail."
w() { # w <node> <statements> <label>
    _e=$(psql -X -q -A -t -h "$1" -d "$DB" -v ON_ERROR_STOP=1 \
             -c "begin; $2; select yt_complete(true); commit;" 2>&1 \
         | grep -m1 -E 'ERROR:|FATAL:|no response|party short' || true)
    if [ -z "$_e" ]; then echo "    ok     $3 from $1"
    else echo "    FAILED $3 from $1: $_e"; fi
}
w "$NODE1" "insert into $TBL (customer_id, city_id, total)
            values (1, 1, 10.00)" "INSERT"
w "$NODE2" "update $TBL set total = total + 1 where customer_id = 1" "UPDATE"
w "$NODE3" "delete from $TBL where customer_id = 1 and total > 10" "DELETE"
echo ""
echo "    All three must commit, and from three different origins, because the"
echo "    three statement kinds build their column lists differently: an"
echo "    INSERT names every live column, while an UPDATE and a DELETE send"
echo "    only the changed and key columns. The defect of 2026-10-13 showed"
echo "    itself on the INSERT."
sleep "$SETTLE"
for n in $NODES; do
    printf '    %-20s rows for customer 1: %s\n' "$n" \
      "$(q "$n" "select count(*) from $TBL where customer_id = 1")"
done
echo "    The three counts must agree."
