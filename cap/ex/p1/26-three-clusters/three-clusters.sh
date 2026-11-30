#!/bin/sh
# 26-three-clusters/three-clusters.sh - the layout, and the one claim that
# makes hierarchy cheap rather than merely tidy.
#
# Illustrative: needs three linked clusters. NOT RUN. No output is shown
# anywhere in this directory, because the authoring machine has no cluster.
#
# The estate the chapter measured:
#
#   The links were tested on three linked clusters - an upper one with an east
#   and a west below it - starting at eleven nodes and growing to seventeen,
#   in thirty-nine runs over two days of October 2026, which found
#   FORTY-THREE FAULTS and took thirty-one releases to fix.
#
# This directory is the inventory for the other three in the chapter: it
# establishes who is in which cluster, who leads, and which connections exist.
# Everything in 26-analytics-up, 26-dictionary-down and 26-members-not-peers
# assumes a layout, and an assumed layout is how a test ends up measuring the
# wrong boundary.
#
# THE CLAIM WORTH TESTING, and it is the load-bearing one in the chapter:
#
#   A tier number says WHERE ROWS BELONG, and it composes [...] A tier number
#   says nothing about WHICH NODE OPENS A CONNECTION TO WHICH - and answering
#   that question with "any node to any node" makes a hierarchy cost exactly
#   what a flat mesh costs, WHILE LOOKING ORGANISED.
#
# So PLACEMENT IS TRANSITIVE AND CONNECTIVITY IS NOT, and the four dial rules
# are what keeps the second from collapsing into a flat mesh:
#
#   down      any node of the upper cluster  -> the LEADER of the lower
#                                               cluster, and optionally its
#                                               deputies
#   up        the LEADER of the lower        -> an ordinary node of the upper
#   sideways  a leader only                 -> the LEADER of a same-tier
#                                               cluster, and its deputies
#   none      - today's flat mesh, the default
#
#   DOWNWARD IS LEADER-TERMINATED. [...] the lower cluster's membership can
#   change ENTIRELY - every node replaced - without the upper cluster
#   reconfiguring anything, and THE NUMBER OF CROSS-BOUNDARY CONNECTIONS IS
#   BOUNDED BY THE NUMBER OF CLUSTERS, NOT BY THE NUMBER OF NODES.
#
#   SIDEWAYS IS LEADER-TO-LEADER ONLY, because a member dialling sideways is
#   a second, unscoped mesh wearing a hierarchy's name.
#
# That last clause is the assertion this script is built around. A violation
# does not break anything - the cluster works fine with a member dialling
# sideways - it just silently costs what flat costs. SO NOTHING WILL REPORT
# IT. It has to be counted.
#
# Phases:
#   1  the roster, from each cluster's own point of view
#   2  who leads each cluster, by behaviour
#   3  every connection, classified: member, link, or a rule violation
#   4  the bound: cross-boundary connections against clusters and nodes
#   5  what each cluster may write - the three cases of chapter 20
#   6  the degree formula, and the one number that caps throughput anyway
#
# Environment:
#
#   UPPER   the upper cluster's nodes, space separated
#   EAST    the east lower cluster's nodes
#   WEST    the west lower cluster's nodes
#
# Optional:
#
#   LEADER_SQL  SQL identifying the leader as the node it runs on sees it.
#               Without it phase 2 finds leaders by behaviour, which is
#               slower and is what chapter 25's second rule asks for.
#   LINK_SQL    SQL listing this node's cross-cluster links. The book names
#               the cross-cluster feed and the sign-in but PRINTS NO SURFACE
#               for either, so phase 3 falls back to pg_stat_activity, which
#               sees TCP clients and cannot tell a link from a psql.
#
#   UPPER="u1 u2 u3" EAST="e1 e2 e3 e4" WEST="w1 w2 w3 w4" ./three-clusters.sh
#
# This script writes one probe row per cluster in phase 2 and deletes it. It
# changes nothing else.

set -u

: "${UPPER:?set UPPER to the upper cluster's nodes}"
: "${EAST:?set EAST to the east cluster's nodes}"
: "${WEST:?set WEST to the west cluster's nodes}"
LEADER_SQL="${LEADER_SQL:-}"
LINK_SQL="${LINK_SQL:-}"

ALL="$UPPER $EAST $WEST"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

cluster_of() {
    for h in $UPPER; do [ "$h" = "$1" ] && { echo upper; return; }; done
    for h in $EAST;  do [ "$h" = "$1" ] && { echo east;  return; }; done
    for h in $WEST;  do [ "$h" = "$1" ] && { echo west;  return; }; done
    echo "OUTSIDE"
}

# A leader is whoever accepts a cluster write. Chapter 25: demand proof, not
# reports.
leader_of() {
    for h in $1; do
        _r=$(psql -X -q -A -t -h "$h" 2>&1 <<'SQL'
insert into public.yt_config (module, name, value)
     values ('C', '.probe.' || current_database(), 'probe')
on conflict (module, name) do update set value = excluded.value;
delete from public.yt_config where module = 'C' and name like '.probe.%';
SQL
)
        [ -z "$_r" ] && { echo "$h"; return 0; }
    done
    return 1
}

say "0. the estate as declared"
printf "  upper (%s): %s\n" "$(echo "$UPPER" | wc -w | tr -d ' ')" "$UPPER"
printf "  east  (%s): %s\n" "$(echo "$EAST" | wc -w | tr -d ' ')" "$EAST"
printf "  west  (%s): %s\n" "$(echo "$WEST" | wc -w | tr -d ' ')" "$WEST"
NTOTAL=$(echo "$ALL" | wc -w | tr -d ' ')
echo "  total: $NTOTAL nodes in 3 clusters"
echo ""
echo "  The chapter's estate was eleven nodes growing to seventeen. The"
echo "  shape matters more than the size for every phase but 4 and 6, which"
echo "  are about counts."

say "1. the roster, from each cluster's own point of view"
cat <<'TXT'
  The chapter's general form for the whole faults section:

    A CLUSTER BOUNDARY IS NOT A LABEL ON A ROSTER. Every loop that iterates
    peers has to be asked whether it means members, and four separate loops
    had to be asked here.

  So the roster is read per node and the cluster each entry belongs to is
  resolved from THIS script's declaration, not from the roster's own idea of
  it. A roster that lists cross-cluster peers indistinguishably from members
  is the defect, and it cannot be seen by asking the roster what it holds.
TXT
echo ""
for h in $ALL; do
    printf "  %-14s [%-5s] roster rows: %s\n" "$h" "$(cluster_of "$h")" \
        "$(qt "$h" "select count(*) from public.yt_config where module = 'N'")"
done
echo ""
echo "  Module N is the roster - a node's address and description - from"
echo "  chapter 29's letter table, which is the only place in this book that"
echo "  names the modules. If the counts are empty, this cluster keeps its"
echo "  roster elsewhere and this phase is decoration: say so in the run"
echo "  notes rather than reading the zeros as a finding."
echo ""
echo "  The leader probe above writes module C, the cluster knobs, because"
echo "  C is leader-only. IT MUST NOT USE Z OR G: chapter 29 records that"
echo "  the zone map and the shard groups are NOT leader-restricted, so a"
echo "  probe written there would be accepted on every node and would"
echo "  report that every node is the leader - while also putting a junk"
echo "  row into the rules chapters 20 and 21 enforce. That asymmetry is"
echo "  the one thing chapter 29 says an operator could be harmed by not"
echo "  knowing, and it is easy to walk into while writing a test."

say "2. who leads each cluster"
if [ -n "$LEADER_SQL" ]; then
    for h in $ALL; do
        printf "  %-14s reports: %s\n" "$h" "$(qt "$h" "$LEADER_SQL")"
    done
    echo ""
fi
LU=$(leader_of "$UPPER") || LU=""
LE=$(leader_of "$EAST")  || LE=""
LW=$(leader_of "$WEST")  || LW=""
echo "  by behaviour:"
printf "    upper leader: %s\n" "${LU:-NONE}"
printf "    east  leader: %s\n" "${LE:-NONE}"
printf "    west  leader: %s\n" "${LW:-NONE}"
if [ -z "$LU" ] || [ -z "$LE" ] || [ -z "$LW" ]; then
    echo ""
    echo "  A CLUSTER WITH NO LEADER. The dial rules are claims about another"
    echo "  cluster's present state, so with a leader missing there is no"
    echo "  present state to check them against. Phase 3 will report"
    echo "  violations that are really just a cluster mid-election."
    echo ""
    echo "  Worth noting against the chapter's own first fault: an unrouted"
    echo "  party that took in cross-cluster peers made 'the lower clusters"
    echo "  lose their leaders'. A missing leader here may be that defect"
    echo "  rather than a timing artefact - check phase 3 before deciding."
fi

say "3. every connection, classified"
if [ -n "$LINK_SQL" ]; then
    echo "  links as each node reports them:"
    for h in $ALL; do
        printf "  %-14s [%-5s]\n" "$h" "$(cluster_of "$h")"
        qt "$h" "$LINK_SQL" | sed 's/^/      /'
    done
else
    echo "  LINK_SQL unset. Falling back to pg_stat_activity, which sees"
    echo "  client addresses and CANNOT TELL A LINK FROM A PSQL - including"
    echo "  this script's own connections. Read it as a lower bound on who"
    echo "  dials whom, not as an inventory."
    echo ""
    for h in $ALL; do
        printf "  %-14s [%-5s] clients:\n" "$h" "$(cluster_of "$h")"
        qt "$h" "select distinct client_addr::text
                   from pg_stat_activity
                  where client_addr is not null" | sed 's/^/      /'
    done
fi
echo ""
cat <<'TXT'
  THE FOUR THINGS TO LOOK FOR, and only the first is a crash-level bug:

  1. A LOWER NON-LEADER DIALLED FROM ABOVE. Downward is leader-terminated,
     so an upper node holding a connection to a lower follower breaks the
     rule that makes the bound in phase 4 hold.

  2. A LOWER NON-LEADER DIALLING UP. Up is the lower LEADER's job only.

  3. A MEMBER WITH A SIDEWAYS CONNECTION - an east node connected to a west
     node, in either direction, where neither is a leader. The chapter:
     "a member dialling sideways is a second, unscoped mesh wearing a
     hierarchy's name."

  4. ANY CONNECTION TO A NODE IN NO DECLARED CLUSTER, marked OUTSIDE above.
     The chapter's last dial fault was a node retired above that stayed in
     the lower clusters' rosters, "pinged and failing every tick, because the
     roster check skipped every cross-cluster peer".

  NONE OF THESE BREAKS ANYTHING. A hierarchy with members dialling sideways
  works correctly and costs what flat costs. That is why it has to be
  counted rather than waited for - nothing will report it.
TXT

say "4. the bound, which is the chapter's actual claim"
NU=$(echo "$UPPER" | wc -w | tr -d ' ')
NE=$(echo "$EAST" | wc -w | tr -d ' ')
NW=$(echo "$WEST" | wc -w | tr -d ' ')
cat <<TXT
  The claim: the number of cross-boundary connections is bounded by the
  number of CLUSTERS, not by the number of NODES. With 3 clusters and
  $NTOTAL nodes, the two predictions are far apart:

    leader-terminated, as designed
      down: each upper node to each lower LEADER   $NU x 2 = $(( NU * 2 ))
      up:   each lower leader to one upper node    2
      sideways: east leader to west leader         1
      ---------------------------------------------------
      about $(( NU * 2 + 3 )), and it does not move when a lower cluster
      grows

    any node to any node, the thing that "looks organised"
      upper-east   $NU x $NE = $(( NU * NE ))
      upper-west   $NU x $NW = $(( NU * NW ))
      east-west    $NE x $NW = $(( NE * NW ))
      ---------------------------------------------------
      $(( NU * NE + NU * NW + NE * NW )), and every one of those grows with
      the node counts

  THE DISCRIMINATING EXPERIMENT IS NOT THE COUNT. It is to add a node to a
  lower cluster and count again: under the design the number does not
  change, and under a flat mesh it goes up by the size of the other
  clusters. A single count at one size cannot tell them apart, which is why
  the chapter's own run grew from eleven nodes to seventeen rather than
  measuring seventeen.
TXT

say "5. what each cluster may write"
cat <<'TXT'
  Chapter 20's three cases, as the chapter lists them:

    ANALYTICS UP      a table a lower cluster writes and an upper reads
    DICTIONARIES DOWN the top writes, every tier below receives - "a zone
                      holding a table it may not write"
    LOCAL             both directions refused, one zone listed: the table
                      never leaves that zone

  And the rule the whole design leans on:

    NOT PROPAGATED MEANS NOT READABLE. A node in a zone the table does not
    reach never receives the rows, and nothing forwards a read to where they
    live. Query forwarding and a read-through cache were both considered and
    REJECTED.

  Those are the next three directories, not this one:

    ex/p1/26-analytics-up/      written below, read above, never sideways
    ex/p1/26-dictionary-down/   held everywhere, writable at the top only
    ex/p1/26-members-not-peers/ the four loops that said peers

  The tables registered right now, per cluster leader:
TXT
echo ""
for h in "$LU" "$LE" "$LW"; do
    [ -z "$h" ] && continue
    printf "  %-14s [%-5s]\n" "$h" "$(cluster_of "$h")"
    qt "$h" "select name from public.yt_config where module = 'A' order by name" \
        | sed 's/^/      /'
done

say "6. the degree formula, and the thing that caps throughput anyway"
cat <<TXT
  The chapter's arithmetic, for a flat cluster of n nodes in groups of g:

    a member holds            g - 1 connections
    a relay-role node holds   (g - 1) + n/g
    worst per-node degree     g + n/g - 2, smallest when g = sqrt(n)

  At a thousand nodes on a 1.23-second tick that is the difference between
  999 connections per node, 499,500 sockets and 812,195 liveness calls a
  second - and, in groups of about 32, 31 connections, 15,972 sockets and
  25,972 calls. About thirty-one times better on each.

  NOTE WHAT CANNOT BE TESTED HERE. The tiered mesh inside one cluster -
  groups, the relay role, scoped quorum, splitting and merging groups - is
  "a settled design with no code". This script measures links BETWEEN
  clusters, which is the half that exists. A run of it says nothing about
  the half that does not, and the formula above is arithmetic rather than a
  measurement.

  AND THE SENTENCE THAT KEEPS THE CHAPTER HONEST:

    connections are the symptom. The subterm counter runs on one leader,
    behind a serialized call, and is consulted ONCE PER WRITE STATEMENT -
    2.5 ms when that leader is remote and 0.2 ms when it is local, measured.
    That counter CAPS THROUGHPUT HOWEVER THE MESH IS ARRANGED, and fixing it
    needs no topology change at all.

  So a directory that counted connections and declared the scaling problem
  measured would be measuring the symptom. The 2.5 ms against 0.2 ms is
  chapter 18's local leader, and it is worth more today than any amount of
  tiering.
TXT
echo ""
echo "  nothing to clean up - the probe rows in phase 2 delete themselves."
echo ""
