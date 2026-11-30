#!/usr/bin/env bash
# 02-disjointness/matrix.sh - two rules x two workloads x three concurrencies.
#
# Illustrative: it needs a three-node lab. Run it on node 1, the write origin.
# It prints every case before running it, and prints the rule the CLUSTER says
# is in force - not the one it just wrote - before each measurement.
#
#   export NODE1=... NODE2=... NODE3=...
#   export CFG_CHEAP="$(ytctl --encode-table-cfg ...)"   # origin commits alone
#   export CFG_HALF="$(ytctl --encode-table-cfg ...)"    # a majority
#   ./matrix.sh
#
# Optional: DB (default pgbench), SCALE (default 30), TX (default 2000),
# PSQL/PGBENCH if they are not on the path.
set -uo pipefail

N1=${NODE1:?set NODE1 NODE2 NODE3 to the node addresses}
N2=${NODE2:?set NODE2 to the address of node 2}
N3=${NODE3:?set NODE3 to the address of node 3}
CHEAP=${CFG_CHEAP:?set CFG_CHEAP to an encoded rule value from the operator tool}
HALF=${CFG_HALF:?set CFG_HALF to an encoded rule value from the operator tool}
DB=${DB:-pgbench}
SCALE=${SCALE:-30}            # >= nodes * 10, see stream.sql's header
TX=${TX:-2000}
PSQL=${PSQL:-psql}
PGBENCH=${PGBENCH:-pgbench}
HERE="$(cd "$(dirname "$0")" && pwd)"

say()  { printf '\n+ %s\n' "$*"; }
sql()  { "$PSQL" -d "$DB" -qtAc "$1"; }

# The two tables the workload contends on. pgbench_accounts and _history are
# left alone: the first is large enough that random keys rarely collide, and the
# second is insert-only.
TABLES="public.pgbench_branches public.pgbench_tellers"

set_rule() {                   # $1 = encoded value
    for t in $TABLES; do
        sql "insert into public.yt_config (module, name, value)
             values ('A', '.' || current_database() || '.$t', '$1')
             on conflict (module, name) do update set value = excluded.value" \
            > /dev/null
    done
}

show_rule() {                  # what the cluster says, not what we wrote
    say "effective rule, as the cluster resolves it"
    sql "select x.name || ' = ' || x.value
           from json_to_recordset(
                  yt_info('a:' || current_database() || '.public.pgbench_branches'))
                as x(name text, module text, value text)
          where x.name in ('cluster_commit', 'nodes', 'wal', 'sc')"
}

converged() {                  # all three nodes hold the same contended rows
    local d1 d2 d3
    d1=$(digest_on "$N1"); d2=$(digest_on "$N2"); d3=$(digest_on "$N3")
    [ -n "$d1" ] && [ "$d1" = "$d2" ] && [ "$d2" = "$d3" ] \
        && echo converged || echo NOT-CONVERGED
}

digest_on() {                  # $1 = host; needs psql reachable to that host
    "$PSQL" -h "$1" -d "$DB" -qtAc \
      "select md5(coalesce((select string_agg(bid||':'||bbalance, ',' order by bid)
                              from pgbench_branches), ''))"
}

run_case() {                   # $1 label  $2 workload file  $3 extra -D  $4 clients
    say "CASE $1  clients=$4"
    "$PGBENCH" -d "$DB" -n -c "$4" -j "$4" -t "$TX" \
        -f "$HERE/$2" -D nodes=3 -D node=1 -D scale="$SCALE" $3 2>&1 \
      | grep -E 'latency average|tps =|failed transactions' | sed 's/^/    /'
    printf '    convergence: %s\n' "$(converged)"
}

say "estate: $N1 (origin), $N2, $N3 ; database=$DB scale=$SCALE tx=$TX"
say "NOTE: the slope is the result. The tps values belong to this lab, not to"
echo "      the book's - chapter 02 states its own rig and conditions."

for rule in cheap half; do
    case $rule in
      cheap) set_rule "$CHEAP" ;;
      half)  set_rule "$HALF"  ;;
    esac
    show_rule
    for c in 1 4 8; do
        run_case "$rule/disjoint" stream.sql ""          "$c"
        run_case "$rule/contended" hot.sql   "-D hot=10" "$c"
    done
done

say "done. Read the two curves per rule, not the twelve numbers."
