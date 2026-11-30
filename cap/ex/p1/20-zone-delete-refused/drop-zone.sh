#!/bin/sh
# 20-zone-delete-refused/drop-zone.sh - provoke the stale map, and read the
# divergence off every node.
#
# Illustrative: needs a cluster of three or more nodes. Nothing here was run
# for the book. No host, key or path from anybody's cluster appears in this
# file - the nodes come from the environment and the encoded routing rule
# comes from the operator tool.
#
# ===========================================================================
# THIS SCRIPT DELETES A CONFIGURATION ROW AND THEN DELIBERATELY LEAVES A
# TABLE ROUTED TO A ZONE THAT NO LONGER EXISTS. That is the state the chapter
# says must not be reached. Run it on a test cluster, on tables it created,
# and read phase 6 before you start - it restores the routing, and if the
# script dies before phase 6 you have to restore it by hand.
# ===========================================================================
#
# delete.py models the precondition and the stale map. The precondition it
# cannot exercise, because the chapter describes the delete as a job and this
# book names no call for it. What this script CAN do is the raw operation
# underneath the job, and it happens to be the exact operation whose
# replication caused the gap:
#
#   A deleted configuration row arrives at the other nodes as its key alone,
#   and the placement map kept the entry until the next restart.
#
# Delete the row with SQL and that is the gap, provoked directly. Then ask
# every node what the table's routing resolves to. A node that has rebuilt its
# map answers one thing and a node that has not answers another, and the two
# answers side by side are delete.py part 4 on a real cluster.
#
# Six phases:
#
#   1  a zone, written as rows, confirmed on every node
#   2  a table routed to it, confirmed on every node
#   3  the row deleted - and every node asked again
#   4  a write to the table whose zone is gone
#   5  what the precondition would have done instead
#   6  put it back
#
# Usage:
#   export NODES="host-a host-b host-c"     # every node
#   export HOME_NODE=host-a                 # where the DDL runs
#   export PGDATABASE=... PGUSER=...
#   export CFG_ZONED=...     # routes the table to the zone named in ZONE
#   export CFG_FLAT=...      # no zone rule - phase 6 restores this
#   export ZONE=throwaway    # the zone name to look for
#
# and then, AFTER reading phase 2 output, the row phase 3 is to delete:
#
#   export ZONE_MODULE=...   # its module, exactly as phase 2 printed it
#   export ZONE_NAME=...     # its name, exactly as phase 2 printed it
#
# Without those two, phase 3 prints the statement it would run and deletes
# nothing. That is deliberate: a predicate wide enough to find the zone row
# without being told is wide enough to take the table rule with it, since a
# rule routing a table to the zone carries the zone name in its own value.
#   ./drop-zone.sh

set -eu

: "${NODES:?set NODES to the whole cluster, space separated}"
: "${HOME_NODE:?set HOME_NODE to the node the test table lives on}"
: "${CFG_ZONED:?set CFG_ZONED from the operator tool}"
: "${CFG_FLAT:?set CFG_FLAT from the operator tool}"
ZONE=${ZONE:-throwaway}
SETTLE=${SETTLE:-5}

say() { printf '\n== %s\n' "$*"; }

# The one query this script repeats: what does THIS node think the table's
# routing is? yt_info resolves against the node's own map, so this is the
# closest thing to reading the map that the book documents.
resolved() {             # resolved <host> <table>
  psql -X -h "$1" -At -F '=' -c "
    select x.name, x.value
      from json_to_recordset(
             yt_info('a:' || current_database() || '.public.$2'))
           as x(name text, module text, value text)
     where x.name ilike '%zone%' or x.name ilike '%node%'
        or x.name ilike '%commit%'
     order by 1" 2>&1 | tr '\n' ' '
}

everyone() {             # everyone <table> <label>
  printf '\n   %s\n' "$2"
  for h in $NODES; do
    printf '   %-20s ' "$h"
    resolved "$h" "$1"
    printf '\n'
  done
}

say "the configuration rows this cluster holds, before anything"
psql -X -h "$HOME_NODE" -c "
  select module, count(*) as rows
    from public.yt_config
   group by module
   order by module"
echo ""
echo "   This script writes one zone row and one table row and deletes the"
echo "   zone row. It touches nothing else. If a module here is unfamiliar,"
echo "   read ex/p1/20-tier-direction/tiers.sql section 2 first - which"
echo "   module carries zone rows is not something this book names, so the"
echo "   row this script writes is the only one it knows the shape of."

say "PHASE 1: a table, and a zone rule that names $ZONE"
psql -X -h "$HOME_NODE" -v ON_ERROR_STOP=1 -v zoned="$CFG_ZONED" <<'SQL'
drop table if exists drop_me;
create table drop_me (id int primary key, n bigint not null default 0);
insert into drop_me select generate_series(1, 1000);
SQL
psql -X -h "$HOME_NODE" -v ON_ERROR_STOP=1 -v zoned="$CFG_ZONED" <<'SQL'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.drop_me', :'zoned')
on conflict (module, name) do update set value = excluded.value;
SQL
sleep "$SETTLE"
everyone drop_me "what each node resolves for drop_me, with the zone in place"
echo ""
echo "   Every line should be the same. If they already differ, stop: the"
echo "   maps are divided before this script has deleted anything, and"
echo "   ex/p1/20-map-from-rows is the file about that."

say "PHASE 2: and the zone row itself"
echo "   The zone row is the one whose delete is the subject. Find it:"
psql -X -h "$HOME_NODE" -v zone="$ZONE" -c "
  select module, name,
         case when length(value) > 40
              then substr(value, 1, 37) || '...' else value end as value,
         case when name like '%' || :'zone' || '%' then 'name'
              else 'value only' end as matched_on
    from public.yt_config
   where name like '%' || :'zone' || '%'
      or value like '%' || :'zone' || '%'
   order by module, name"
echo ""
echo "   If that came back empty, this cluster stores the zone membership"
echo "   somewhere this query does not look. That is a finding about the"
echo "   query and not about the cluster: go back to tiers.sql section 2 and"
echo "   read every module."
echo ""
echo "   Note that the list above has at least two kinds of row in it: the"
echo "   zone membership row, and the drop_me rule from phase 1, which names"
echo "   the zone in its own value. Phase 3 must delete the FIRST and leave"
echo "   the second, because the whole point is a table still routed to a"
echo "   zone that is gone - so it deletes one row, by module and name, and"
echo "   you tell it which:"
echo ""
echo "      export ZONE_MODULE=... ZONE_NAME=..."
echo ""
echo "   taken from the two columns above. Re-run with them set."

say "PHASE 3: delete the row, then ask every node again"
echo "   This is the gap. A deleted configuration row replicates as its key"
echo "   alone, and before the fix the placement map kept the entry until the"
echo "   next restart."
if [ -z "${ZONE_MODULE:-}" ] || [ -z "${ZONE_NAME:-}" ]; then
  echo ""
  echo "   ZONE_MODULE and ZONE_NAME are not set, so nothing is deleted."
  echo "   The statement this phase would run, once you have picked the row"
  echo "   out of phase 2:"
  echo ""
  echo "      delete from public.yt_config"
  echo "       where module = :mod and name = :nm;"
  echo ""
  echo "   One row, named exactly. Set the two variables and run again."
else
  psql -X -h "$HOME_NODE" -v ON_ERROR_STOP=0 \
       -v mod="$ZONE_MODULE" -v nm="$ZONE_NAME" <<'SQL'
\set VERBOSITY verbose
delete from public.yt_config
 where module = :'mod'
   and name = :'nm';
SQL
fi
sleep "$SETTLE"
everyone drop_me "the same query, with the zone row gone"
cat <<'MSG'

   Three outcomes, and they are all worth having.

   EVERY LINE IDENTICAL AND CHANGED - the fix is in this build. Each node
   rebuilt its map from the rows on the delete, which is what the roster
   already did for node rows, and the cluster agrees about a zone that is
   gone.

   EVERY LINE IDENTICAL AND UNCHANGED - every node is still carrying the
   deleted zone. That is the gap, on every node at once, and the only remedy
   before the fix was a restart.

   LINES THAT DIFFER - the interesting one, and the one delete.py part 4
   counts. Some nodes rebuilt and some did not, which means this cluster is
   part-way through something, and the maps are most divided in the middle:
   18 of 30 ordered pairs on six nodes with three restarted. Nothing raises
   while they are.
MSG

say "PHASE 4: and a write to the table whose zone is gone"
echo "   The chapter: a zone deleted under a live table is a table whose"
echo "   routing rule names something that no longer exists, and chapter 16"
echo "   read-time resolution would then quietly resolve it to a default."
echo ""
echo "   Quietly is the claim. So write, and see whether anything says so."
psql -X -h "$HOME_NODE" -v ON_ERROR_STOP=0 <<'SQL'
\set VERBOSITY verbose
\timing on
update drop_me set n = n + 1 where id = 1;
SQL
echo ""
echo "   If that succeeded with no notice, the claim holds and the table is"
echo "   now committing at whatever the default resolves to rather than at"
echo "   what its own rule asked for. Compare the commit field in phase 1"
echo "   against phase 3: if it moved, the guarantee moved with it, and"
echo "   nothing in this output mentions that."
echo ""
echo "   No SQL state is claimed for any of this. There may not be one -"
echo "   resolving to a default is not an error, which is the whole problem."

say "PHASE 5: what the precondition would have done instead"
cat <<'MSG'
   Nothing in this script went through the job. The chapter says deleting a
   zone is a job, that a zone with a node still placed in it or a table still
   routed to it is REFUSED, and that the refusal names the nodes and the
   tables - and this book names no call for it, so the job is the one thing
   here that cannot be exercised.

   Which is the point of running phases 3 and 4 at all. They are what the
   precondition exists to prevent, performed with the two SQL statements an
   operator already has. The refusal is not a nicety on top of a safe
   operation; it is the only thing standing between a DELETE and a routing
   rule that names nothing.

   If this cluster exposes the job, three runs are worth making and this
   script cannot make them:

     drop the zone with the table still routed    expect REFUSED, naming
                                                  drop_me
     move the table, drop again                   expect REFUSED, naming the
                                                  nodes still placed there
     move the nodes, drop again                   expect success

   And the order matters: delete.py part 2 is why tables come before nodes,
   and the refusal does not say so.
MSG

say "PHASE 6: put it back"
echo "   Restoring drop_me to a flat rule, so nothing is left pointing at a"
echo "   zone that does not exist."
psql -X -h "$HOME_NODE" -v ON_ERROR_STOP=1 -v flat="$CFG_FLAT" <<'SQL'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.drop_me', :'flat')
on conflict (module, name) do update set value = excluded.value;
SQL
sleep "$SETTLE"
everyone drop_me "after restoring the flat rule"
echo ""
echo "   Then drop the table when you are finished with it:"
echo "      drop table drop_me;"
echo "      delete from public.yt_config"
echo "       where name = '.' || current_database() || '.public.drop_me';"
echo ""
echo "   The zone row is NOT restored, if phase 3 deleted one - recreating"
echo "   it is the job this script cannot call, and writing the row back by"
echo "   hand would be guessing at its shape. Which is a reason to run this"
echo "   on a cluster whose zones you are willing to rebuild."

cat <<'MSG'

== what this cannot show

The precondition and the force flag, which are the chapter's own subject here
and are reached only through the job. delete.py part 3 is the enumeration of
the four states instead, and its finding - that the flag has exactly one
reachable use, and that the chapter's sentence leaves the dangerous reading of
it available - is a reading of the text and not of the code.

The map. Phase 3 asks each node what a table's routing RESOLVES to, which is
the closest thing to reading the map that this book documents, and a resolved
value is downstream of the map rather than the map itself. Two nodes could
resolve the same value from different maps.

How long the stale window was. "Until the next restart" is not a duration, and
nothing here measures how long a node runs between restarts.

And whether the three outcomes in phase 3 are the only three. A node that
rebuilt its map partially, or rebuilt it from rows that had not all arrived,
would print something this script would read as one of the three.
MSG
