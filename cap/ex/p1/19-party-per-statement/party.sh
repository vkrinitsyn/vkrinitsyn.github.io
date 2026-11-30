#!/bin/sh
# 19-party-per-statement/party.sh - the party priced, because it cannot be
# printed.
#
# Illustrative: needs a cluster of three or more nodes with at least one zone
# configured, so that a table can be routed to a strict subset of them.
# Nothing here was run for the book. No host, key or path from anybody's
# cluster appears in this file - the nodes come from the environment and the
# encoded zone rule comes from the operator tool.
#
# The chapter says the party decides three things: who is a candidate,
# whether the write may happen at all, and what happens to a record that
# arrives anyway. None of the three is readable - the party is computed per
# statement on the leader and this book documents no call that returns one.
#
# So this measures the party instead of reading it. Four cells:
#
#                      write from an IN-zone node   from an OUT-of-zone node
#   flat table         succeeds                     succeeds
#   zoned table        succeeds, and is CHEAPER     REFUSED
#
# Three of the four are the mechanism working and the fourth is the gate.
# The cheaper cell is the whole point of the chapter: a write that involves
# two nodes out of ten is a write whose cost does not grow with the ten.
#
# Usage:
#   export IN_ZONE=host-a        # a node the zoned table is routed to
#   export OUT_ZONE=host-b       # a node it is not
#   export NODES="host-a host-b host-c ..."
#   export PGDATABASE=... PGUSER=...
#   export CFG_HALF=...          # commit half, no zone rule
#   export CFG_HALF_ZONED=...    # commit half, routed to the zone IN_ZONE is in
#   ./party.sh

set -eu

: "${IN_ZONE:?set IN_ZONE to a node the zoned table is routed to}"
: "${OUT_ZONE:?set OUT_ZONE to a node it is not routed to}"
: "${NODES:?set NODES to the whole cluster, space separated}"
: "${CFG_HALF:?set CFG_HALF from the operator tool}"
: "${CFG_HALF_ZONED:?set CFG_HALF_ZONED from the operator tool}"

T=${T:-30}
say() { printf '\n== %s\n' "$*"; }

say "setup on $IN_ZONE - one flat table, one zoned, nothing else different"
psql -X -h "$IN_ZONE" -v ON_ERROR_STOP=1 \
     -v flat="$CFG_HALF" -v zoned="$CFG_HALF_ZONED" <<'SQL'
drop table if exists flat_rows;
drop table if exists zoned_rows;

-- Identical shapes. The only difference between these two tables is the
-- configuration row below, which is the experiment.
create table flat_rows  (id int primary key, n bigint not null default 0);
create table zoned_rows (id int primary key, n bigint not null default 0);

insert into flat_rows  select generate_series(1, 10000);
insert into zoned_rows select generate_series(1, 10000);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.flat_rows',  :'flat'),
            ('A', '.' || current_database() || '.public.zoned_rows', :'zoned')
on conflict (module, name) do update set value = excluded.value;
SQL

say "what each table resolves to - printed, not parsed"
for tbl in flat_rows zoned_rows; do
  printf '\n   --- %s\n' "$tbl"
  psql -X -h "$IN_ZONE" -At -F '=' -c "
    select x.name, x.value
      from json_to_recordset(
             yt_info('a:' || current_database() || '.public.$tbl'))
           as x(name text, module text, value text)
     order by 1" 2>&1 | sed 's/^/      /'
done
echo ""
echo "   Find the zone field in the second block and not in the first. Which"
echo "   field that is depends on the build - chapter 20 is the subject and"
echo "   ex/p1/13-roster-rows is the convention: read the payload, do not"
echo "   grep it."
echo ""
echo "   And count the nodes the zone holds. That number is the denominator"
echo "   for every write below - ex/p1/19-denominator is the file about what"
echo "   happens when it is confused with the cluster size."

say "the four cells"
cell() {                # cell <host> <table> <label>
  printf '\n   --- %s on %s\n' "$2" "$3"
  psql -X -h "$1" -v ON_ERROR_STOP=0 2>&1 <<SQL | sed 's/^/      /'
\\set VERBOSITY verbose
\\timing on
update $2 set n = n + 1 where id = 1;
SQL
}

cell "$IN_ZONE"  flat_rows  "an in-zone node"
cell "$OUT_ZONE" flat_rows  "an out-of-zone node"
cell "$IN_ZONE"  zoned_rows "an in-zone node"
cell "$OUT_ZONE" zoned_rows "an out-of-zone node - EXPECT A REFUSAL"

echo ""
echo "   The fourth cell is the gate: a write originating where the table"
echo "   may not be written is refused. The chapter gives no SQL state for"
echo "   it, so this script does not claim one - VERBOSITY verbose is on,"
echo "   read what comes back, and if it is a code"
echo "   ex/p1/16-every-refusal/classify.py does not know, that file is"
echo "   missing a row."
echo ""
echo "   And note WHERE it is refused. The refusal comes from the leader,"
echo "   after a round trip, not locally and instantly. For zone routing"
echo "   that is a cost without a reason - the origin does know its own"
echo "   zone - and for shard placement it is the only safe arrangement,"
echo "   because the origin does not hold the live ring. enforce.py part 4"
echo "   is that asymmetry worked through."

say "and the price of a smaller party"
echo "   One timing is an anecdote. This is the same statement at volume,"
echo "   from the in-zone node, against both tables: same shape, same commit"
echo "   level, same key, different node set."
bench() {               # bench <table>
  cat > /tmp/party-$$.sql <<SQL
\\set k random(1, 10000)
update $1 set n = n + 1 where id = :k;
SQL
  pgbench -h "$IN_ZONE" -n -c 1 -T "$T" -f /tmp/party-$$.sql 2>&1 | awk '
    /^latency average/ { lat = $(NF-1) }
    /^tps =/           { tps = $3 }
    END { printf "  %8s ms  %8s tps\n", lat, tps }'
  rm -f /tmp/party-$$.sql
}
printf '\n   flat_rows   '
bench flat_rows
printf '   zoned_rows  '
bench zoned_rows

cat <<'MSG'

== what to take from the two timings

The zoned table should be FASTER, and the ratio is the chapter's scaling
claim in its smallest possible form: the flat table's party is a majority of
the whole cluster, the zoned table's is a majority of its zone, and the
difference is nodes that no longer have to answer.

What the ratio is NOT is a measurement of zoning in general. It depends
entirely on the two denominators - a zone holding 2 of 3 nodes saves almost
nothing, and a zone holding 2 of 50 saves most of the write. Divide the two
holder counts before reading the two latencies, and ex/p1/19-denominator
section 3 computes what each level asks for at each count.

== what this cannot show

The party itself. Three cells succeeding and one being refused is consistent
with the party being computed exactly as the chapter says, and it is also
consistent with several other mechanisms that would produce the same four
outcomes. What would settle it is one call returning the last party a
statement drew - the table, the holders, the slots and the acks - and this
book documents none.

It also cannot show the third enforcement point. A record that arrives at a
node the table is not routed to is dropped rather than stored and hidden,
and producing that case needs the zone to change WHILE a statement is in
flight. That is a race this script cannot arrange, and enforce.py part 1
lists it as one of the two cases no earlier check can see.
MSG
