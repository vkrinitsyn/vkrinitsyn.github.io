#!/bin/sh
# 17-second-writer/two-writers.sh - the row with no right copy.
#
# Illustrative: needs a cluster of two or more nodes. Nothing here was run
# for the book. Hosts come from the environment - no host, key or path from
# anybody's cluster appears in this file.
#
# Chapter 16, on `nodes` count 0 with more than one writer:
#
#   The level is safe only where one node writes the table. A row that two
#   transactions write under it - a network split, a retry that landed
#   elsewhere - has no right copy to pick: the copy with the higher subterm,
#   from its own source, wins; the row is blocked on the cluster's
#   synchronisation until the copies agree, with no new transaction counted
#   as newer meanwhile; and two writes of the same term and subterm are
#   resolved by hand.
#
# and chapter 17, on why it matters:
#
#   The most dangerous change in this chapter... The symptom is not an error
#   at the time of the change; it is rows blocked for manual resolution
#   later, under load, with no obvious cause.
#
# This runs that case deliberately. Unlike ex/p1/16-every-refusal's 55000,
# which needs a genuine divergence and is left as a procedure, this is the
# system's own documented behaviour under a configuration an operator can
# legitimately choose - the subterm resolves it, and only an exact tie needs
# hands. So it is automated, with the tie called out as the one outcome that
# leaves work behind.
#
# Four phases:
#
#   1  one writer, which is the configuration working
#   2  two writers at once, which is the configuration being wrong
#   3  what each node holds, and whether the row is blocked
#   4  the fix - count 1 instead of count 0 - and the refusal instead
#
# Usage:
#   export NODES="host-a host-b"
#   export PGDATABASE=... PGUSER=...
#   export CFG_ZERO=...        # nodes count 0, sequential consistency off
#   export CFG_ONE_SC=...      # nodes count 1, sequential consistency on
#   ./two-writers.sh

set -eu

: "${NODES:?set NODES to a space-separated list of hosts}"
: "${CFG_ZERO:?set CFG_ZERO from the operator tool}"
: "${CFG_ONE_SC:?set CFG_ONE_SC from the operator tool}"

A=$(echo "$NODES" | awk '{print $1}')
B=$(echo "$NODES" | awk '{print $2}')
: "${B:?this needs at least two hosts in NODES}"

say() { printf '\n== %s\n' "$*"; }

set_level() {            # set_level <encoded> <label>
  psql -X -h "$A" -q -v ON_ERROR_STOP=1 -v lvl="$1" -c "
    insert into public.yt_config (module, name, value)
         values ('A', '.' || current_database() || '.public.sessions', :'lvl')
    on conflict (module, name) do update set value = excluded.value"
  printf '   sessions now at: %s\n' "$2"
}

state() {                # state <label>
  printf '\n  %-24s %10s %18s %18s\n' node client_id first_by last_by
  for n in $NODES; do
    psql -X -At -h "$n" -F ' ' -c "
      select client_id, first_by, last_by from sessions where client_id = 7
      " 2>/dev/null | {
      read id f l
      printf '  %-24s %10s %18s %18s\n' "$n" "${id:--}" "${f:--}" "${l:--}"
    } || printf '  %-24s %10s\n' "$n" '?'
  done
  printf '\n  %s\n' "$1"
}

say "setup on $A - the chapter's sessions table, with detect.sql's columns"
psql -X -h "$A" -v ON_ERROR_STOP=1 -v lvl="$CFG_ZERO" <<'SQL'
drop table if exists sessions;

-- No `single_source` check constraint here, deliberately: detect.sql
-- argues for one and this file is about what happens WITHOUT it, which is
-- the state nearly every such table is actually in.
create table sessions (
    client_id bigint      primary key,
    seen_at   timestamptz not null,
    first_by  inet        not null default inet_server_addr(),
    last_by   inet        not null default inet_server_addr()
);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.sessions', :'lvl')
on conflict (module, name) do update set value = excluded.value;

select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.sessions'))
       as x(name text, module text, value text)
 where x.name ilike '%commit%' or x.name ilike '%node%'
    or x.name ilike '%count%'  or x.name ilike '%sequential%'
 order by 1;
SQL

say "PHASE 1: one writer, which is what the level is for"
for i in 1 2 3; do
  psql -X -q -h "$A" -c "
    insert into sessions (client_id, seen_at) values (7, clock_timestamp())
    on conflict (client_id) do update
       set seen_at = excluded.seen_at, last_by = inet_server_addr()"
done
sleep 3
state "every node holds the same row, first_by = last_by. Nothing to see,
  which is the point: this is the designed case and it is cheap."

say "PHASE 2: two writers, at the same moment, on the same row"
echo "   This is what a reconfigured connection pool does by accident."
echo "   Both run at once; neither waits for the other, because at this"
echo "   level the origin commits alone."
(
  psql -X -q -h "$A" -c "
    insert into sessions (client_id, seen_at) values (7, clock_timestamp())
    on conflict (client_id) do update
       set seen_at = excluded.seen_at, last_by = inet_server_addr()" \
    2>&1 | sed 's/^/  A | /'
) &
pa=$!
(
  psql -X -q -h "$B" -c "
    insert into sessions (client_id, seen_at) values (7, clock_timestamp())
    on conflict (client_id) do update
       set seen_at = excluded.seen_at, last_by = inet_server_addr()" \
    2>&1 | sed 's/^/  B | /'
) &
pb=$!
wait "$pa" 2>/dev/null || true
wait "$pb" 2>/dev/null || true

echo ""
echo "   Note what did NOT happen: neither client got an error. Both"
echo "   commits succeeded locally, because at this level the origin is"
echo "   the whole party. The problem is now in the cluster rather than in"
echo "   either application."

sleep 3
state "read the two last_by values. If they differ between nodes, the
  copies have not agreed yet. If they agree, the subterm resolved it and
  the higher one won - which is the documented outcome and is not a repair."

say "PHASE 3: is the row blocked?"
echo "   Write it again, from $A, and watch for 55000 - the row is under"
echo "   repair and the leader has blocked it cluster-wide so the"
echo "   difference cannot grow."
psql -X -h "$A" -v ON_ERROR_STOP=0 2>&1 <<'SQL' | sed 's/^/  | /'
\set VERBOSITY verbose
insert into sessions (client_id, seen_at) values (7, clock_timestamp())
on conflict (client_id) do update
   set seen_at = excluded.seen_at, last_by = inet_server_addr();
SQL
echo ""
echo "   Three outcomes, all of them informative:"
echo ""
echo "   * it succeeds        the subterms differed, the higher one won,"
echo "                        and the row never needed anyone. This is the"
echo "                        likely case and it is why this level is"
echo "                        survivable rather than fatal."
echo "   * 55000              the row is blocked. It is re-checked every"
echo "                        minute and released when the copies agree -"
echo "                        ex/p1/16-every-refusal/classify.py is the"
echo "                        handler, and the backoff is a minute and not"
echo "                        5 ms."
echo "   * it succeeds, and the nodes still disagree in phase 2's table:"
echo "                        the two writes took the same term AND"
echo "                        subterm, which chapter 16 says is resolved"
echo "                        by hand. Keep both nodes' logs. This is the"
echo "                        outcome that leaves work behind, and it is"
echo "                        the reason the level says one writer."
echo ""
echo "   And detect.sql's query, which is the point of that file:"
psql -X -h "$A" -c "
  select client_id, first_by, last_by,
         first_by <> last_by as second_writer_detected
    from sessions where first_by <> last_by"

say "PHASE 4: the fix, which is a level and not a cleverness"
set_level "$CFG_ONE_SC" "nodes count 1, sequential consistency on"
sleep 3
echo ""
echo "   Now the same two writers again. With a party of one peer and"
echo "   conflicts refused rather than merged, one of them should get"
echo "   40409 instead of both committing."
# Heredocs rather than -c: psql will not take a meta-command and SQL in one
# -c string, and VERBOSITY verbose is what prints the SQL state.
conflict_write() {       # conflict_write <host> <tag>
  psql -X -h "$1" -v ON_ERROR_STOP=0 2>&1 <<'SQL' | sed "s/^/  $2 | /"
\set VERBOSITY verbose
insert into sessions (client_id, seen_at) values (7, clock_timestamp())
on conflict (client_id) do update
   set seen_at = excluded.seen_at, last_by = inet_server_addr();
SQL
}

conflict_write "$A" A &
pa=$!
conflict_write "$B" B &
pb=$!
wait "$pa" 2>/dev/null || true
wait "$pb" 2>/dev/null || true
sleep 2
state "one refusal and one commit is the fix working. The refusal is an
  error the application sees at the moment of the conflict, which is the
  whole difference from phase 2."

cat <<'MSG'

== what to take from the four phases

Phase 1 and phase 2 run the SAME STATEMENT at the SAME LEVEL and differ only
in how many nodes ran it. That is the chapter's point about question 3: the
answer is a property of the application's routing and not of the data, the
schema or the configuration - and the configuration cannot tell.

Phase 2's most important output is the absence of an error. Both clients were
told their write succeeded. Nothing was wrong at the moment the change was
made, which is exactly why the chapter calls it the most dangerous change in
it.

Phase 4 is the fix and it costs what ex/p1/17-the-fourth-row brackets: count 1
instead of count 0, so a fan-out, a prepare and a commit with one peer -
somewhere between 12.9 and 18.3 ms against 2.577 on the lab those figures come
from. For a table rewritten on nearly every request that is a large bill, and
the chapter is explicit about the alternative: guarantee the routing. This
script exists to make the cost of NOT guaranteeing it visible, so the bill can
be compared with something.

== before running this on anything you care about

Phase 2 deliberately creates the state the level says not to create. On this
level that is recoverable by design - the subterm picks a winner - and the one
outcome that is not is an exact term-and-subterm tie, which needs an operator.
Use a cluster whose `sessions` table you are willing to truncate.
MSG
