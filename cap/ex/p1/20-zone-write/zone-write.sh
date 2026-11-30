#!/bin/sh
# 20-zone-write/zone-write.sh - the four nodes that never see it, counted by
# asking all six.
#
# Illustrative: needs a cluster of four or more nodes with at least two zones
# configured. Nothing here was run for the book. No host, key or path from
# anybody's cluster appears in this file - the nodes come from the environment
# and the encoded routing rules come from the operator tool.
#
# routing.py enumerates the rules. The one claim it cannot check is the one
# this script exists for, and it is the chapter's own first live check:
#
#   a write originating in a minority zone is accepted, lands on both nodes of
#   that zone, and reaches none of the other four
#
# "Reaches none of the other four" is a count, and it is a count this script
# can take directly: write the row once, then ask EVERY node whether it has
# it. A holder answers 1 and a non-holder answers 0, and the shape of the
# answer across the cluster is the fan-out.
#
# Four phases:
#
#   1  the rules, printed per table, not parsed
#   2  the gate: four origins against three tables, including the pair that
#      routing.py part 3 says a weaker system would accept
#   3  the fan-out: every node asked about the same row
#   4  the price of a small zone against a flat table
#
# Usage:
#   export IN_ZONE=host-a        # a node in the zone the table is routed to
#   export OUT_ZONE=host-b       # a node in another zone
#   export TOP=host-c            # a node in the zone that may write the
#                                # mirror; set it to OUT_ZONE if there is no
#                                # third zone and skip the mirror cells
#   export NODES="host-a host-b host-c host-d"      # every node, for phase 3
#   export PGDATABASE=... PGUSER=...
#   export CFG_ZONED=...         # held by IN_ZONE's zone, written by it too
#   export CFG_MIRROR=...        # held by IN_ZONE's zone, written by TOP's
#   export CFG_FLAT=...          # no zone rule at all
#   ./zone-write.sh

set -eu

: "${IN_ZONE:?set IN_ZONE to a node the zoned table is routed to}"
: "${OUT_ZONE:?set OUT_ZONE to a node in another zone}"
: "${TOP:?set TOP to the node whose zone may write the mirror}"
: "${NODES:?set NODES to the whole cluster, space separated}"
: "${CFG_ZONED:?set CFG_ZONED from the operator tool}"
: "${CFG_MIRROR:?set CFG_MIRROR from the operator tool}"
: "${CFG_FLAT:?set CFG_FLAT from the operator tool}"

T=${T:-30}
SETTLE=${SETTLE:-5}
say() { printf '\n== %s\n' "$*"; }

say "the shape, read out of the rows - on $IN_ZONE"
psql -X -h "$IN_ZONE" -At -F '  ' -c "
  select x.name, x.value
    from json_to_recordset(yt_info('E')) as x(name text, value text)
   order by 1" 2>&1 | sed 's/^/   /'
echo ""
echo "   Find this node zone in there, and its tier. Which field carries"
echo "   them depends on the build, so read the payload and do not grep it -"
echo "   ex/p1/13-roster-rows is where that convention comes from, and"
echo "   ex/p1/20-map-from-rows reads the whole map the same way."

say "setup - three tables, identical in every way except one row each"
psql -X -h "$IN_ZONE" -v ON_ERROR_STOP=1 -v zoned="$CFG_ZONED" \
     -v mirror="$CFG_MIRROR" -v flat="$CFG_FLAT" <<'SQL'
drop table if exists zone_rows;
drop table if exists mirror_rows;
drop table if exists flat_rows;

create table zone_rows   (id int primary key, n bigint not null default 0);
create table mirror_rows (id int primary key, n bigint not null default 0);
create table flat_rows   (id int primary key, n bigint not null default 0);

insert into zone_rows   select generate_series(1, 10000);
insert into mirror_rows select generate_series(1, 10000);
insert into flat_rows   select generate_series(1, 10000);

-- The experiment is these three rows and nothing else. zone_rows is held and
-- written by one zone; mirror_rows is held by that zone and written by
-- another, which is the pair routing.py part 3 counts; flat_rows has no zone
-- rule, which is the case that has to keep working.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.zone_rows',   :'zoned'),
            ('A', '.' || current_database() || '.public.mirror_rows', :'mirror'),
            ('A', '.' || current_database() || '.public.flat_rows',   :'flat')
on conflict (module, name) do update set value = excluded.value;
SQL

say "PHASE 1: what each table resolves to - printed, not parsed"
for tbl in zone_rows mirror_rows flat_rows; do
  printf '\n   --- %s\n' "$tbl"
  psql -X -h "$IN_ZONE" -At -F '=' -c "
    select x.name, x.value
      from json_to_recordset(
             yt_info('a:' || current_database() || '.public.$tbl'))
           as x(name text, module text, value text)
     order by 1" 2>&1 | sed 's/^/      /'
done
echo ""
echo "   Two fields to find in the first two blocks and not the third: the"
echo "   zones that hold the table, and the zones that may originate writes"
echo "   to it. They should differ on mirror_rows and agree on zone_rows."
echo "   If the payload carries only one of the two, this cluster does not"
echo "   have the distinction and phase 2 cell 4 will succeed."

say "PHASE 2: four origins, three tables"
cell() {                # cell <host> <table> <label>
  printf '\n   --- %s from %s   (%s)\n' "$2" "$1" "$3"
  psql -X -h "$1" -v ON_ERROR_STOP=0 2>&1 <<SQL | sed 's/^/      /'
\\set VERBOSITY verbose
\\timing on
update $2 set n = n + 1 where id = 1;
SQL
}

cell "$IN_ZONE"  zone_rows   "expect: accepted"
cell "$OUT_ZONE" zone_rows   "expect: REFUSED - another zone"
cell "$TOP"      mirror_rows "expect: accepted - the writing zone"
cell "$IN_ZONE"  mirror_rows "expect: REFUSED - holds it, cannot write it"
cell "$OUT_ZONE" flat_rows   "expect: accepted - no rule to fire"

echo ""
echo "   The fourth cell is the one worth the setup. That node HOLDS"
echo "   mirror_rows: it has the rows, it serves reads from them, and it may"
echo "   not change them. A system with only the holding rule accepts that"
echo "   write, and routing.py part 3 counts how many such pairs a five-table"
echo "   schema has."
echo ""
echo "   No SQL state is claimed for either refusal. The chapter gives none."
echo "   VERBOSITY verbose is on - read what comes back, and if it is a code"
echo "   ex/p1/16-every-refusal/classify.py does not know, that file is"
echo "   missing a row."

say "PHASE 3: the fan-out - ask every node about the same row"
echo "   One write landed on zone_rows id 1 in phase 2. Waiting ${SETTLE}s for"
echo "   it to settle, then asking each node directly."
sleep "$SETTLE"
printf '\n   %-22s %10s %10s %10s\n' "node" "zone_rows" "mirror" "flat"
printf '   %s\n' "------------------------------------------------------------"
for h in $NODES; do
  printf '   %-22s' "$h"
  for tbl in zone_rows mirror_rows flat_rows; do
    v=$(psql -X -h "$h" -At -c \
        "select coalesce(sum(n), -1) from $tbl where id = 1" 2>/dev/null \
        || echo "err")
    printf '%10s' "$v"
  done
  printf '\n'
done
cat <<'MSG'

   A node that holds the table answers with the counter; a node that does not
   answers 0 if the table exists there empty, or -1 / err if it does not.
   Which of those three it is, is itself information: the chapter says a
   record arriving at a node outside the routing is DROPPED rather than
   stored and hidden, so a non-holder answering with a count above zero is
   the apply point failing, and that is worth stopping for.

   The expected shape is two nodes with a count on zone_rows and the rest
   without, every node with a count on flat_rows, and mirror_rows wherever it
   is held. Two of six and four quiet is routing.py part 4; the share that
   does no work is the scaling claim.

   Two cautions. A zero can also mean the write has not arrived yet, which is
   why there is a settle wait and why it should be raised rather than trusted
   if the shape looks wrong. And asking each node directly is the point: a
   query routed through the cluster would answer from a holder and tell you
   nothing about who has the row.
MSG

say "PHASE 4: and what the small zone costs"
bench() {               # bench <host> <table>
  cat > /tmp/zw-$$.sql <<SQL
\\set k random(1, 10000)
update $2 set n = n + 1 where id = :k;
SQL
  printf '   %-26s' "$2 from $1"
  pgbench -h "$1" -n -c 1 -T "$T" -f /tmp/zw-$$.sql 2>&1 | awk '
    /^latency average/ { lat = $(NF-1) }
    /^tps =/           { tps = $3 }
    END { printf "%10s ms  %10s tps\n", lat, tps }'
  rm -f /tmp/zw-$$.sql
}
echo ""
bench "$IN_ZONE" zone_rows
bench "$IN_ZONE" flat_rows

cat <<'MSG'

== reading the two timings

The zoned table should be faster, and the ratio is the two holder counts and
nothing else: a zone holding 2 of 4 nodes saves little, 2 of 50 saves most of
the write. Divide the holder counts before reading the latencies.

What the gap is NOT is free. Fewer acknowledgements is fewer copies, which
chapter 21 prices in durability, and chapter 16 refuses `half` and `all` on a
placed table for exactly that reason. The zoned table here is cheap because
its world is small, not because the cluster found a shortcut.

== what this cannot show

The map. Phase 1 prints what one node resolved, and whether the other five
resolved the same thing is ex/p1/20-map-from-rows - which matters here,
because phase 3 reads every node and a disagreement in the map would show up
as a fan-out that looks wrong rather than as an error.

Nor the two direction booleans: filtering by tier needs a record crossing a
tier boundary, which needs a second tier, and this script's fixture is about
zones. ex/p1/20-tier-direction is that half.

And nothing here provokes the apply point. Phase 3's warning about a
non-holder answering with a count is a check against it, not a test of it: to
make a record arrive where it may not, the routing has to change while a
statement is in flight, which this script cannot arrange.
MSG
