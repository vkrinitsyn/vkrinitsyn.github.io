#!/bin/sh
# 18-three-checkins/measure.sh - the run that would close prices.py part 4.
#
# Illustrative: needs a cluster of three or more nodes and an operator who
# can move leadership. Nothing here was run for the book. No host, key or
# path from anybody's cluster appears in this file - the nodes come from the
# environment and the encoded levels come from the operator tool.
#
# The chapter publishes three leader placements, each with a transaction
# total and a check-in cost. prices.py shows the three rows cannot all be
# explained by their check-in column - three pairs imply 1.24, 3.03 and
# 10.57 write statements per transaction, which is one quantity measured
# three ways and disagreeing 8.5x - and that the published table does not
# record the statement count, so the count has to be solved for rather than
# read.
#
# This sets it instead. Three transactions holding one, two and three write
# statements, each run at each of the three placements: nine points, and a
# straight line through each placement's three.
#
#   slope      per-statement cost. The check-in lives here, and the slope's
#              CHANGE between placements is the check-in's change.
#   intercept  per-transaction cost. The prepare and the commit live here.
#              If the intercept also moves when the leader becomes local,
#              that is prices.py's 3.30 ms residual, found rather than
#              inferred.
#
# Which makes the result a two-way fork and not a number:
#
#   slope moves, intercept does not     the check-in column explains
#                                       everything and the published totals
#                                       came from transactions with
#                                       different statement counts
#   both move                           a local leader cheapens the
#                                       per-transaction part too, and the
#                                       residual is real
#
# Usage:
#   export NODES="origin-host other-host third-host"   # origin first
#   export PGDATABASE=... PGUSER=...
#   export CFG_HALF=...        # commit half, sequential consistency off
#   export CFG_HALF_LEASE=...  # commit half, sequential consistency with
#                              # leases - the third level, which is what
#                              # arms the key lease on this table
#   ./measure.sh

set -eu

here=$(dirname "$0")
: "${NODES:?set NODES to a space-separated list of hosts, the write origin first}"
: "${CFG_HALF:?set CFG_HALF from the operator tool}"
: "${CFG_HALF_LEASE:?set CFG_HALF_LEASE from the operator tool}"

ORIGIN=$(echo "$NODES" | awk '{print $1}')
OTHER=$(echo "$NODES" | awk '{print $2}')
: "${OTHER:?this needs at least two hosts in NODES}"

T=${T:-60}
KEYS=${KEYS:-300000}
SETTLE=${SETTLE:-15}        # the chapter measured about 12 seconds; allow more

say() { printf '\n== %s\n' "$*"; }

bench() {                   # bench <script>
  pgbench -h "$ORIGIN" -n -c 1 -T "$T" -f "$1" 2>&1 | awk '
    /^latency average/ { lat = $(NF-1) }
    /^tps =/           { tps = $3 }
    END                { printf "%s %s\n", lat, tps }'
}

move_leader() {             # move_leader <target>
  # The chapter's one command. Run on a third node it sends a promote
  # request; run on the target it forces an election there. Either is
  # correct - this runs it from the origin, which is how an operator
  # usually reaches it, and the force flag is what gets it past the
  # receiver's anti-bouncing guard.
  psql -X -At -h "$ORIGIN" -c "select yt_info('e:$1')" >/dev/null
  printf '   promote requested for %s; waiting %s s for settling\n' "$1" "$SETTLE"
  sleep "$SETTLE"
}

show_identity() {           # show_identity <label>
  printf '\n  --- who leads, after: %s\n' "$1"
  for n in $NODES; do
    printf '  %s\n' "$n"
    # Printed, not parsed. ex/p1/13-roster-rows says why: which field
    # carries leadership depends on the build, so a script that greps for
    # one name is a script that silently reports the wrong placement. The
    # filter below is a convenience; READ IT, do not trust it.
    psql -X -At -h "$n" -F '=' -c "
      select x.name, x.value
        from json_to_recordset(yt_info('E'))
             as x(name text, module text, value text)
       where x.name ilike '%lead%' or x.name ilike '%term%'
          or x.name ilike '%node%'
       order by 1" 2>/dev/null | sed 's/^/      /' \
      || printf '      unreachable\n'
  done
  printf '\n'
}

say "setup on $ORIGIN - one keyed table, three statement counts to write to"
psql -X -h "$ORIGIN" -v ON_ERROR_STOP=1 -v half="$CFG_HALF" -v keys="$KEYS" <<'SQL'
drop table if exists counter;

-- One table, integer primary key. The key type is not incidental: chapter
-- 18's lease table grants an integer key a frame of keys and gives a uuid
-- or text key only a capped set of a hundred, so an integer key is the
-- only one of the three placements' middle row that can exist at all.
-- ex/p1/18-lease-refused is the file about that.
create table counter (
    id      int         primary key,
    n       bigint      not null default 0,
    touched timestamptz
);

insert into counter (id) select generate_series(1, :keys);

-- Commit level half, sequential consistency off: the chapter's own matrix
-- for the three placements.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.counter', :'half')
on conflict (module, name) do update set value = excluded.value;

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.counter'))
       as x(name text, module text, value text)
 where x.name ilike '%commit%' or x.name ilike '%node%'
    or x.name ilike '%count%'  or x.name ilike '%sequential%'
 order by 1;
SQL

say "placement 1 of 3: leader REMOTE, no lease"
move_leader "$OTHER"
show_identity "promoted $OTHER"
r1_1=$(bench "$here/tx1.sql")
r1_2=$(bench "$here/tx2.sql")
r1_3=$(bench "$here/tx3.sql")

say "placement 2 of 3: leader REMOTE, with a lease on this table"
echo "   Two things have to be true for a lease to exist, and only one of"
echo "   them is a setting."
echo ""
echo "   The setting: the key lease needs the third consistency level, the"
echo "   one above sequential consistency, and arming it is a property of"
echo "   the table rather than a global switch. That is CFG_HALF_LEASE."
echo ""
echo "   The other one: the heuristic is not asked, it watches. A non-leader"
echo "   node qualifies after ten check-ins in a row, inside a two-second"
echo "   window, for the same tables, with no other node modifying them."
echo "   So the warm-up below is not padding - it is the condition."
psql -X -q -h "$ORIGIN" -v ON_ERROR_STOP=1 -v lease="$CFG_HALF_LEASE" -c "
  insert into public.yt_config (module, name, value)
       values ('A', '.' || current_database() || '.public.counter', :'lease')
  on conflict (module, name) do update set value = excluded.value"
sleep 2
# Ten single-statement transactions as fast as the client can send them, on
# one table, from one node. That is the pattern the heuristic looks for.
pgbench -h "$ORIGIN" -n -c 1 -t 10 -f "$here/tx1.sql" >/dev/null 2>&1 || true
r2_1=$(bench "$here/tx1.sql")
r2_2=$(bench "$here/tx2.sql")
r2_3=$(bench "$here/tx3.sql")
echo ""
echo "   WARNING, and it is the weak point of this whole file: nothing here"
echo "   confirms a lease was granted. The book documents no read surface"
echo "   for the leader's lease registry, so a run in which the heuristic"
echo "   never fired looks exactly like placement 1 repeated. If rows 1 and"
echo "   2 come out equal, that is the first thing to suspect and the last"
echo "   thing to conclude."

say "placement 3 of 3: leader LOCAL - on the node that originates the writes"
move_leader "$ORIGIN"
show_identity "promoted $ORIGIN"
# Put the level back: the lease is pointless on the leader itself, which is
# the chapter's own point - the lease only helps a node that is NOT the
# leader. Leaving it armed would measure two changes at once.
psql -X -q -h "$ORIGIN" -v ON_ERROR_STOP=1 -v half="$CFG_HALF" -c "
  insert into public.yt_config (module, name, value)
       values ('A', '.' || current_database() || '.public.counter', :'half')
  on conflict (module, name) do update set value = excluded.value"
sleep 2
r3_1=$(bench "$here/tx1.sql")
r3_2=$(bench "$here/tx2.sql")
r3_3=$(bench "$here/tx3.sql")

say "the nine points"
printf '\n  %-26s %12s %12s %12s\n' placement '1 stmt ms' '2 stmt ms' '3 stmt ms'
printf '  %s\n' '------------------------------------------------------------------'
printf '  %-26s %12s %12s %12s\n' 'remote, no lease' \
  "$(echo "$r1_1" | awk '{print $1}')" \
  "$(echo "$r1_2" | awk '{print $1}')" \
  "$(echo "$r1_3" | awk '{print $1}')"
printf '  %-26s %12s %12s %12s\n' 'remote, with lease' \
  "$(echo "$r2_1" | awk '{print $1}')" \
  "$(echo "$r2_2" | awk '{print $1}')" \
  "$(echo "$r2_3" | awk '{print $1}')"
printf '  %-26s %12s %12s %12s\n' 'local leader' \
  "$(echo "$r3_1" | awk '{print $1}')" \
  "$(echo "$r3_2" | awk '{print $1}')" \
  "$(echo "$r3_3" | awk '{print $1}')"

say "the fit, which is the answer"
# Least squares through three points at x = 1, 2, 3. With x fixed the
# algebra collapses to two differences, so this needs no library: the slope
# is (y3 - y1) / 2 adjusted by y2, and the intercept follows. Written out in
# full rather than simplified, so a reader can check it against chapter 14's
# own fit, which used the same method over chapter 24's points.
fit() {                     # fit <label> <y1> <y2> <y3>
  echo "$2 $3 $4" | awk -v lbl="$1" '{
    n = 3; sx = 1 + 2 + 3; sxx = 1 + 4 + 9;
    sy = $1 + $2 + $3; sxy = 1*$1 + 2*$2 + 3*$3;
    d = n * sxx - sx * sx;
    slope = (n * sxy - sx * sy) / d;
    icept = (sy * sxx - sx * sxy) / d;
    printf "  %-26s slope %8.3f ms/stmt   intercept %8.3f ms\n",
           lbl, slope, icept;
  }'
}
printf '\n'
fit 'remote, no lease'   "$(echo "$r1_1" | awk '{print $1}')" \
                         "$(echo "$r1_2" | awk '{print $1}')" \
                         "$(echo "$r1_3" | awk '{print $1}')"
fit 'remote, with lease' "$(echo "$r2_1" | awk '{print $1}')" \
                         "$(echo "$r2_2" | awk '{print $1}')" \
                         "$(echo "$r2_3" | awk '{print $1}')"
fit 'local leader'       "$(echo "$r3_1" | awk '{print $1}')" \
                         "$(echo "$r3_2" | awk '{print $1}')" \
                         "$(echo "$r3_3" | awk '{print $1}')"

cat <<'MSG'

== how to read the two columns

THE SLOPE is the per-statement cost, and the check-in is in it. The
chapter's published check-in column says the slope should fall by about
2.288 ms from the first row to the third (2,500 us to 212 us). If it falls
by about that, the check-in column is sound on this rig too.

THE INTERCEPT is the per-transaction cost - prepare, commit, the
connection's own overhead - and the check-in is NOT in it. So:

  * intercept flat across all three rows: prices.py's residual was an
    artifact of comparing two sessions, and the check-in column explains
    the published table once the statement count is known.

  * intercept falls when the leader becomes local: a local leader is
    cheapening something charged once per transaction. prices.py put that
    residual at 3.30 ms of the 4.63 ms lease-to-local gain, which is 24% of
    the 13.6 ms the second session attributes to four remote round trips.
    The leader is also a party member, so a fan-out, a prepare or a commit
    becoming in-process is the obvious candidate - and this is the run that
    would turn that from a candidate into a finding.

Either answer is worth having. The second one would mean the chapter is
understating its own best lever: it sells the leader move as a cheaper
check-in, and a falling intercept would make it a cheaper commit as well.

== what this run cannot settle

Three points fit a line with one degree of freedom left over, which is
enough to see a slope and an intercept and not enough to see curvature. If
the per-statement cost is not constant - and chapter 24's three points were
not quite straight - the intercept absorbs the difference, and a moving
intercept then has two possible causes rather than one. Four or five
statement counts would separate those. tx4.sql is left as an exercise, and
the reason it is not here is that writing it is two minutes and running it
honestly is a cluster this book does not have.

Also: the middle row is unverified by construction, as the warning above
says. A run that produces three identical slopes has either disproved the
chapter's check-in column or failed to arm a lease, and nothing in the
output distinguishes those.
MSG
