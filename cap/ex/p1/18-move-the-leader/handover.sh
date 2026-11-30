#!/bin/sh
# 18-move-the-leader/handover.sh - one command, and the twelve seconds after
# it.
#
# Illustrative: needs a cluster of three or more nodes. Nothing here was run
# for the book. No host, key or path from anybody's cluster appears in this
# file - the nodes come from the environment.
#
# The chapter's claim, in three parts:
#
#   One call - yt_info('e:<node>') - takes a node's uuid prefix, its host
#   name or its address. Run on the target it forces an election there; run
#   anywhere else it sends a promote request to the target... It was
#   verified the way an operator would use it: issued from a third node,
#   leadership moved to the intended one, and all three nodes agreed within
#   12 seconds and stayed stable.
#
# So this script issues it from a third node, times the agreement, and then
# keeps watching - because "and stayed stable" is a separate claim from
# "agreed within 12 seconds", and the second one is the one a flapping
# cluster fails.
#
# It also checks for the state stepdown.py models: two nodes each believing
# they lead. That defect is fixed, and checking for it costs one query.
#
# Usage:
#   export NODES="node-a node-b node-c"
#   export TARGET=node-b      # who should lead when this finishes
#   export FROM=node-c        # who issues the command - NOT the target
#   export PGDATABASE=... PGUSER=...
#   ./handover.sh

set -eu

here=$(dirname "$0")
: "${NODES:?set NODES to a space-separated list of hosts}"
: "${TARGET:?set TARGET to the node that should end up leading}"
: "${FROM:?set FROM to the node that issues the command, not the target}"

if [ "$FROM" = "$TARGET" ]; then
  echo "FROM and TARGET are the same node." >&2
  echo "That is a legal use of the command - run on the target it forces an" >&2
  echo "election there - but it is the OTHER code path, and the one the" >&2
  echo "chapter's verification did not use. Set FROM to a third node." >&2
  exit 1
fi

WATCH=${WATCH:-60}          # keep watching this long after agreement
POLL=${POLL:-1}

say() { printf '\n== %s\n' "$*"; }

# One line per node: what it thinks about leadership, unparsed. See
# who-leads.sql on why nothing here greps for a field name.
leadership() {              # leadership <host>
  psql -X -At -h "$1" -F '|' -c "
    select x.name, x.value
      from json_to_recordset(yt_info('E'))
           as x(name text, module text, value text)
     where x.name ilike '%lead%'
     order by 1" 2>/dev/null || echo "unreachable"
}

say "BEFORE: every node's own account of itself"
echo "   This is who-leads.sql on every node, and it is worth reading in"
echo "   full before moving anything. Section 3 of that file is the"
echo "   eligibility question the force flag bypasses: a node that is behind"
echo "   would have refused to nominate itself, and a forced promote does"
echo "   not ask it."
for n in $NODES; do
  printf '\n   --- %s\n' "$n"
  psql -X -h "$n" -f "$here/who-leads.sql" 2>&1 | sed 's/^/   /'
done

say "the command, issued from $FROM, for $TARGET"
echo "   Run anywhere other than the target, this sends a promote request."
echo "   The request carries a force flag, which is what gets it past the"
echo "   receiver's anti-bouncing guard - and the guard is why an unforced"
echo "   request issued moments after a leadership change would be dropped."
echo "   stepdown.py part 4 is that arithmetic."
t0=$(date +%s)
psql -X -At -h "$FROM" -c "select yt_info('e:$TARGET')"

say "the settling, polled every ${POLL}s"
echo "   The chapter measured about twelve seconds to agreement. What"
echo "   follows is one line per poll per node."
agreed_at=""
elapsed=0
while [ "$elapsed" -lt 120 ]; do
  all_same=yes
  for n in $NODES; do
    line=$(leadership "$n" | tr '\n' ' ')
    printf '   %4ss  %-24s %s\n' "$elapsed" "$n" "$line"
    case "$line" in
      *"$TARGET"*) : ;;
      *) all_same=no ;;
    esac
  done
  if [ "$all_same" = yes ] && [ -z "$agreed_at" ]; then
    agreed_at=$elapsed
    printf '\n   every node names %s after %s s\n\n' "$TARGET" "$agreed_at"
    break
  fi
  sleep "$POLL"
  elapsed=$(( $(date +%s) - t0 ))
done

if [ -z "$agreed_at" ]; then
  echo ""
  echo "   NOT AGREED after ${elapsed}s. That is the result, and it is a"
  echo "   finding rather than a failure of the script: the chapter's"
  echo "   twelve seconds is one measurement on one rig, and a cluster that"
  echo "   takes longer is telling you something about itself. Read"
  echo "   who-leads.sql on each node before concluding anything."
fi

say "AFTER: the one query that is worth running every time"
echo "   Exactly one node should name itself. Two nodes naming themselves at"
echo "   the same term is the defect the handover feature uncovered - a"
echo "   confirm repointed the pointer without standing the incumbent down -"
echo "   and it is fixed. It is still the right thing to check, because it is"
echo "   the one leadership state that does not resolve itself."
for n in $NODES; do
  printf '\n   --- %s\n' "$n"
  psql -X -h "$n" -c "
    select current_setting('yt.node', true)              as this_node,
           x.name, x.value
      from json_to_recordset(yt_info('E'))
           as x(name text, module text, value text)
     where x.name ilike '%lead%' or x.name ilike '%term%'
        or x.name ilike '%role%' or x.name ilike '%state%'
     order by 2" 2>&1 | sed 's/^/   /'
done

say "and stayed stable: watching for ${WATCH}s"
echo "   A cluster that agrees and then changes its mind has not finished."
echo "   This is the second half of the chapter's claim and it is cheap to"
echo "   check: same poll, no command, nothing should move."
end=$(( $(date +%s) + WATCH ))
changes=0
baseline=$(for n in $NODES; do leadership "$n" | tr '\n' ' '; done)
while [ "$(date +%s)" -lt "$end" ]; do
  now=$(for n in $NODES; do leadership "$n" | tr '\n' ' '; done)
  if [ "$now" != "$baseline" ]; then
    changes=$(( changes + 1 ))
    printf '   change %d at %ss\n' "$changes" "$(( $(date +%s) - t0 ))"
    baseline=$now
  fi
  sleep "$POLL"
done
printf '\n   %d change(s) in %ss after agreement\n' "$changes" "$WATCH"

cat <<'MSG'

== what to take from this

The command is the cheapest lever in part 1 of this book: no restart, no
code change, no schema change, and the largest measured throughput win in
the part. The cost is entirely in what it does NOT check.

A forced promote bypasses two gates. The anti-bouncing guard is the one the
chapter names, and bypassing it is obviously right - an operator saying
"that node, now" should not be argued with by a heuristic. The candidate's
own eligibility gate is the other one, and bypassing that moves the check
to the operator. who-leads.sql section 3 is that check, and it takes a
second.

== what this script cannot tell you

It cannot confirm WHY a handover was slow or did not settle, because the
only thing it reads is each node's own account of leadership. An election
that takes longer than the chapter's twelve seconds could be a slow link, a
node that is behind and catching up, or a roster the nodes disagree about -
and who-leads.sql section 5's digest is the one of those three it can rule
out.

It also reads leadership through a field-name filter, which is a guess
about the build. Section 2 of who-leads.sql prints the payload unfiltered
for exactly that reason, and if the polling loop above never sees the
target named, that is the first thing to suspect.

== before running this on anything you care about

A handover is a real election. It costs about twelve seconds of settling on
the chapter's rig, during which writes are still served - chapter 12 is
clear that nothing is lost while an election runs, because the current
leader serves until the cluster confirms its successor - but twelve seconds
of a different performance profile is still twelve seconds. Do not issue it
in a loop to "test" it.
MSG
