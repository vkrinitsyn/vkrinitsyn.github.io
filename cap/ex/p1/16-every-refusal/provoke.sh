#!/bin/sh
# 16-every-refusal/provoke.sh - each of the four, on purpose.
#
# Illustrative: needs a cluster of two or more nodes. Nothing here was run
# for the book. Hosts come from the environment - no host, key or path from
# anybody's cluster appears in this file.
#
# classify.py is the handler each refusal wants. This is where the refusals
# come from, so a reader can put the two side by side and see their own
# driver's error path exercised by the real codes instead of by a mock.
#
# Three of the four are provoked automatically. The fourth is not, and the
# reason is in its block.
#
#   55409  the row changed underneath the write - a stale premise; two
#          writers meeting under sequential consistency get it too
#   40001  the same conflict with the delta setting on, and the lower
#          subterm case ex/p1/12-lower-subterm-retry covers properly
#   0A000  a savepoint inside a replicated write - one session, no setup
#   55000  a row under repair - NOT provoked here. See its block.
#
# Usage:
#   export NODES="host-a host-b"
#   export PGDATABASE=... PGUSER=...
#   export CFG_SC=...      # a level with sequential consistency ON
#   ./provoke.sh

set -eu

: "${NODES:?set NODES to a space-separated list of hosts}"
: "${CFG_SC:?set CFG_SC from the operator tool - a level with sc on}"

A=$(echo "$NODES" | awk '{print $1}')
B=$(echo "$NODES" | awk '{print $2}')
: "${B:?this needs at least two hosts in NODES}"

GAP=${GAP:-2}

say() { printf '\n== %s\n' "$*"; }

say "setup on $A - one row, on a table that refuses merges"
psql -X -h "$A" -v ON_ERROR_STOP=1 -v sc="$CFG_SC" <<'SQL'
drop table if exists one_row;
create table one_row (
    id      int    primary key,
    v       bigint not null,
    last_by text
);
insert into one_row values (1, 0, 'setup');

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.one_row', :'sc')
on conflict (module, name) do update set value = excluded.value;

-- Confirm sequential consistency is actually ON. Without it, the whole
-- script provokes nothing and looks like a cluster that never conflicts.
select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.one_row'))
       as x(name text, module text, value text)
 where x.name ilike '%sequential%' or x.name ilike '%commit%'
    or x.name ilike '%node%'
 order by 1;
SQL

# --------------------------------------------------------------------------
# The overlapping pair, which produces 55409 or 40001 depending on the delta
# setting. One function, called twice.
# --------------------------------------------------------------------------
collide() {              # collide <delta-setting> <label>
  work=$(mktemp -d)
  f="$work/a"
  mkfifo "$f"
  ( psql -X -h "$A" -v ON_ERROR_STOP=0 -f "$f" 2>&1 | sed 's/^/  A | /' ) &
  pa=$!
  exec 3>"$f"
  a() { printf '%s\n' "$*" >&3; }

  a "\\set VERBOSITY verbose"
  a "set yt_cluster.delta = $1;"
  a "begin;"
  a "update one_row set v = v + 1, last_by = 'A-$2' where id = 1;"
  sleep "$GAP"

  printf '  B | writing the same row on %s, and committing first\n' "$B"
  psql -X -h "$B" -v ON_ERROR_STOP=0 2>&1 <<SQL | sed 's/^/  B | /'
\\set VERBOSITY verbose
set yt_cluster.delta = $1;
begin;
update one_row set v = v + 100, last_by = 'B-$2' where id = 1;
commit;
SQL

  sleep 1
  a "\\echo '-- A commits into a row B has already moved'"
  a "commit;"
  a "select v, last_by from one_row where id = 1;"
  sleep "$GAP"
  exec 3>&-
  wait "$pa" 2>/dev/null || true
  rm -rf "$work"
}

say "1 and 2: the collision, with the delta setting OFF"
echo "   Expect 55409 - the row changed underneath the write. The chapter"
echo "   calls this a stale premise and not a stale read, and classify.py"
echo "   routes it to the caller rather than retrying it."
collide off 1

say "3: the same collision, with the delta setting ON"
echo "   Expect 40001 instead. ex/p1/14-value-not-delta is where this is"
echo "   argued: the setting changes the refusal and leaves the change"
echo "   stream untouched, which makes it a promise rather than a mechanism."
collide on 2

say "4: two writers meeting where a merge is not configured"
echo "   The pair above is already this case: under sequential consistency"
echo "   a conflicting commit is refused 55409, and only a table whose two"
echo "   writes would merge gets 40001 instead. If both commits land and"
echo "   neither raises, check the setup block's output, not the timing."
echo ""
echo "   Two origins writing simultaneously rather than one after the"
echo "   other is ex/p1/12-subterm-order's shape. Run it with this table's"
echo "   configuration and read its digests."

say "5: 0A000 - one session, no setup, no second node"
echo "   This one needs nothing. A savepoint around part of a replicated"
echo "   write is refused, because chapter 11's boundary will not"
echo "   half-replicate a transaction."
psql -X -h "$A" -v ON_ERROR_STOP=0 2>&1 <<'SQL' | sed 's/^/  | /'
\set VERBOSITY verbose
begin;
savepoint s1;
update one_row set v = v + 1, last_by = 'savepoint probe' where id = 1;
rollback to savepoint s1;
commit;
SQL
echo ""
echo "   ex/p1/11-savepoint-refusal is the full treatment, including the"
echo "   PL/pgSQL EXCEPTION block, which is a savepoint wearing a"
echo "   different name and is the form most people meet first."

cat <<'MSG'

== 6: 55000 - a row under repair. NOT provoked by this script.

To see 55000 a row has to be genuinely divergent: different on one node
from the rest, detected, and blocked cluster-wide by the leader. There is
no way to arrange that without deliberately putting a cluster into the
state chapter 23 exists to get it out of.

The procedure, for a cluster that is yours to break:

  1. pause one node          yt.node = local, then pg_reload_conf()
                             - ex/p1/11-paused-node has the mechanism
  2. write the SAME ROW on the paused node and on an unpaused one, to
     different values. The paused node's write reaches nobody and nobody's
     reaches it, which is the divergence.
  3. restore the node's uuid and reload.
  4. write that row again from anywhere, and watch for 55000.

Step 2 is the step to think about before running. It is the one action
these examples otherwise avoid - ex/p1/15-how-far-behind refuses it in
capitals - because a divergence is not a refusal: it is two copies of the
truth, and the cluster cannot pick between them without the repair.

What that gets you is one SQL state and the knowledge that the block
works. What it costs is a cluster that needs its repair to finish before
the row is writable again, and a row that a human may have to settle if
the two writes took the same term and subterm.

So: worth doing once, on a cluster with nothing in it, and worth not
doing on anything else. classify.py's handling of 55000 - wait on a scale
of a minute, outside any request's latency budget, and tell somebody - does
not need the demonstration to be correct.

== what to compare this output with

classify.py prints the table these codes are routed by. Run both, put them
side by side, and check your own driver against the four. The two that are
most often wrong in real code are the two that are not retried at all:
55409, which is a changed premise and belongs to the caller, and 0A000,
which says the transaction's shape is wrong and will refuse every attempt
identically.
MSG
