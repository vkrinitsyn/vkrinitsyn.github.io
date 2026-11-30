#!/bin/sh
# 19-min-across-tables/mixed.sh - the rule, tested by the fact that the
# transaction commits.
#
# Illustrative: needs a cluster of three or more nodes with a zone, so that
# one table can be routed to a strict subset. Nothing here was run for the
# book. No host, key or path from anybody's cluster appears in this file.
#
# pair.py enumerates the four combinations of the two rules. One of them is
# observable without reading anything the cluster does not publish, and that
# is the useful part of this file:
#
#   A transaction writing a 9-holder table at `half` and a 2-holder table
#   needs 4 acknowledgements under the maximum node set and 1 under the
#   minimum. The acknowledgements can only come from nodes holding BOTH
#   tables, which is 2. So the maximum rule asks 4 nodes out of 1 available
#   and waits forever.
#
#   Therefore: if the transaction COMMITS, the minimum rule is in force.
#   That is a real test and it needs no instrumentation at all.
#
# Three phases:
#
#   1  each table alone, which is the baseline and also the control
#   2  both in one transaction - the test. It should commit, and its cost
#      should be near the SMALLER table's, not the larger one's
#   3  the level, which goes the other way: the mixed transaction should
#      cost what the STRONGER table costs, not the weaker one
#
# Usage:
#   export NODE=host-a           # in the zone the placed table is routed to
#   export PGDATABASE=... PGUSER=...
#   export CFG_HALF=...          # commit half, no zone rule - the flat table
#   export CFG_ONE_ZONED=...     # nodes count 1, routed to a small zone
#   export CFG_ZERO=...          # nodes count 0, no zone rule
#   ./mixed.sh

set -eu

: "${NODE:?set NODE to a cluster node inside the zone}"
: "${CFG_HALF:?set CFG_HALF from the operator tool}"
: "${CFG_ONE_ZONED:?set CFG_ONE_ZONED from the operator tool}"
: "${CFG_ZERO:?set CFG_ZERO from the operator tool}"

T=${T:-30}
here=$(dirname "$0")
say() { printf '\n== %s\n' "$*"; }

say "setup on $NODE - three tables, three node sets, three levels"
psql -X -h "$NODE" -v ON_ERROR_STOP=1 -v half="$CFG_HALF" \
     -v zoned="$CFG_ONE_ZONED" -v zero="$CFG_ZERO" <<'SQL'
drop table if exists ledger;
drop table if exists patients;
drop table if exists telemetry;

create table ledger    (id int primary key, n bigint not null default 0);
create table patients  (id int primary key, n bigint not null default 0);
create table telemetry (id int primary key, n bigint not null default 0);

insert into ledger    select generate_series(1, 10000);
insert into patients  select generate_series(1, 10000);
insert into telemetry select generate_series(1, 10000);

-- `ledger` everywhere at half; `patients` routed to a zone at nodes 1;
-- `telemetry` everywhere at nodes 0. Chapter 17 chose these three levels
-- for these three kinds of table and chapter 19 is why their node sets
-- differ.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.ledger',    :'half'),
            ('A', '.' || current_database() || '.public.patients',  :'zoned'),
            ('A', '.' || current_database() || '.public.telemetry', :'zero')
on conflict (module, name) do update set value = excluded.value;

select t as table_name,
       (select string_agg(x.name || '=' || x.value, ' ' order by x.name)
          from json_to_recordset(yt_info('a:' || current_database()
                                         || '.public.' || t))
               as x(name text, module text, value text)
         where x.name ilike '%commit%' or x.name ilike '%node%'
            or x.name ilike '%count%'  or x.name ilike '%zone%'
            or x.name ilike '%sequential%')                 as effective
  from (values ('ledger'), ('patients'), ('telemetry')) as v(t)
 order by 1;
SQL

echo ""
echo "   Before the timings: COUNT THE HOLDERS. The whole arithmetic turns"
echo "   on how many nodes hold each table, and this script cannot read"
echo "   that - ex/p1/19-denominator section 1 and 2 is how, and pair.py"
echo "   assumes nine and two."

bench() {               # bench <file> <label>
  printf '   %-26s' "$2"
  pgbench -h "$NODE" -n -c 1 -T "$T" -f "$here/$1" 2>&1 | awk '
    /^latency average/ { lat = $(NF-1) }
    /^tps =/           { tps = $3 }
    END { printf "%10s ms  %10s tps\n", lat, tps }'
}

say "PHASE 1: each table alone - the baselines"
bench tx-ledger.sql    "ledger, half"
bench tx-patients.sql  "patients, nodes 1 zoned"
bench tx-telemetry.sql "telemetry, nodes 0"

say "PHASE 2: ledger + patients in one transaction - THE TEST"
echo "   Under the minimum node set this asks 1 node for an acknowledgement"
echo "   and commits. Under the maximum it asks 4 and hangs, because only"
echo "   the nodes holding BOTH tables can answer and there are 2 of them."
echo ""
echo "   So the outcome IS the result. A commit is the minimum rule; a hang"
echo "   that never returns is the maximum rule. There is nothing to read"
echo "   and nothing to instrument."
bench tx-mixed.sql     "ledger + patients"
echo ""
echo "   If that line printed at all, the rule is the minimum."

say "PHASE 3: and the level goes the other way"
echo "   ledger + telemetry. The levels are half and nodes 0, and the"
echo "   node sets are the same - both tables are everywhere - so the node"
echo "   set rule cannot matter here and only the level rule can."
bench tx-cheap-mix.sql "ledger + telemetry"
echo ""
echo "   Compare that against phase 1. It should cost what ledger alone"
echo "   costs and not what telemetry alone costs, because a transaction"
echo "   takes the STRONGEST level of its tables. If it comes out near the"
echo "   telemetry line instead, the weakest level is in force and the"
echo "   ledger row silently lost the guarantee it was configured for -"
echo "   which is chapter 16's Jepsen finding, and would be a regression of"
echo "   it."

cat <<'MSG'

== reading the four numbers

  ledger alone              the cost of a majority of nine
  patients alone            the cost of one peer in a two-node zone
  ledger + patients         should be NEAR THE SECOND, not the first
  ledger + telemetry        should be NEAR THE FIRST, not the third

Those two "should be"s are the two rules, and they point opposite ways. The
third line is cheaper than its most expensive table because the DENOMINATOR
took the minimum; the fourth is dearer than its cheapest table because the
LEVEL took the maximum. One file, two rules, four numbers.

What the third line is not is a reason to put a placed table into every
transaction to make it cheap. The acknowledgement count fell because fewer
nodes hold the data - which is fewer copies, not a discount. Chapter 21 is
what that costs in durability, and chapter 16 refuses `half` and `all` on a
placed table for exactly this reason.

== what this cannot show

The resolved level and node set are not readable from SQL. Phase 2's commit
is strong evidence about the node set rule - under the maximum rule it could
not commit at all - and phase 3's timing is weaker evidence about the level
rule, because a timing near the ledger baseline is consistent with the
strongest-level rule and also with several other things.

Nothing here tests the pinning rule. A holder leaving between the first
statement and the prepare is a race this script cannot arrange, and pair.py
part 4 is where it is modelled instead.

And the node counts are assumed. If the zone holds a majority of the
cluster, phase 2 proves nothing: the two node sets are then close enough
that both rules commit. Run ex/p1/19-denominator section 1 first and check
that the zone is genuinely small.
MSG
