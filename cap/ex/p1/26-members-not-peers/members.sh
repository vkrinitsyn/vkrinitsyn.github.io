#!/bin/sh
# 26-members-not-peers/members.sh - the buffer defect has a threshold, so a
# small lab reports a pass; and the row distribution names which mechanism
# crossed.
#
# Illustrative: needs three linked clusters with enough peers to cross a
# fixed buffer. NOT RUN. No output is shown anywhere in this directory,
# because the authoring machine has no cluster.
#
# Four of the chapter's forty-three faults are one mistake, and the chapter
# calls it the most instructive thing in the chapter:
#
#   A MECHANISM THAT ENUMERATED *PEERS* WHEN IT MEANT *MEMBERS*.
#
# The four, verbatim in substance:
#
#   1  AN UNROUTED TABLE DREW ITS PARTY FROM EVERY PEER, cross-cluster links
#      included. In this layout the unrouted table is THE CONFIGURATION TABLE
#      ITSELF, so a lower leader's party took in real nodes of the other
#      clusters, every runtime configuration write failed, and THE LOWER
#      CLUSTERS LOST THEIR LEADERS. Chapter 19's "unconfigured collapses to
#      flat" is exactly right inside one cluster and EXACTLY WRONG ACROSS A
#      BOUNDARY.
#
#   2  THE CATCH-UP PULL CROSSED BOUNDARIES. A node that found itself behind
#      pulled the missing subterms of its term from every peer in its roster,
#      links included - and ANOTHER CLUSTER'S TERM N IS A DIFFERENT TERM N,
#      so whatever came back was applied as this cluster's. FIVE UPPER ROWS
#      APPEARED ON THE WEST LEADER; FOUR ON EACH LOWER COPY. The pulls and
#      broadcasts now go to members only, and a member additionally REFUSES a
#      commit, an apply, an election or a pull that arrives FROM a link.
#
#   3  A ROUTED TABLE'S PARTY TOOK IN THE UPPER NODES IT CROSSED TO, which
#      are links of the lower cluster and not its members, so every write to
#      the shared table failed with "no response from any nodes".
#
#   4  A BROADCAST TO MORE THAN TEN PEERS NEVER RETURNED. The reply channel
#      had ten slots and every send was joined before any reply was read -
#      and a lower cluster's liveness sweep reaches TWELVE peers with its
#      links included. A FIXED-SIZE BUFFER IS A NODE-COUNT ASSUMPTION IN
#      DISGUISE.
#
#   The general form: A CLUSTER BOUNDARY IS NOT A LABEL ON A ROSTER. Every
#   loop that iterates peers has to be asked whether it means members, and
#   FOUR SEPARATE LOOPS had to be asked here - which is chapter 25's rule
#   about leak points, wearing a different costume.
#
# TWO FINDINGS THIS SCRIPT IS BUILT AROUND.
#
# A. FAULT 4 HAS A THRESHOLD, SO A SMALL LAB REPORTS A PASS. Ten slots,
#    twelve peers. Below eleven peers the broadcast returns and the defect is
#    invisible - not absent, invisible. The chapter's own sentence inverts
#    neatly onto the test: a fixed-size buffer is a node-count assumption in
#    disguise, AND SO IS A LAB TOO SMALL TO CROSS IT. So phase 2 computes
#    members + links per cluster and REFUSES TO RUN PHASE 3 below the
#    threshold rather than passing.
#
# B. THE ROW DISTRIBUTION NAMES WHICH MECHANISM CROSSED. The chapter's own
#    numbers are the clue: five upper rows on the west leader, FOUR on each
#    lower copy. That asymmetry is not noise -
#
#      a PULL that crossed      lands on the node that pulled, then
#                               replicates onward imperfectly. The leader
#                               holds MORE than the followers.
#      a FEED that crossed      arrives through the designed path and
#                               replicates normally. Every node holds the
#                               SAME count.
#      a PARTY that crossed     nothing arrives; writes FAIL instead. Faults
#                               1 and 3 are both failures, not arrivals.
#
#    So counting foreign rows per node, rather than per cluster, says which
#    of the four faults is in front of you. A per-cluster count cannot.
#
# Phases:
#   1  the census: members, links, and peers as each node counts them
#   2  the threshold gate for fault 4
#   3  the liveness sweep, timed - fault 4, if the lab is big enough
#   4  the unrouted table's party - fault 1
#   5  the routed table's party - fault 3
#   6  foreign rows per node, and the asymmetry - fault 2
#   7  the four refusals, described and not run
#
# Environment:
#
#   UPPER, EAST, WEST   the three clusters' nodes, space separated
#   TBL                 a routed table for phase 5 (created and dropped)
#   CFG_ROUTED          an encoded CfgTabl for a table shared across the
#                       boundary - fault 3's conditions. No field layout is
#                       printed in this book.
#
# Optional but close to essential:
#
#   PEER_SQL    SQL listing this node's peers as the node itself enumerates
#               them, one per row, ideally with whether each is a member or
#               a link. Without it phase 1 counts from this script's own
#               declaration, which is the OPPOSITE of what the defect is
#               about - the defect is that the NODE's enumeration includes
#               links, and a script's own arithmetic cannot see that.
#   SWEEP_SQL   SQL that triggers a liveness sweep or broadcast and returns
#               when it completes. Phase 3 is skipped without it.
#   TIMEOUT     seconds to wait for the sweep, default 30. The defect is
#               that it NEVER RETURNS, so a timeout is the observation.
#
#   UPPER="u1 u2 u3" EAST="e1 e2 e3 e4" WEST="w1 w2 w3 w4" \
#     TBL=shared CFG_ROUTED=... ./members.sh
#
# WARNING. Phase 5 configures a table to cross a boundary, which on an
# unfixed build makes every write to it fail. Phase 3 may hang a node's
# liveness sweep; that is the defect and it may need the node restarted.

set -u

: "${UPPER:?set UPPER to the upper cluster's nodes}"
: "${EAST:?set EAST to the east cluster's nodes}"
: "${WEST:?set WEST to the west cluster's nodes}"
: "${TBL:?set TBL to a routed table name}"
: "${CFG_ROUTED:?set CFG_ROUTED - this book prints no field layout for CfgTabl}"
PEER_SQL="${PEER_SQL:-}"
SWEEP_SQL="${SWEEP_SQL:-}"
TIMEOUT="${TIMEOUT:-30}"
SLOTS=10          # the chapter's reply channel

E0="$(echo "$EAST" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

NU=$(echo "$UPPER" | wc -w | tr -d ' ')
NE=$(echo "$EAST" | wc -w | tr -d ' ')
NW=$(echo "$WEST" | wc -w | tr -d ' ')

say "0. the mistake, stated once"
cat <<'TXT'
  Four faults, one mistake: a mechanism that enumerated PEERS when it meant
  MEMBERS. The four loops were an unrouted party, a catch-up pull, a routed
  party, and a broadcast's reply buffer.

  Nothing in this directory tests a boundary. It tests four enumerations,
  and that difference is the chapter's general form:

    A CLUSTER BOUNDARY IS NOT A LABEL ON A ROSTER.
TXT

say "1. the census"
if [ -z "$PEER_SQL" ]; then
    cat <<'TXT'
  PEER_SQL unset, and this is the one missing variable that changes what the
  directory is worth.

  The defect is that A NODE'S OWN ENUMERATION includes links. Counting from
  this script's declaration of who is in which cluster computes the number
  the node SHOULD have reached, which is the opposite question. Every count
  below is therefore arithmetic, not observation, and phase 2's gate is
  advisory rather than measured.
TXT
    echo ""
    for h in $UPPER $EAST $WEST; do
        case " $UPPER " in *" $h "*) _m=$((NU - 1)); _l=2 ;; *)
            case " $EAST " in *" $h "*) _m=$((NE - 1)); _l=$NU ;; *)
                _m=$((NW - 1)); _l=$NU ;; esac ;;
        esac
        printf "  %-14s members=%-3s links(upper bound)=%-3s peers<=%s\n" \
            "$h" "$_m" "$_l" "$((_m + _l))"
    done
    echo ""
    echo "  The link column is an upper bound: under the dial rules only a"
    echo "  lower LEADER dials up and only upper nodes dial down to it, so a"
    echo "  follower below should hold no links at all. A follower that holds"
    echo "  any is ex/p1/26-three-clusters/ phase 3's business."
else
    for h in $UPPER $EAST $WEST; do
        printf "  %-14s\n" "$h"
        qt "$h" "$PEER_SQL" | sed 's/^/      /'
        printf "      peers as this node counts them: %s\n" \
            "$(qt "$h" "$PEER_SQL" | wc -l | tr -d ' ')"
    done
    echo ""
    echo "  THIS is the number the four defective loops iterated. Read it"
    echo "  against the member count, not against the cluster size."
fi

say "2. the threshold gate for fault 4"
cat <<TXT
  The reply channel had $SLOTS slots, and a lower cluster's liveness sweep
  reached twelve peers with its links included. So the defect appears only
  above $SLOTS peers, and below that it is INVISIBLE RATHER THAN ABSENT.

  peers needed to cross the buffer: $((SLOTS + 1))

  per cluster, by arithmetic (members + the links the dial rules permit):
    upper  $((NU - 1)) members + 2 lower leaders        = $((NU + 1))
    east   $((NE - 1)) members + $NU upper (leader only) = $((NE - 1 + NU))
    west   $((NW - 1)) members + $NU upper (leader only) = $((NW - 1 + NU))
TXT
_big=0
for _c in "$((NU + 1))" "$((NE - 1 + NU))" "$((NW - 1 + NU))"; do
    [ "$_c" -gt "$SLOTS" ] && _big=1
done
echo ""
if [ "$_big" = "1" ]; then
    echo "  At least one cluster can exceed $SLOTS peers. Phase 3 can see the"
    echo "  defect if it is present."
else
    echo "  NO CLUSTER REACHES $((SLOTS + 1)) PEERS. Phase 3 will be skipped."
    echo ""
    echo "  This is not a pass and must not be recorded as one. The chapter's"
    echo "  own sentence turns around onto the lab: A FIXED-SIZE BUFFER IS A"
    echo "  NODE-COUNT ASSUMPTION IN DISGUISE, and so is a lab too small to"
    echo "  cross it. Grow a cluster past $SLOTS peers - counting links - or"
    echo "  record fault 4 as untested."
    echo ""
    echo "  The same shape as ex/p1/23-split-vote-blocked/, which refuses"
    echo "  fewer than six nodes rather than pretending a 2-2 on four is the"
    echo "  same experiment."
fi

say "3. the liveness sweep, timed"
if [ "$_big" = "0" ]; then
    echo "  skipped - the lab is below the threshold. See phase 2."
elif [ -z "$SWEEP_SQL" ]; then
    cat <<TXT
  skipped - needs SWEEP_SQL. This book describes liveness as "one ping to
  every peer, every tick" and names no call that triggers a sweep.

  What a run would do: trigger a sweep on the node with the most peers and
  wait at most ${TIMEOUT}s. The defect is that it NEVER RETURNS, so the
  observation is a TIMEOUT, not an error - and that is the hard part to test,
  because a timeout is also what a slow lab produces. The discriminator is
  the threshold: a sweep that returns at $SLOTS peers and hangs at
  $((SLOTS + 1)) is the buffer. One that is slow at both is a slow lab.

  Which means fault 4 needs TWO runs at two sizes to be settled at all. One
  run at one size cannot distinguish a fixed buffer from a slow network.
TXT
else
    for h in $E0 "$(echo "$WEST" | awk '{print $1}')"; do
        printf "  %-14s " "$h"
        _t0=$(date +%s)
        if timeout "$TIMEOUT" psql -X -q -A -t -h "$h" -c "$SWEEP_SQL" \
                >/dev/null 2>&1; then
            echo "returned in $(( $(date +%s) - _t0 ))s"
        else
            echo "DID NOT RETURN within ${TIMEOUT}s - fault 4's signature"
        fi
    done
    echo ""
    echo "  A non-return is only the buffer if a smaller sweep returns. Run"
    echo "  again with a cluster below $((SLOTS + 1)) peers to confirm."
fi

say "4. the unrouted table's party - fault 1"
cat <<'TXT'
  The unrouted table in this layout is the CONFIGURATION TABLE ITSELF, which
  is what made this fault catastrophic rather than annoying: every runtime
  configuration write failed, and the lower clusters lost their leaders.

  So the test is a configuration write on each lower cluster's leader, and
  the finding is whether it is accepted. An unrouted party that includes
  links cannot be satisfied, because the links are not members and will not
  answer as members.
TXT
echo ""
for _cl in "$EAST" "$WEST"; do
    for h in $_cl; do
        printf "  %-14s " "$h"
        _r=$(psql -X -q -A -t -h "$h" 2>&1 <<'SQL'
insert into public.yt_config (module, name, value)
     values ('C', '.probe.' || current_database(), 'probe')
on conflict (module, name) do update set value = excluded.value;
delete from public.yt_config where module = 'C' and name like '.probe.%';
SQL
)
        if [ -z "$_r" ]; then echo "configuration write ACCEPTED (leader)"
        else echo "$(echo "$_r" | head -1 | cut -c1-55)"; fi
    done
done
echo ""
cat <<'TXT'
  At least one node per lower cluster must accept. NONE accepting is fault
  1's exact presentation - and note it reads as "this cluster has no
  leader", which is why the chapter describes the consequence that way.

  And the sentence worth keeping, because it is about rule SCOPE rather than
  rule logic:

    Chapter 19's "unconfigured collapses to flat" is EXACTLY RIGHT inside
    one cluster and EXACTLY WRONG across a boundary.

  Nothing was wrong with collapsing to flat. What was wrong was the set it
  collapsed to.
TXT

say "5. the routed table's party - fault 3"
echo "  A table shared across the boundary, so its party has reason to"
echo "  include the upper nodes it crosses to - which are LINKS of the lower"
echo "  cluster, not its members."
echo ""
psql -X -q -h "$E0" <<SQL 2>&1 | sed 's/^/    /'
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL
psql -X -q -h "$E0" -v tbl="$TBL" -v cfg="$CFG_ROUTED" <<'SQL' 2>&1 | sed 's/^/    /'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
sleep 5
echo ""
echo "  writes, one per east node:"
_i=0
for h in $EAST; do
    _i=$((_i + 1))
    printf "    %-14s " "$h"
    _r=$(psql -X -q -A -t -h "$h" \
         -c "insert into $TBL (id, n) values ($_i, $_i)" 2>&1)
    if [ -z "$_r" ]; then echo "accepted"
    else echo "$(echo "$_r" | head -1 | cut -c1-55)"; fi
done
echo ""
cat <<'TXT'
  The chapter's signature for this one is a specific message:

    every write to the shared table failed with "NO RESPONSE FROM ANY NODES"

  which is worth distinguishing from a refusal. A refusal is a rule being
  applied. "No response from any nodes" is a party that could not be
  satisfied because it was drawn from the wrong set - and the two read
  nothing alike, which makes this the most self-describing of the four.
TXT

say "6. foreign rows per node - fault 2, and the asymmetry"
cat <<'TXT'
  Another cluster's term N is a different term N, so a pull that crossed a
  boundary applied upper rows as this cluster's. The chapter's numbers:

    FIVE upper rows appeared on the WEST LEADER; FOUR on each lower copy.

  That asymmetry is the diagnostic, and it is why this phase counts PER NODE
  rather than per cluster:

    leader holds MORE than its followers   a PULL crossed. It landed where
                                           it was pulled to, then replicated
                                           onward imperfectly.
    every node holds the SAME              a FEED crossed. It came through
                                           the designed path.
    nothing arrived, writes FAILED         faults 1 or 3. Those present as
                                           failures, never as arrivals.

  A per-cluster count collapses the first two into "rows crossed" and loses
  which mechanism did it.
TXT
echo ""
echo "  rows in the configuration table per node, by module - the surface"
echo "  the chapter's five-and-four were counted in:"
for h in $UPPER $EAST $WEST; do
    printf "    %-14s %s\n" "$h" \
        "$(qt "$h" "select string_agg(module || '=' || c, ' ' order by module)
                      from (select module, count(*) c from public.yt_config
                             group by module) s")"
done
echo ""
echo "  Compare the two lower clusters' nodes against each other. A row that"
echo "  only one node below holds is the asymmetry. A row every node below"
echo "  holds and no node above holds is a different thing again and worth"
echo "  its own look."

say "7. the four refusals, described and not run"
cat <<'TXT'
  The fix for fault 2 has two halves, and only the first is testable from
  outside:

    the pulls and broadcasts now go to MEMBERS ONLY     - phases 3 to 6
    a member additionally REFUSES a commit, an apply,   - not testable here
    an election or a pull that arrives FROM a link

  FOUR VERBS, FOUR SEPARATE ASSERTIONS. A build that refuses a pull and
  accepts an apply satisfies any test that checks one of them, and the
  second half exists precisely because the first half can be got wrong
  again by a later change - it is defence in depth, so testing only the
  outer layer is testing the wrong one.

  Exercising it needs a process that connects to a member AS A LINK and
  then attempts each of the four. That is a harness with a protocol
  implementation in it, not a shell script and not SQL. It is the single
  biggest gap in this directory and it should be recorded as untested
  rather than inferred from phase 6's row counts - absence of foreign rows
  is consistent with the refusals working AND with nothing having tried.

  The one thing phase 6 does settle: if foreign rows ARE present, at least
  one of the four refusals is not in force.
TXT

say "cleanup"
echo "  drop table $TBL and remove its configuration row. If phase 3 hung a"
echo "  sweep, the node may need restarting - and if phase 4 found no leader"
echo "  below, that is fault 1 and the cluster needs attention before"
echo "  anything else in this chapter is run."
echo ""
