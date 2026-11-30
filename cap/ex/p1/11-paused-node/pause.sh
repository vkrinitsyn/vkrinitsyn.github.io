#!/bin/sh
# 11-paused-node/pause.sh - yt.node = local, and what it keeps to itself.
#
# Illustrative: run against a cluster of your own. No host, key or path from
# any lab appears here - the node names come from the environment.
#
# The chapter's claim, which this exists to make concrete rather than
# reassuring:
#
#   Nothing is queued while a node is paused. Writes made on it in that
#   window went to no other node, and nothing sends them later.
#
# So a pause is for a node whose traffic has ALREADY been moved off - a
# maintenance window, a dump, a long batch - and not a way to go on writing
# locally and catch up afterwards.
#
# Usage:
#   export NODES="host-a host-b host-c"     # three or more
#   export PGDATABASE=... PGUSER=...
#   export PAUSED_NODE_UUID=...             # the uuid to restore afterwards
#   ./pause.sh

set -eu

here=$(dirname "$0")
: "${NODES:?set NODES to a space-separated list of node hosts}"
: "${PAUSED_NODE_UUID:?set PAUSED_NODE_UUID to the uuid of the first node}"

set -- $NODES
first=$1
shift
rest="$*"

say() { printf '\n== %s\n' "$*"; }
pause() { printf '%s' "press enter when done: "; read _ignored; }

on() {   # on <host> <sql-file> <phase>
  psql -X -h "$1" -v ON_ERROR_STOP=1 \
       -v who="$1" -v phase="$3" -f "$2"
}

say "PHASE 1: before. Every node writes, nothing is paused."
for n in $NODES; do
  on "$n" "$here/write-and-watch.sql" before
done

cat <<MSG

== now pause ${first}.

   On ${first}, in its include file beside postgresql.conf:

     yt.node = local

   then:  SELECT pg_reload_conf();

   A reload, not a restart. Nothing is uninstalled: the extension stays, the
   triggers stay and GO ON FIRING, and nothing is asked of the daemon or of
   the other nodes. The cluster locks fall back to PostgreSQL's own advisory
   locks and yt_nextval to the local twin's nextval(), so the SQL an
   application wrote against the cluster still runs.

   The same value works for one session - SET yt.node = 'local' - which is
   how a single connection opts out while the node stays in.

MSG
pause

say "PHASE 2: during. ${first} is paused; ${rest} are not."
for n in $NODES; do
  on "$n" "$here/write-and-watch.sql" during
done

say "what each node can see RIGHT NOW"
for n in $NODES; do
  printf '\n-- %s\n' "$n"
  psql -X -h "$n" -At -c "
    select phase || ': ' || string_agg(node, ',' order by node)
      from pulse group by phase order by phase"
done

cat <<'MSG'

Read those three blocks against each other. The expected shape:

  * the unpaused nodes have each other's 'during' rows, and NOT the paused
    node's.
  * the paused node has its OWN 'during' row and not the others'.
  * every node still has all the 'before' rows.

The paused node is not behind in the sense of catching up. It is OUTSIDE.
Its 'during' write went to no other node, and the other nodes' 'during'
writes did not reach it.

MSG

cat <<MSG
== now bring ${first} back.

   In the same include file, restore the uuid:

     yt.node = '${PAUSED_NODE_UUID}'

   then:  SELECT pg_reload_conf();

   The same reload with the uuid restored. After it the node is behind, and
   catches up the way chapter 13 describes: as a Spare, pulling its gaps,
   until the leader admits it again.

MSG
pause

say "PHASE 3: after. Give the catch-up a moment, then write everywhere."
for n in $NODES; do
  on "$n" "$here/write-and-watch.sql" after
done

say "and the comparison that is the whole point"
printf '\n%-24s %8s %8s %8s %8s\n' node total before during after
for n in $NODES; do
  psql -X -At -h "$n" -F ' ' -c "
    select count(*),
           count(*) filter (where phase = 'before'),
           count(*) filter (where phase = 'during'),
           count(*) filter (where phase = 'after')
      from pulse" | {
    read total b d a
    printf '%-24s %8s %8s %8s %8s\n' "$n" "$total" "$b" "$d" "$a"
  }
done

cat <<MSG

The two numbers to read:

  'during' on every node    - the catch-up pulled the gap, so the rows the
                              other nodes wrote while ${first} was away are
                              now on ${first} too. That is chapter 13.

  ${first}'s own 'during' row - is it on the OTHER nodes?

If it is not, the claim is confirmed and the warning is the useful half of
this example: a pause is not a queue. The row is still there, on one node,
for ever, and no amount of waiting moves it. Recovering it is a manual job
and nobody will know to do it unless they were told.

If it IS on the other nodes, something sent it later, and that contradicts
the chapter. Write down which node, which phase, and what the catch-up log
said.
MSG
