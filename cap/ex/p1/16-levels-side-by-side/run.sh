#!/bin/sh
# 16-levels-side-by-side/run.sh - five levels, one table, one transaction.
#
# Illustrative: run against a cluster of your own. No host, key or path from
# any lab appears here - the nodes come from the environment, and every
# encoded level comes from the operator tool as a variable.
#
# The chapter's table of five levels has three columns: who commits before
# the client is answered, what the other nodes get, and what it refuses.
# This script observes the first two. The third is ex/p1/16-every-refusal.
#
#   level          commits before the answer        others get
#   none           nobody                           nothing, ever
#   nodes, 0       the origin alone                 the write, asynchronously
#   nodes, n       the origin and n others          the rest, asynchronously
#   half           a majority of followers          the rest by apply and pull
#   all            every node online at that moment -
#
# The `none` row is the one to watch, because "nothing, ever" is a claim that
# is easy to state and easy to get wrong: the trigger still fires, and the
# synchronisation is skipped anyway.
#
# Usage:
#   export NODES="host-a host-b host-c"
#   export PGDATABASE=... PGUSER=...
#   export CFG_NONE=... CFG_ZERO=... CFG_TWO=... CFG_HALF=... CFG_ALL=...
#   ./run.sh
#
# Every CFG_* value is an encoded CfgTabl from the operator tool. None of
# them is written by hand, here or anywhere else in these examples: the
# encoding is a protocol-buffer message and a hand-made one would be either
# invalid or quietly different from what it claims.

set -eu

here=$(dirname "$0")
: "${NODES:?set NODES to a space-separated list of node hosts}"
: "${CFG_NONE:?set CFG_NONE from the operator tool}"
: "${CFG_ZERO:?set CFG_ZERO from the operator tool}"
: "${CFG_TWO:?set CFG_TWO from the operator tool}"
: "${CFG_HALF:?set CFG_HALF from the operator tool}"
: "${CFG_ALL:?set CFG_ALL from the operator tool}"

A=$(echo "$NODES" | awk '{print $1}')
SETTLE=${SETTLE:-3}        # seconds to wait before asking "did it arrive?"

say() { printf '\n== %s\n' "$*"; }

where_is_it() {            # where_is_it <label>
  printf '\n  rows with level=%s, per node, %ss after the commit\n' "$1" "$SETTLE"
  printf '  %-24s %6s %s\n' node rows note
  for n in $NODES; do
    psql -X -At -h "$n" -F ' ' -c "
      select count(*),
             case when count(*) = 0 then 'absent'
                  else 'present' end
        from level_probe where level = '$1'" 2>/dev/null | {
      read rows note
      printf '  %-24s %6s %s\n' "$n" "$rows" "$note"
    } || printf '  %-24s %6s %s\n' "$n" '?' 'unreachable or no such table'
  done
}

one_level() {              # one_level <label> <encoded>
  psql -X -h "$A" -v ON_ERROR_STOP=1 \
       -v label="$1" -v lvl="$2" -f "$here/levels.sql"
  sleep "$SETTLE"
  where_is_it "$1"
}

say "levels, in order, all on the same table, from $A"

one_level none "$CFG_NONE"
cat <<'MSG'

  Expected: present on the origin, ABSENT everywhere else, and it stays
  absent. Not "absent for now" - at this level there is no later. The table
  is registered and not replicated, and the chapter is careful about why that
  is worth stating: the trigger fired. Synchronisation was skipped anyway.
MSG

one_level nodes0 "$CFG_ZERO"
cat <<'MSG'

  Expected: present everywhere after a moment. The origin committed alone and
  the peers received the write asynchronously - which is chapter 15's "strong
  on write, eventual on read", and is NOT the same thing as the row above.
  Lower SETTLE until it starts showing absent rows and you have measured this
  cluster's apply lag with a shell loop.
MSG

one_level nodes2 "$CFG_TWO"
cat <<'MSG'

  Expected: present on the origin and at least one other BEFORE the sleep -
  the count includes the origin itself, so a count of two means one other
  node acknowledged inside the commit. The rest arrive asynchronously, so by
  the time this prints they are all there. To see the difference, set
  SETTLE=0 and run it again.
MSG

one_level half "$CFG_HALF"
cat <<'MSG'

  Expected: a majority had it before the client was answered. Two details
  from the chapter that a reader will otherwise mis-predict: a Down member
  still counts in the denominator, which is what makes `half` a durability
  statement rather than a liveness one, and Spares are excluded from it,
  because a node still copying tables cannot usefully answer.
MSG

one_level all "$CFG_ALL"
cat <<'MSG'

  Expected: every node online at that moment, which is not every node
  configured. Stop one node and run this level again: it still commits, and
  the cluster is simply smaller while that node is off. The floor is a
  majority of the node set - without it, a leader cut off with a minority
  would commit to itself alone and call that `all`.
MSG

say "the timings, against the book's own price list"
cat <<'MSG'

  psql's \timing printed one figure per level above. One transaction is one
  sample, so do not read two of them against each other - but do read each
  against the order of magnitude the book measured:

    nodes=0                       2.577 ms
    nodes=half, leader local     18.257 ms
    nodes=half, leader remote    23.6   ms
    PostgreSQL sync rep, 2 std    4.410 ms

  `all` has no measured figure in this book. It is bounded below by `half` -
  every online node is at least a majority - and the chapter's own estimate
  of its shape is four remote round trips per transaction. If your `all`
  comes out near your `half`, your cluster is three nodes and a majority is
  nearly everyone; the two levels diverge as the cluster grows, which is why
  the chapter's advice is sized per table and not per cluster.

  For a real latency comparison, ex/p1/16-strongest-wins drives pgbench
  rather than reading single samples, and that is the right instrument.
MSG

say "and the configuration that is now on the table"
psql -X -h "$A" -c "
  select x.name, x.value
    from json_to_recordset(
           yt_info('a:' || current_database() || '.public.level_probe'))
         as x(name text, module text, value text)
   order by 1"

cat <<'MSG'

Left at `all`, deliberately: a script that tidied up after itself would also
remove the one thing worth looking at tomorrow. Set it back with the operator
tool when you are done, and ex/p1/16-levels-side-by-side/written-vs-effective.sql
is the file that reads it two ways and shows what the row does not say.
MSG
