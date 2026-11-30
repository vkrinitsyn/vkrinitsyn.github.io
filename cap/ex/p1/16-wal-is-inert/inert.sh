#!/bin/sh
# 16-wal-is-inert/inert.sh - time the field that does nothing.
#
# Illustrative: run against a cluster of your own. No host, key or path from
# any lab appears here - the node comes from the environment and both
# encoded configurations come from the operator tool.
#
# bound.py makes the arithmetic case: a push to the peers costs at least one
# hop, a hop was measured at 1.46 ms, and the configuration labelled
# `nodes=0, wal=half` measured 2.577 ms - which is 1.46 ms BELOW the floor
# for the work its label describes. That is an argument from published
# numbers and it needs no cluster.
#
# This is the experiment that argument predicts the outcome of. Two
# configurations differing in nothing but `wal`, the same workload, and the
# difference between them. bound.py's part 3 says the effect being looked
# for is 57% of the baseline and a fraction of a second of pgbench settles
# it, so a null result here is worth something.
#
# Then the part the timing cannot reach: what the peers hold. Under `none`
# they hold nothing, which is documented. What `wal` was supposed to add is
# not a row but a log entry, invisible from SQL on any node - which is
# precisely why an unwired field could sit there without anybody noticing.
#
# Usage:
#   export NODES="host-a host-b host-c"
#   export PGDATABASE=... PGUSER=...
#   export CFG_NONE=...            # cluster_commit none, wal unset
#   export CFG_NONE_WAL_HALF=...   # cluster_commit none, wal half
#   ./inert.sh

set -eu

here=$(dirname "$0")
: "${NODES:?set NODES to a space-separated list of node hosts}"
: "${CFG_NONE:?set CFG_NONE from the operator tool - none, wal unset}"
: "${CFG_NONE_WAL_HALF:?set CFG_NONE_WAL_HALF from the operator tool}"

A=$(echo "$NODES" | awk '{print $1}')
T=${T:-30}

say() { printf '\n== %s\n' "$*"; }

set_cfg() {              # set_cfg <encoded>
  psql -X -h "$A" -q -v ON_ERROR_STOP=1 -v lvl="$1" -c "
    insert into public.yt_config (module, name, value)
         values ('A', '.' || current_database() || '.public.wal_probe',
                 :'lvl')
    on conflict (module, name) do update set value = excluded.value"
}

bench() {
  pgbench -h "$A" -n -c 1 -T "$T" -f "$here/tx.sql" 2>&1 | awk '
    /^latency average/  { lat = $(NF-1) }
    /^tps =/            { tps = $3 }
    /number of transactions actually processed/ { n = $NF }
    END                 { printf "%s %s %s\n", lat, tps, n }'
}

say "setup on $A"
psql -X -h "$A" -v ON_ERROR_STOP=1 \
     -v none_wal_half="$CFG_NONE_WAL_HALF" -f "$here/stored-and-displayed.sql"

say "two configurations, ${T}s each, c=1, differing in nothing but wal"
printf '\n  %-34s %10s %10s %12s\n' configuration 'ms/tx' 'tps' 'transactions'

set_cfg "$CFG_NONE"
sleep 2
bench | {
  read lat tps n
  printf '  %-34s %10s %10s %12s\n' 'none, wal unset' "$lat" "$tps" "$n"
  echo "$lat" > /tmp/.inert_a.$$
}

set_cfg "$CFG_NONE_WAL_HALF"
sleep 2
bench | {
  read lat tps n
  printf '  %-34s %10s %10s %12s\n' 'none, wal = half' "$lat" "$tps" "$n"
  echo "$lat" > /tmp/.inert_b.$$
}

a=$(cat "/tmp/.inert_a.$$" 2>/dev/null || echo 0)
b=$(cat "/tmp/.inert_b.$$" 2>/dev/null || echo 0)
rm -f "/tmp/.inert_a.$$" "/tmp/.inert_b.$$"

printf '\n'
awk -v a="$a" -v b="$b" -v hop=1.46 -v wire=0.76 'BEGIN {
  d = b - a
  printf "  difference                        %10.3f ms\n", d
  printf "  as a share of one hop (1.46 ms)   %10.1f%%\n", d / hop * 100
  printf "  as a share of the wire (0.76 ms)  %10.1f%%\n", d / wire * 100
  printf "\n"
  if (d < hop * 0.25)
    printf "  --> no round trip happened. The field did nothing measurable.\n"
  else if (d < hop * 0.75)
    printf "  --> ambiguous. Raise T and run it again before concluding.\n"
  else
    printf "  --> SOMETHING COST A HOP. See the note below - this would be\n      news.\n"
}'

say "and what the peers hold"
printf '\n  %-24s %8s\n' node rows
for n in $NODES; do
  psql -X -At -h "$n" -c "select count(*) from wal_probe" 2>/dev/null | {
    read rows
    printf '  %-24s %8s\n' "$n" "$rows"
  } || printf '  %-24s %8s\n' "$n" '?'
done

cat <<'MSG'

== how to read it

The origin has rows and every other node has zero. That is `none` behaving
exactly as documented: the table is registered and not replicated, and the
zero is not "not yet" - ex/p1/16-levels-side-by-side is where that
distinction is made with a knob.

What `wal=half` promised to add is not a row. It is a log entry on the
peers, written ahead of the commit, so that a crash leaves them able to
replay rather than empty. Nothing in SQL can see that log on any node, which
is exactly how a field stays unwired without anybody noticing - and why the
timing is the instrument here. A push that happened would have cost a hop.

== if the difference IS about a hop

That would be a finding, and the first thing to do with it is not to publish
it. Three things look identical to this script:

  * the field is wired after all, on this build.
  * the two encoded configurations differ in something else as well. Read
    them back field by field - stored-and-displayed.sql prints the resolved
    view, and comparing the two is five seconds of work.
  * the two pgbench runs were not comparable. A checkpoint, a background
    reconcile pass, or another tenant on the machine moves a figure by more
    than a hop. Run them again, alternating, three times each.

The third is the likeliest, which is why the verdict above has an
AMBIGUOUS band rather than a threshold.

== what this directory does not establish

That the field does nothing AT ALL. It establishes that no network round
trip happens, which is a different and smaller claim - bound.py's part 3 is
explicit about where the bound stops being useful. The direct evidence for
"nothing at all" is the counter the project's own measurements read: zero
pushes, in every configuration. That is a better instrument than this one
and it is not available from SQL.
MSG
