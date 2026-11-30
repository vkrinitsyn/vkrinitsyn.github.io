#!/bin/sh
# 16-strongest-wins/measure.sh - four scripts, then the one that matters.
#
# Illustrative: run against a cluster of your own. No host, key or path from
# any lab appears here - the node comes from the environment and every
# encoded level comes from the operator tool.
#
# Phase 1 measures the four ways to write one ledger row and one telemetry
# row. Phase 2 is the test of the chapter's actual claim: it changes the
# TELEMETRY table's level, three times, and re-measures the mixed
# transaction. If the chapter is right, nothing moves - the strongest table
# in the transaction decides, and no configuration of the cheap table makes
# it cheap inside the expensive one.
#
# Phase 2 is the reason this directory exists. Phase 1 could be predicted
# with arithmetic, and predict.py does predict it; phase 2 cannot.
#
# Usage:
#   export NODE=host-a                      # one node is enough
#   export PGDATABASE=... PGUSER=...
#   export CFG_NONE=... CFG_ZERO=... CFG_HALF=... CFG_ALL=...
#   ./measure.sh
#
# c=1 throughout, to match the book's price list, which is c=1. A concurrency
# curve is a different measurement and ex/p1/08-concurrency-curve has it.

set -eu

here=$(dirname "$0")
: "${NODE:?set NODE to one cluster node host}"
: "${CFG_ZERO:?set CFG_ZERO from the operator tool}"
: "${CFG_HALF:?set CFG_HALF from the operator tool}"
: "${CFG_NONE:?set CFG_NONE from the operator tool}"
: "${CFG_ALL:?set CFG_ALL from the operator tool}"

T=${T:-30}              # seconds per script. 30 is enough at these latencies
                        # to put thousands of transactions behind each figure

say() { printf '\n== %s\n' "$*"; }

bench() {               # bench <script> -> prints "latency tps"
  pgbench -h "$NODE" -n -c 1 -T "$T" -f "$1" 2>&1 | awk '
    /^latency average/ { lat = $(NF-1) }
    /^tps =/           { tps = $3 }
    END                { printf "%s %s\n", lat, tps }'
}

set_telemetry_level() { # set_telemetry_level <encoded> <label>
  psql -X -h "$NODE" -q -v ON_ERROR_STOP=1 -v lvl="$1" -c "
    insert into public.yt_config (module, name, value)
         values ('A', '.' || current_database() || '.public.telemetry',
                 :'lvl')
    on conflict (module, name) do update set value = excluded.value"
  printf '  telemetry now at: %s\n' "$2"
}

say "setup on $NODE"
psql -X -h "$NODE" -v ON_ERROR_STOP=1 \
     -v half="$CFG_HALF" -v zero="$CFG_ZERO" -f "$here/schema.sql"

say "PHASE 1: the four ways, ${T}s each, c=1"
printf '\n  %-38s %10s %10s\n' script 'ms/tx' 'tps'
for s in tx-cheap tx-ledger tx-both tx-split; do
  bench "$here/$s.sql" | {
    read lat tps
    printf '  %-38s %10s %10s\n' "$s.sql" "$lat" "$tps"
  }
done

cat <<'MSG'

  predict.py's four predictions, for comparison:

    1. tx-cheap is the smallest number on the page.
    2. tx-both exceeds tx-ledger by about 10.69 ms - one statement at the
       strong level - and NOT by anything resembling 2.577 ms.
    3. tx-both exceeds tx-split by about 8.11 ms, which is 10.69 minus
       2.577 and does not depend on where the leader is.
    4. phase 2 below.

  Note what tx-split's figure is: pgbench reports one latency per script
  execution, and that script holds two transactions, so the number is the
  pair. That is the right comparison for tx-both.
MSG

say "PHASE 2: the claim itself - change the CHEAP table, re-measure the mix"
cat <<'MSG'

  Three levels for the telemetry table, the same mixed transaction each
  time. The chapter says the transaction runs at the stronger of its tables'
  levels, so all three figures should be the same within the spread - and
  crucially, setting telemetry to `none` should not make the mixed
  transaction cheap, even though a `none` table is not replicated at all.

MSG
printf '\n  %-38s %10s %10s\n' 'telemetry level' 'ms/tx' 'tps'
for pair in "nodes=0:$CFG_ZERO" "none:$CFG_NONE" "all:$CFG_ALL"; do
  label=${pair%%:*}
  value=${pair#*:}
  set_telemetry_level "$value" "$label" >/dev/null
  sleep 2
  bench "$here/tx-both.sql" | {
    read lat tps
    printf '  %-38s %10s %10s\n' "$label" "$lat" "$tps"
  }
done

say "and back to where it started"
set_telemetry_level "$CFG_ZERO" "nodes=0"

cat <<'MSG'

== how to read phase 2

Three figures that agree within their spread is the chapter's claim
confirmed: the cheap table's configuration is a ceiling the strongest table
raises, not a discount applied statement by statement.

The `none` row is the sharp one. A `none` table is not replicated - nothing
leaves the machine for it, ever, as ex/p1/16-levels-side-by-side shows - and
the mixed transaction is still expensive, because the transaction's level is
not that table's.

If instead the `none` row comes out materially cheaper, that is a real
finding and the opposite of what this chapter says. Before concluding it:
check that the level actually took effect, with
ex/p1/16-levels-side-by-side/written-vs-effective.sql, because a
configuration that silently did not apply looks exactly like a
configuration that did nothing - that is the chapter's §Where the argument
fails, and it is the first thing to rule out, not the last.

If the `all` row comes out markedly MORE expensive, read it as the cluster
size it is: on three nodes `all` and `half` are nearly the same set, and on
a larger cluster they are not. Either way it does not bear on the claim,
which is about which table's level wins and not about what the levels cost.

== one honest limitation of the whole directory

Every figure here is one cluster on one afternoon, c=1, with a particular
leader placement. The numbers are not the point; the three RELATIONS in
phase 1 and the three EQUALITIES in phase 2 are, and those are what
predict.py states in advance so the run has something to be wrong against.
MSG
