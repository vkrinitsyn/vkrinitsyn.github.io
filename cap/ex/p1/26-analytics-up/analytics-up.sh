#!/bin/sh
# 26-analytics-up/analytics-up.sh - the positive assertion is the easy one,
# and a read that succeeds slowly is the thing the design rejected.
#
# Illustrative: needs three linked clusters. NOT RUN. No output is shown
# anywhere in this directory, because the authoring machine has no cluster.
#
# The case, as chapter 20 configured it and chapter 26 places it:
#
#   ANALYTICS UP. A table a lower cluster writes and an upper cluster reads.
#
# What the chapter's final run measured, which is the shape to reproduce:
#
#   an east write reached the upper cluster WITHIN NOUGHT TO FIVE SECONDS and
#   NEVER REACHED WEST
#
# THERE ARE THREE ASSERTIONS HERE AND THEY ARE NOT EQUALLY HARD.
#
#   1  the rows arrive above          easy, and a build with no boundaries at
#                                     all passes it
#   2  the rows never reach west      harder, and passes for free on any
#                                     cluster where west is simply down
#   3  a read on west does not FETCH  the real one, and the only one that
#      them                           tests the design rather than the
#                                     plumbing
#
# The third is where the chapter's argument actually lives:
#
#   not propagated means not readable. A node in a zone the table does not
#   reach never receives the rows, and NOTHING FORWARDS A READ to where they
#   live. QUERY FORWARDING AND A READ-THROUGH CACHE WERE BOTH CONSIDERED AND
#   REJECTED. That refusal is what makes a boundary cheap - A BOUNDARY THAT
#   CAN BE CROSSED ON DEMAND BY ANY READER IS NOT A BOUNDARY, IT IS A LATENCY
#   SURPRISE - and it is why REGIONS ARE NEIGHBOURS: each cluster keeps its
#   own leader, its own quorum and its own data, and the only thing that
#   crosses is what a rule names.
#
# So assertion 3 has a MEASURABLE SIGNATURE, and it is a timing one: a
# forwarded read SUCCEEDS SLOWLY. An absent read is fast and empty. A test
# that only checks the row count cannot tell "the boundary holds" from "the
# boundary is crossed on demand and nobody noticed", because both return rows
# the reader can use - one of them just takes a round trip.
#
# That is why every read below is timed.
#
# Phases:
#   1  reachability first, because assertion 2 passes for free on a dead west
#   2  the routing row, and what it says
#   3  the write on east, and the rows on east
#   4  upward: the latency, sampled, as a range
#   5  westward: absence, with the reachability from phase 1 beside it
#   6  the read that must not fetch - timed
#   7  the reverse direction, as the control
#
# Environment:
#
#   UPPER, EAST, WEST   the three clusters' nodes, space separated
#   TBL                 the table (created and dropped)
#   CFG_UP              an encoded CfgTabl for analytics-up: east holds and
#                       originates, upper receives, west neither. Chapter 16
#                       shows these as base64 protocol buffers; NO FIELD
#                       LAYOUT IS PRINTED, so it comes from the operator tool.
#   SAMPLES             upward latency samples, default 10. The chapter's
#                       figure is a RANGE of nought to five seconds, so one
#                       sample cannot reproduce it.
#   PATIENCE            seconds to wait for a row before calling it absent,
#                       default 30. It must exceed the upper end of the
#                       measured range by a margin, or phase 5's absence is
#                       impatience.
#
#   UPPER="u1 u2" EAST="e1 e2" WEST="w1 w2" TBL=analytics CFG_UP=... \
#     ./analytics-up.sh
#
# WARNING. Creates and configures one table. Phase 7 writes on the upper
# cluster to a table configured as writable from below only, which should be
# refused; if it is accepted, rows exist above that no rule placed there.

set -u

: "${UPPER:?set UPPER to the upper cluster's nodes}"
: "${EAST:?set EAST to the east cluster's nodes}"
: "${WEST:?set WEST to the west cluster's nodes}"
: "${TBL:?set TBL to the table name}"
: "${CFG_UP:?set CFG_UP - this book prints no field layout for CfgTabl}"
SAMPLES="${SAMPLES:-10}"
PATIENCE="${PATIENCE:-30}"

E0="$(echo "$EAST" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

rows_on() { qt "$1" "select count(*) from $TBL"; }
has_id()  { qt "$1" "select count(*) from $TBL where id = $2"; }

# Milliseconds, so a forwarded read is distinguishable from a local one.
# A round trip across a cluster boundary is tens of milliseconds at best; a
# local empty read is sub-millisecond.
timed_read() {
    _t0=$(date +%s%N 2>/dev/null) || _t0=""
    _r=$(qt "$1" "select count(*) from $TBL")
    _t1=$(date +%s%N 2>/dev/null) || _t1=""
    if [ -n "$_t0" ] && [ -n "$_t1" ]; then
        _ms=$(( (_t1 - _t0) / 1000000 ))
    else
        _ms="?"
    fi
    printf "    %-14s rows=%-6s %sms\n" "$1" "${_r:-x}" "$_ms"
}

say "0. the layout"
echo "  upper: $UPPER"
echo "  east:  $EAST   (writes)"
echo "  west:  $WEST   (must never receive)"
echo ""
echo "  The layout is established by ex/p1/26-three-clusters/. If the"
echo "  clusters are not as declared, every assertion below measures the"
echo "  wrong boundary and reports a pass."

say "1. reachability, before anything is called absent"
cat <<'TXT'
  Assertion 2 is "never reached west". That passes for free on a cluster
  where west is down, misconfigured, or behind a firewall - and it reads
  identically to the boundary working. So reachability is established FIRST,
  and the script stops if west cannot be read, rather than reporting the
  strongest result in the directory for the weakest reason.

  This is chapter 25's trap with the nodes swapped: never verify a seed on
  one node and assert on another.
TXT
echo ""
_dead=""
for h in $UPPER $EAST $WEST; do
    _v=$(qt "$h" "select 1")
    printf "  %-14s %s\n" "$h" "$([ "$_v" = "1" ] && echo reachable || echo UNREACHABLE)"
    [ "$_v" = "1" ] || _dead="$_dead $h"
done
if [ -n "$_dead" ]; then
    echo ""
    echo "  UNREACHABLE:$_dead"
    echo "  Stopping. An absence measured against an unreachable node is not"
    echo "  a finding about a boundary."
    exit 1
fi

say "2. the table and its routing row"
psql -X -q -h "$E0" <<SQL 2>&1 | sed 's/^/    /'
drop table if exists $TBL;
create table $TBL (id int primary key, n int, src text default current_setting('listen_addresses', true));
SQL
psql -X -q -h "$E0" -v tbl="$TBL" -v cfg="$CFG_UP" <<'SQL' 2>&1 | sed 's/^/    /'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
echo ""
echo "  the row as stored, on each cluster's first node:"
for h in "$(echo "$UPPER" | awk '{print $1}')" "$E0" "$(echo "$WEST" | awk '{print $1}')"; do
    printf "    %-14s %s\n" "$h" \
        "$(qt "$h" "select value from public.yt_config
                     where module = 'A' and name like '%.' || '$TBL'")"
done
echo ""
cat <<'TXT'
  Whether the configuration row itself crossed is worth noting and is NOT
  the subject. The chapter's first fault was that the configuration table is
  the unrouted table in this layout, and an unrouted party took in
  cross-cluster peers - so where this row appears is a fact about
  26-members-not-peers, not about analytics up.
TXT

say "3. the write, on east"
psql -X -q -h "$E0" \
     -c "insert into $TBL (id, n) select g, g from generate_series(1, 50) g" \
    2>&1 | sed 's/^/    /'
echo ""
echo "  east, immediately:"
for h in $EAST; do printf "    %-14s %s\n" "$h" "$(rows_on "$h")"; done
echo ""
echo "  Every east node holding 50 is the precondition for everything below."
echo "  A write that did not replicate within its own cluster makes the"
echo "  upward and westward results meaningless."

say "4. upward latency, as a range"
echo "  The chapter's figure is NOUGHT TO FIVE SECONDS, which is a range, so"
echo "  $SAMPLES separate rows are written and each is timed to arrival on"
echo "  each upper node. One sample would reproduce a number the chapter did"
echo "  not claim."
echo ""
_i=0
while [ "$_i" -lt "$SAMPLES" ]; do
    _i=$((_i + 1))
    _id=$((1000 + _i))
    psql -X -q -h "$E0" -c "insert into $TBL (id, n) values ($_id, $_i)" \
        >/dev/null 2>&1
    _w=0
    while [ "$_w" -lt "$PATIENCE" ]; do
        _got=1
        for h in $UPPER; do
            [ "$(has_id "$h" "$_id")" = "1" ] || _got=0
        done
        [ "$_got" = "1" ] && break
        _w=$((_w + 1))
        sleep 1
    done
    if [ "$_got" = "1" ]; then
        printf "    sample %-3d id %-5d reached all of upper in ~%ss\n" \
            "$_i" "$_id" "$_w"
    else
        printf "    sample %-3d id %-5d NOT on all of upper after %ss\n" \
            "$_i" "$_id" "$PATIENCE"
    fi
done
echo ""
echo "  Report the range, not the mean. A single sample outside nought to"
echo "  five seconds is the interesting one; an average hides it."
echo ""
echo "  rows above now:"
for h in $UPPER; do printf "    %-14s %s\n" "$h" "$(rows_on "$h")"; done

say "5. westward absence"
echo "  Waiting ${PATIENCE}s before reading, so absence is absence and not"
echo "  impatience. The wait has to exceed the upper end of phase 4's range"
echo "  by a margin - if phase 4 showed anything near ${PATIENCE}s, raise"
echo "  PATIENCE and run again."
sleep "$PATIENCE"
echo ""
for h in $WEST; do
    printf "    %-14s rows=%-6s reachable=%s\n" "$h" "$(rows_on "$h")" \
        "$(qt "$h" "select 1")"
done
echo ""
cat <<'TXT'
  Zero rows WITH reachable=1 on every west node is the pass, and the second
  column is why phase 1 exists. Zero rows on a node that cannot answer is
  not a result.

  Any rows at all on west is the strongest negative finding this directory
  can produce - a sideways crossing that no rule named. The chapter's third
  fault is adjacent: "a routed table's party took in the upper nodes it
  crossed to", which failed loudly. Rows arriving sideways would fail
  silently.
TXT

say "6. the read that must not fetch"
cat <<'TXT'
  THIS IS THE PHASE THE DIRECTORY IS FOR. Query forwarding and a read-through
  cache were considered and rejected, so a read on west must not go and get
  the rows. The distinguishing signature is TIME, not the row count:

    fast and empty      the boundary holds. Nothing was fetched.
    slow and empty      something tried. Worth investigating even on a pass.
    slow and non-empty  A BOUNDARY CROSSED ON DEMAND - the latency surprise
                        the chapter rejected by name. The reader gets usable
                        rows, so NOTHING WILL EVER REPORT THIS.

  A row-count assertion alone passes on the first case and the second, and
  calls the third a failure for the wrong reason - it would read as
  propagation rather than as forwarding.
TXT
echo ""
echo "  timed reads, west (expect sub-millisecond and empty):"
for h in $WEST; do timed_read "$h"; done
echo ""
echo "  timed reads, upper (expect local and non-empty - the control that"
echo "  says the timing method can see a difference at all):"
for h in $UPPER; do timed_read "$h"; done
echo ""
echo "  timed reads, east (the origin):"
for h in $EAST; do timed_read "$h"; done
echo ""
echo "  If west's timings are indistinguishable from upper's, the method has"
echo "  no resolution here and phase 6 settles nothing - say so rather than"
echo "  recording a pass. A local empty count and a local populated count"
echo "  are both sub-millisecond; only a ROUND TRIP shows up."

say "7. the reverse direction, as the control"
echo "  The table is configured writable from below. A write from above must"
echo "  be refused - and this is the control that tells 'the rule is applied'"
echo "  from 'the rows happen to flow that way':"
echo ""
for h in $UPPER; do
    printf "    %-14s " "$h"
    _r=$(psql -X -q -A -t -h "$h" \
         -c "insert into $TBL (id, n) values (9000, 9000)" 2>&1)
    if [ -z "$_r" ]; then echo "ACCEPTED - the origin rule is not enforced here"
    else echo "refused: $(echo "$_r" | head -1 | cut -c1-60)"; fi
done
echo ""
cat <<'TXT'
  Chapter 20's point, and the reason this is a control rather than a
  separate test: HOLDING A TABLE AND BEING ALLOWED TO ORIGINATE WRITES TO IT
  ARE TWO DIFFERENT FIELDS. The upper cluster holds these rows and may not
  write them. ex/p1/26-dictionary-down/ is the same distinction with the
  tiers swapped, and it is the case where holding-without-writing is the
  whole point rather than a control.

  Note every acceptance here, including a partial one. The chapter's own
  measurement is that "every write a cluster may not make was refused",
  across all three clusters - a refusal on two upper nodes and an acceptance
  on a third is chapter 25's leak-point rule, and worse than a uniform
  failure because it is intermittent by node.
TXT

say "cleanup"
echo "  drop table $TBL on every node that has it and remove its row from"
echo "  public.yt_config in all three clusters. Check west for a stray"
echo "  configuration row even though it holds no data - a rule that"
echo "  propagated where its rows did not is a half-install, and chapter 25"
echo "  is where that goes wrong."
echo ""
