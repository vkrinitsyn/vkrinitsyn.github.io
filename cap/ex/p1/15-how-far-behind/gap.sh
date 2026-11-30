#!/bin/sh
# 15-how-far-behind/gap.sh - make a gap, measure it twice, close it.
#
# Illustrative: run against a cluster of your own. No host, key or path from
# any lab appears here - the nodes come from the environment.
#
# The chapter's claim:
#
#   Each node keeps, per term, which subterms are complete, which are
#   missing, the least and the last. That record is the node's data version.
#   "How far behind is this node?" is answered by subtracting positions, not
#   timestamps - and the honest staleness alarm is the missed count.
#
# and the caveat right after it:
#
#   What the number does not tell you is how much DATA those subterms carry.
#   One missing subterm can be a single-row update or a hundred-megabyte
#   batch, so the position bound is a bound on transactions and not on bytes,
#   and sizing a catch-up from it is guesswork.
#
# Both halves are observable, and this script observes them in one run: two
# gaps of EXACTLY the same size in subterms and wildly different size in
# bytes. If the position number alone were enough to plan a catch-up, those
# two gaps would be the same operational event. They are not.
#
# Usage:
#   export NODES="host-a host-b host-c"     # three or more
#   export PGDATABASE=... PGUSER=...
#   export PAUSED_NODE_UUID=...             # the uuid to restore afterwards
#   export CFG_TWO=...                      # from the operator tool
#   ./gap.sh

set -eu

here=$(dirname "$0")
: "${NODES:?set NODES to a space-separated list of node hosts}"
: "${PAUSED_NODE_UUID:?set PAUSED_NODE_UUID to the uuid of the first node}"
: "${CFG_TWO:?set CFG_TWO from the operator tool, never hand-written}"

set -- $NODES
first=$1
shift
rest="$*"

ROUNDS=${ROUNDS:-100}          # transactions per gap - the SAME for both
SMALL=${SMALL:-1}              # 32 bytes per transaction
LARGE=${LARGE:-8192}           # 256 KB per transaction

say()   { printf '\n== %s\n' "$*"; }
hold()  { printf '%s' "press enter when done: "; read _ignored; }

version_everywhere() {          # version_everywhere <label>
  say "DATA VERSION on every node - $1"
  for n in $NODES; do
    printf '\n-- %s\n' "$n"
    psql -X -h "$n" -v ON_ERROR_STOP=1 -f "$here/version.sql" || true
  done
}

digests() {                     # one line per node, for a quick eye check
  printf '\n%-24s %8s %14s %s\n' node rows payload digest
  for n in $NODES; do
    psql -X -At -h "$n" -F ' ' -c "
      select count(*),
             coalesce(sum(octet_length(payload)), 0),
             coalesce(md5(string_agg(origin || ':' || seq,
                                     ',' order by origin, seq)), '-')
        from gap_rows" | {
      read rows bytes dg
      printf '%-24s %8s %14s %s\n' "$n" "$rows" "$bytes" "$dg"
    }
  done
}

say "PHASE 0: the table, and where everyone starts."
psql -X -h "$first" -v ON_ERROR_STOP=1 -v two="$CFG_TWO" -f "$here/setup.sql"
version_everywhere "phase 0, empty table, nothing paused"
digests

say "PHASE 1: a little traffic from every node, nothing paused."
i=0
for n in $NODES; do
  i=$((i + 1))
  psql -X -h "$n" -v ON_ERROR_STOP=1 \
       -v origin="$n" -v phase=before -v rounds=20 -v blocks=1 \
       -v base=$((i * 100000)) -f "$here/write.sql"
done
version_everywhere "phase 1, everyone current"
digests

cat <<MSG

== now take ${first} out.

   On ${first}, in its include file beside postgresql.conf:

     yt.node = local

   then:  SELECT pg_reload_conf();

   This is ex/p1/11-paused-node's mechanism, and that example is where what
   a pause means is argued. One thing from it matters here: a paused node is
   OUTSIDE, not behind. Nothing is queued for it.

   So DO NOT WRITE ON ${first} while it is out. A write there would go to no
   other node and would never be sent later, and the gap this script is
   about would turn into the divergence chapter 23 is about - a different
   subject with a different repair.

MSG
hold

say "PHASE 2a: the SMALL gap - $ROUNDS transactions, $SMALL block each."
for n in $rest; do
  psql -X -h "$n" -v ON_ERROR_STOP=1 \
       -v origin="$n" -v phase=gap-small -v rounds="$ROUNDS" -v blocks="$SMALL" \
       -v base=200000 -f "$here/write.sql"
done

say "PHASE 2b: the LARGE gap - $ROUNDS transactions, $LARGE blocks each."
for n in $rest; do
  psql -X -h "$n" -v ON_ERROR_STOP=1 \
       -v origin="$n" -v phase=gap-large -v rounds="$ROUNDS" -v blocks="$LARGE" \
       -v base=300000 -f "$here/write.sql"
done

version_everywhere "phase 2, gap open"
digests

cat <<MSG

Read the two gap phases against each other on an unpaused node:

  select phase, count(*), pg_size_pretty(sum(octet_length(payload))::bigint)
    from gap_rows where phase like 'gap-%' group by 1 order by 1;

Each phase is the same number of transactions - $ROUNDS per writing node -
and therefore the same number of subterms. The byte columns differ by a
factor of $LARGE. A position-based answer to "how far behind is ${first}?"
cannot tell those two phases apart, and an operator deciding whether the
catch-up will take a second or an hour needs exactly that difference.

That is not a defect in the position number. Positions are the right unit
for the question they answer - which writes has this node not seen, and in
what order - and they answer it without a clock, which is why two nodes
whose clocks disagree still agree about who is behind. It is a defect in
using the position number for a question it was never about.

MSG

cat <<MSG
== now bring ${first} back.

   In the same include file, restore the uuid:

     yt.node = '${PAUSED_NODE_UUID}'

   then:  SELECT pg_reload_conf();

   After the reload it is behind rather than outside, and it catches up the
   way chapter 13 describes: as a Spare, pulling by subterm, until the leader
   admits it again. Watch it while it happens - the missing list on
   ${first} should shrink, and it should shrink in subterm order.

MSG
hold

say "PHASE 3: after the catch-up."
version_everywhere "phase 3, caught up"
digests

cat <<'MSG'

== what the last two blocks should say

  * every node's row count and payload total agree, and the digests match.
  * the node that was out reports no missing subterms in its own term.
  * the only trace left of the gap is in how long phase 2b took to drain,
    which nothing in the position record records.

If the digests DIFFER after a catch-up that has stopped making progress,
this stops being chapter 15's example and becomes chapter 23's: compare the
rows and not the positions. Chapter 1.23 is where that comparison lives, and
where the tool that emits the SQL to close it is named.

MSG
