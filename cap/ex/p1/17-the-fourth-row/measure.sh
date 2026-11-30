#!/bin/sh
# 17-the-fourth-row/measure.sh - what one column costs.
#
# Illustrative: run against a cluster of your own. No host, key or path from
# any lab appears here - the node comes from the environment and both
# encoded levels come from the operator tool.
#
# cost.py puts the stamped sign-in at 5.7 to 8.3 times the plain one, from
# the book's own stage table. This is the measurement that bracket predicts,
# and the first thing to do with the result is see whether it lands inside
# it.
#
# Three scripts:
#
#   tx-signin.sql           sessions only, at nodes count 0
#   tx-signin-stamped.sql   sessions + accounts.last_seen, one transaction
#   tx-signin-split.sql     the same two writes, two transactions
#
# Usage:
#   export NODE=host-a
#   export PGDATABASE=... PGUSER=...
#   export CFG_ZERO=...        # nodes count 0, sequential consistency off
#   export CFG_ONE_SC=...      # nodes count 1, sequential consistency on
#   ./measure.sh

set -eu

here=$(dirname "$0")
: "${NODE:?set NODE to one cluster node host}"
: "${CFG_ZERO:?set CFG_ZERO from the operator tool}"
: "${CFG_ONE_SC:?set CFG_ONE_SC from the operator tool}"

T=${T:-30}
CLIENTS=${CLIENTS:-10000}

say() { printf '\n== %s\n' "$*"; }

bench() {
  pgbench -h "$NODE" -n -c 1 -T "$T" -f "$1" 2>&1 | awk '
    /^latency average/ { lat = $(NF-1) }
    /^tps =/           { tps = $3 }
    END                { printf "%s %s\n", lat, tps }'
}

say "setup on $NODE - two of the chapter's six tables, at their own levels"
psql -X -h "$NODE" -v ON_ERROR_STOP=1 \
     -v zero="$CFG_ZERO" -v one_sc="$CFG_ONE_SC" -v clients="$CLIENTS" <<'SQL'
drop table if exists sessions;
drop table if exists accounts;

-- Two of the chapter's six tables, with the columns this measurement
-- needs and nothing else. ex/p1/17-six-tables has the whole schema.
create table accounts (
    id        int         primary key,
    balance   bigint      not null,
    last_seen timestamptz,
    constraint balance_not_negative check (balance >= 0)
);

create table sessions (
    client_id int         primary key,
    seen_at   timestamptz not null
);

insert into accounts (id, balance)
select g, 1000000 from generate_series(1, :clients) g;

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.sessions', :'zero')
on conflict (module, name) do update set value = excluded.value;

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.accounts', :'one_sc')
on conflict (module, name) do update set value = excluded.value;

-- The two levels, as they are IN EFFECT. If these come back the same, the
-- measurement below has nothing to say and the place to look is
-- ex/p1/16-levels-side-by-side/written-vs-effective.sql.
select 'sessions' as table_name, x.name as field, x.value as effective
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.sessions'))
       as x(name text, module text, value text)
 where x.name ilike '%commit%' or x.name ilike '%node%'
    or x.name ilike '%count%'  or x.name ilike '%sequential%'
union all
select 'accounts', x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.accounts'))
       as x(name text, module text, value text)
 where x.name ilike '%commit%' or x.name ilike '%node%'
    or x.name ilike '%count%'  or x.name ilike '%sequential%'
 order by 1, 2;
SQL

say "the three scripts, ${T}s each, c=1"
printf '\n  %-40s %10s %10s\n' script 'ms/tx' 'tps'
for s in tx-signin tx-signin-stamped tx-signin-split; do
  bench "$here/$s.sql" | {
    read lat tps
    printf '  %-40s %10s %10s\n' "$s.sql" "$lat" "$tps"
    echo "$lat" > "/tmp/.fourth_$s.$$"
  }
done

plain=$(cat "/tmp/.fourth_tx-signin.$$" 2>/dev/null || echo 0)
stamped=$(cat "/tmp/.fourth_tx-signin-stamped.$$" 2>/dev/null || echo 0)
split=$(cat "/tmp/.fourth_tx-signin-split.$$" 2>/dev/null || echo 0)
rm -f /tmp/.fourth_tx-signin*."$$"

printf '\n'
awk -v p="$plain" -v s="$stamped" -v sp="$split" 'BEGIN {
  if (p <= 0) { print "  (no figures parsed - read pgbench output above)"; exit }
  printf "  stamped / plain                   %8.2fx\n", s / p
  printf "  split   / plain                   %8.2fx\n", sp / p
  printf "  stamped - split                   %8.3f ms\n", s - sp
  printf "\n"
  printf "  cost.py predicted the first of those between 5.7 and 8.3.\n"
  if (s / p >= 5.7 && s / p <= 8.3)
    printf "  --> inside the bracket.\n"
  else if (s / p > 1.5)
    printf "  --> outside the bracket but the same story. See the notes.\n"
  else
    printf "  --> NOT the predicted story at all. See the notes.\n"
}'

cat <<'MSG'

== how to read it

The chapter's claim is that the sign-in transaction now runs at `accounts`'s
level, so the three figures should order as plain < split < stamped, and the
gap between plain and stamped should be large - not a few per cent.

The split figure is the useful one for an argument with a colleague. It holds
both writes, so it is not a measurement of doing less work; it is a
measurement of doing the same work in two transactions, which is the fix the
chapter names. If split is close to stamped, the fix is not worth the lost
atomicity on this cluster and that is worth knowing too.

== if the ratio is far outside the bracket

Both directions are informative and neither should go in a slide before it
is understood.

  * MUCH LARGER than 8.3: check the statement count. The bracket assumes two
    write statements in the stamped transaction. An ORM that also reads the
    account row, or writes a second column in its own statement, makes it
    three or four, and chapter 14's per-statement figure is about 10.7 ms
    each at a majority.
  * MUCH SMALLER than 5.7: check the levels. The setup block prints both as
    they are in effect, and a configuration that silently did not apply is
    the chapter's own §Where the argument fails. The second thing to check
    is whether `accounts` really has sequential consistency on - with it off
    and a merge rule configured, the write can take the merge path, which is
    a different price and a different guarantee.
  * ABOUT 1.0: the two tables are at the same level. Read the setup output
    again.

== what this directory does not establish

That `nodes` count 1 costs any particular number. cost.py is explicit: the
party stages' behaviour as the party shrinks is not published, so count 1 is
a bracket between 12.9 and 18.3 ms on the lab the stage table came from, and
this run measures one cluster rather than resolving that question. What both
the arithmetic and the measurement are for is the RATIO, which is what the
chapter asks a reader to put on a wall.
MSG
