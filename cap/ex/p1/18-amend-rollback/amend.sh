#!/bin/sh
# 18-amend-rollback/amend.sh - a leased transaction writing outside its
# agreement.
#
# Illustrative: needs a cluster of two or more nodes with the key lease armed
# on a table, and the write origin must NOT be the leader - a lease amortises
# a hop the leader does not make. Nothing here was run for the book. No host,
# key or path from anybody's cluster appears in this file.
#
# The chapter:
#
#   If the holder writes a table the lease does not cover, it must ask the
#   leader to amend the lease synchronously - and if that transaction
#   already sits in another subterm, the two are mutually exclusive: neither
#   may commit if the other has. The decision, taken deliberately in October
#   2026, is that this ends in a rollback and the caller retries outside the
#   lease.
#
# Two claims, and they need different setups:
#
#   the amend is SYNCHRONOUS      one transaction is enough: write the
#                                 covered table, then an uncovered one, and
#                                 watch the second statement pay for a call
#                                 to the leader
#   mutual exclusion -> ROLLBACK  needs a second transaction holding the
#                                 other subterm, so phase 4 runs two at once
#
# policy.py beside this file is what the result would be worth: the decision
# is right unless more than about 1% to 13% of leased transactions reach this
# path, and the lease itself stops paying at about 10%. This script can show
# that the path exists and what it does. It cannot produce a rate, and a rate
# is what the decision turns on.
#
# Usage:
#   export NODES="origin-host other-host"   # origin first, and NOT the leader
#   export PGDATABASE=... PGUSER=...
#   export CFG_LEASE=...      # the third consistency level: what arms the
#                             # key lease on a table
#   export CFG_PLAIN=...      # any level for the uncovered table
#   ./amend.sh

set -eu

: "${NODES:?set NODES to a space-separated list of hosts, the origin first}"
: "${CFG_LEASE:?set CFG_LEASE from the operator tool - the third level}"
: "${CFG_PLAIN:?set CFG_PLAIN from the operator tool}"

A=$(echo "$NODES" | awk '{print $1}')
B=$(echo "$NODES" | awk '{print $2}')
: "${B:?this needs at least two hosts in NODES}"

say() { printf '\n== %s\n' "$*"; }

say "BEFORE YOU RUN THIS: is $A the leader?"
echo "   If it is, every phase below is meaningless - the heuristic grants"
echo "   leases to NON-leader nodes, because a leader's check-in is already"
echo "   a function call. ex/p1/18-move-the-leader/who-leads.sql is how to"
echo "   check, and it takes a second."
psql -X -h "$A" -c "
  select x.name, x.value
    from json_to_recordset(yt_info('E'))
         as x(name text, module text, value text)
   where x.name ilike '%lead%'
   order by 1"

say "setup on $A - one covered table, one not"
psql -X -h "$A" -v ON_ERROR_STOP=1 \
     -v lease="$CFG_LEASE" -v plain="$CFG_PLAIN" <<'SQL'
drop table if exists leased;
drop table if exists outside;

-- Integer primary keys on both. The lease gives an integer key a frame
-- rather than a capped set of a hundred actual keys, which is the only
-- case where a lease lasts the twenty seconds it says -
-- ex/p1/18-lease-refused part 4 is that arithmetic.
create table leased  (id int primary key, n bigint not null default 0);
create table outside (id int primary key, n bigint not null default 0);

insert into leased  select generate_series(1, 1000);
insert into outside select generate_series(1, 1000);

-- `leased` at the third consistency level, which is what arms the key
-- lease. `outside` at whatever the operator passed - its level is not the
-- variable here, its ABSENCE FROM THE AGREEMENT is.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.leased',  :'lease'),
            ('A', '.' || current_database() || '.public.outside', :'plain')
on conflict (module, name) do update set value = excluded.value;

select 'leased' as tbl, x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.leased'))
       as x(name text, module text, value text)
 where x.name ilike '%sequential%' or x.name ilike '%consist%'
    or x.name ilike '%commit%'
union all
select 'outside', x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.outside'))
       as x(name text, module text, value text)
 where x.name ilike '%sequential%' or x.name ilike '%consist%'
    or x.name ilike '%commit%'
 order by 1, 2;
SQL

say "PHASE 1: the warm-up, which is the condition and not padding"
echo "   Ten check-ins in a row, inside a two-second window, for the same"
echo "   table, with no other node modifying it. That is what the heuristic"
echo "   watches for; it is not asked."
i=1
while [ "$i" -le 12 ]; do
  psql -X -q -h "$A" -c \
    "update leased set n = n + 1 where id = $i" || true
  i=$(( i + 1 ))
done
echo ""
echo "   Twelve, not ten, because the window is two seconds and a client"
echo "   that is slower than the cluster can lose the run to its own"
echo "   latency. If this takes longer than two seconds end to end, the"
echo "   heuristic saw no run at all and nothing below means anything."

say "PHASE 2: inside the agreement - the cheap case"
psql -X -h "$A" -v ON_ERROR_STOP=0 2>&1 <<'SQL' | sed 's/^/  | /'
\set VERBOSITY verbose
\timing on
begin;
update leased set n = n + 1 where id = 500;
update leased set n = n + 1 where id = 501;
commit;
SQL
echo ""
echo "   Two statements, one table, both covered. If a lease exists, the"
echo "   check-in for both was minted locally. This row is the baseline for"
echo "   the next one and that is all it is."

say "PHASE 3: outside the agreement - the synchronous amend"
psql -X -h "$A" -v ON_ERROR_STOP=0 2>&1 <<'SQL' | sed 's/^/  | /'
\set VERBOSITY verbose
\timing on
begin;
update leased  set n = n + 1 where id = 502;
update outside set n = n + 1 where id = 502;      -- not in the agreement
commit;
SQL
echo ""
echo "   Expect this to SUCCEED and to be slower than phase 2. The amend is"
echo "   synchronous, so the second statement pays for a call to the leader"
echo "   that phase 2 did not make. A rollback needs a conflict, and there"
echo "   is nothing to conflict with yet - that is phase 4."
echo ""
echo "   The chapter gives no SQL state for the amend path, so this script"
echo "   does not claim one. VERBOSITY verbose is on; read what comes back."
echo "   If it is 40001, the application handler in"
echo "   ex/p1/16-every-refusal/classify.py already covers it. If it is"
echo "   anything else, that file's CLUSTER_CODES table is missing a row,"
echo "   and finding that out is worth as much as this phase."

say "PHASE 4: the rollback - two transactions, mutually exclusive"
echo "   One leased transaction writes the uncovered table; another"
echo "   transaction, from $B, is already writing it in a different"
echo "   subterm. Neither may commit if the other has, and the design's"
echo "   choice is that the leased one rolls back."
echo ""
# Heredocs rather than -c: psql will not take a meta-command and SQL in one
# -c string, and VERBOSITY verbose is what prints the SQL state.
leased_then_outside() {
  psql -X -h "$A" -v ON_ERROR_STOP=0 2>&1 | sed 's/^/  leased | /' <<'SQL'
\set VERBOSITY verbose
begin;
update leased  set n = n + 1 where id = 600;
select pg_sleep(0.05);          -- let the other one take its subterm first
update outside set n = n + 1 where id = 600;
commit;
SQL
}

plain_writer() {
  psql -X -h "$B" -v ON_ERROR_STOP=0 2>&1 | sed 's/^/  plain  | /' <<'SQL'
\set VERBOSITY verbose
begin;
update outside set n = n + 1 where id = 600;
select pg_sleep(0.15);          -- still open when the leased one arrives
commit;
SQL
}

plain_writer &
pp=$!
sleep 0.02
leased_then_outside &
pl=$!
wait "$pp" 2>/dev/null || true
wait "$pl" 2>/dev/null || true

say "PHASE 5: the retry, outside the lease"
echo "   The chapter says the caller retries outside the lease. That is the"
echo "   application's job and not the cluster's, so this is what the"
echo "   application would do - the same transaction, once the conflict is"
echo "   gone."
psql -X -h "$A" -v ON_ERROR_STOP=0 2>&1 <<'SQL' | sed 's/^/  | /'
\set VERBOSITY verbose
begin;
update leased  set n = n + 1 where id = 600;
update outside set n = n + 1 where id = 600;
commit;
SQL

say "what each node holds"
for n in $NODES; do
  psql -X -At -h "$n" -F ' ' -c "
    select 'leased 600', n from leased  where id = 600
    union all
    select 'outside 600', n from outside where id = 600" 2>/dev/null \
    | sed "s/^/  $n  /" || echo "  $n  unreachable"
done

cat <<'MSG'

== what this can and cannot establish

IT CAN show the path exists and what it costs: phase 3 against phase 2 is
the synchronous amend, measured as a difference rather than asserted, and
phase 4 is the rollback the design chose over waiting.

IT CANNOT show that a lease was ever granted. This book documents no read
surface for the lease registry on the leader, so a phase 3 that is no slower
than phase 2 has two explanations - no lease, or an amend that costs
nothing - and nothing in the output separates them.
ex/p1/18-lease-refused says the same thing about its own verdicts and
ex/p1/18-three-checkins says it in capitals about its middle row. It is the
same missing surface every time, and it is the one thing that would make
this whole directory a measurement.

IT CANNOT produce a rate, and the rate is what the decision turns on.
policy.py puts the break-even between rollback and waiting at about 1% to
13% of leased transactions, and the lease's own break-even at about 10%. A
provocation is not a frequency. Counting amend-path rollbacks over leased
transactions on a real workload for a day would settle both, and it is one
counter.

== before running this on anything you care about

Phase 4 deliberately creates a conflict and expects a transaction to die.
Both tables are created and dropped by this script, so nothing of yours is
at risk - but the lease it provokes is granted against a real leader on a
real cluster, and a withdrawn lease hands back subterms. Run it where a
rolled-back transaction is uninteresting.

The sleeps in phase 4 are a race, not a synchronisation. If the output shows
both transactions committing, the timing missed and the phase proved
nothing; widen the sleeps and run it again. A phase that depends on a sleep
is a phase that should say so.
MSG
