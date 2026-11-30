#!/usr/bin/env bash
# 05-pg-partition-and-shard/compose.sh - two partitionings, side by side.
#
# Illustrative: needs a three-node lab with schema.sql already applied.
#
#   export NODE1=... NODE2=... NODE3=...
#   ./compose.sh
#
# It writes from every node, prints the engine's answer and the cluster's answer
# for the same rows, then drops a month while writes continue and shows that the
# placement rule did not move.
set -uo pipefail

N1=${NODE1:?set NODE1 NODE2 NODE3 to the node addresses}
N2=${NODE2:?set NODE2 to the address of node 2}
N3=${NODE3:?set NODE3 to the address of node 3}
DB=${DB:-postgres}
PSQL=${PSQL:-psql}
HERE="$(cd "$(dirname "$0")" && pwd)"

say() { printf '\n=== %s\n' "$*"; }
on()  { "$PSQL" -h "$1" -d "$DB" -qtAX -c "$2"; }

say "1. writing from every node, each its own tenants"
i=0
for h in "$N1" "$N2" "$N3"; do
    i=$((i + 1))
    for t in $((i * 10 + 1)) $((i * 10 + 2)); do
        on "$h" "insert into invoice (tenant_id, id, issued, amount)
                 values ($t, (random()*1e9)::bigint,
                         '2026-09-01'::timestamptz
                           + (random()*80 || ' days')::interval,
                         (random()*100000)::bigint)" > /dev/null
    done
    printf '  node %d wrote tenants %d and %d\n' "$i" $((i*10+1)) $((i*10+2))
done

say "2. the engine's answer: which CHILD TABLE holds which rows"
on "$N1" "select '  ' || tableoid::regclass || ' : ' || count(*) || ' row(s)'
            from invoice group by tableoid order by 1"

say "3. the cluster's answer: which MACHINES hold which rows"
on "$N1" "select '  ' || x.name || ' = ' || x.value
            from json_to_recordset(
                   yt_info('a:' || current_database() || '.public.invoice'))
                 as x(name text, module text, value text)
           where x.name in ('shard', 'group', 'cluster_commit', 'nodes')"
echo "  (the two answers are about different things: one names a file on a"
echo "   machine, the other names machines. Neither implies the other.)"

say "4. each node's local row count - placed by tenant means written locally"
i=0
for h in "$N1" "$N2" "$N3"; do
    i=$((i + 1))
    printf '  node %d holds %s row(s)\n' "$i" \
           "$(on "$h" "select count(*) from invoice")"
done

say "5. dropping a month while writes continue"
( for n in $(seq 20); do
      on "$N2" "insert into invoice (tenant_id, id, issued, amount)
                values (21, (random()*1e9)::bigint,
                        '2026-11-15'::timestamptz, 1)" > /dev/null 2>&1
  done ) &
writer=$!
on "$N1" "drop table invoice_2026_09" && echo "  dropped invoice_2026_09"
wait $writer

say "6. the placement rule afterwards"
on "$N1" "select '  ' || x.name || ' = ' || x.value
            from json_to_recordset(
                   yt_info('a:' || current_database() || '.public.invoice'))
                 as x(name text, module text, value text)
           where x.name in ('shard', 'group')"
echo "  unchanged: the rule is on the parent and names a column value, not a"
echo "  child table, so monthly maintenance does not touch it."

say "7. what is left"
on "$N1" "select '  ' || tableoid::regclass || ' : ' || count(*) || ' row(s)'
            from invoice group by tableoid order by 1"
