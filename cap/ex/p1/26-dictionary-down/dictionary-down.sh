#!/bin/sh
# 26-dictionary-down/dictionary-down.sh - "every member" is the hard word, and
# a delete that does not cross is worse than an insert that does not.
#
# Illustrative: needs three linked clusters. NOT RUN. No output is shown
# anywhere in this directory, because the authoring machine has no cluster.
#
# The case:
#
#   DICTIONARIES DOWN. A table the top writes and every tier below receives
#   as an update - the "writable by the top only" case, WHICH IS A ZONE
#   HOLDING A TABLE IT MAY NOT WRITE.
#
# What the chapter's final run measured:
#
#   a top write reached EVERY MEMBER of both lower clusters by the
#   cross-cluster feed a second later [...] and EVERY WRITE A CLUSTER MAY NOT
#   MAKE WAS REFUSED.
#
# TWO FINDINGS, AND THE FIRST IS ABOUT A SINGLE WORD.
#
# 1. "EVERY MEMBER" IS TWO HOPS, AND A SAMPLE SEES ONE.
#
#    Downward is leader-terminated: an upper node dials the lower cluster's
#    LEADER, never an arbitrary member. So a row going from the top to a west
#    follower crosses twice -
#
#      hop 1  upper node -> west leader, by the cross-cluster feed
#      hop 2  west leader -> west followers, by ordinary in-cluster
#             replication
#
#    A test that reads one node per lower cluster will pick the leader often
#    enough to look fine, and it confirms hop 1 only. The failure it cannot
#    see is LEADER-ONLY ARRIVAL, where the feed works perfectly and the rows
#    stop at the node that received them.
#
#    That failure is not hypothetical in this chapter. The sign-in fault is
#    the same shape: a new leader "signed in through the upper LEADER, which
#    ADMITTED IT THERE AND NOWHERE ELSE". A mechanism that reaches the one
#    node it spoke to and no others is this estate's characteristic bug.
#
#    So every check below enumerates EVERY NODE, and the leader is marked so
#    a leader-only pattern is visible at a glance rather than inferable.
#
# 2. A DELETE THAT DOES NOT CROSS IS WORSE THAN AN INSERT THAT DOES NOT.
#
#    The chapter says the lower tiers "receive as an update", and a
#    dictionary is read constantly and changed occasionally. The three
#    changes are not equally safe to lose:
#
#      a lost INSERT   the lower cluster has no entry. A lookup misses, which
#                      is visible to whoever looked.
#      a lost UPDATE   the lower cluster has the OLD value and serves it with
#                      confidence. Silent, and wrong.
#      a lost DELETE   the lower cluster serves an entry that no longer
#                      exists anywhere above. Silent, wrong, AND UNFINDABLE
#                      BY COMPARING AGAINST THE TOP - because the row is not
#                      there to compare with.
#
#    An insert-only test passes on a build where neither of the other two
#    crosses, so all three are exercised separately.
#
# AND THE PRECONDITION THAT IS EASY TO SKIP. "A zone holding a table it may
# not write" is TWO facts, and a refusal on a node that does not hold the
# table proves nothing about the rule - it is just a node without the table.
# So holding is checked before the refusal is read, which is the same
# four-state structure as ex/p1/25-half-install/ about a different pair.
#
# Phases:
#   1  leaders, marked, because a leader-only pattern is the failure
#   2  the table at the top, and its rule
#   3  the insert, enumerated to every node
#   4  the update - the chapter's own word
#   5  the delete - the dangerous one
#   6  the refusal, at every node, with holding proved first
#   7  what a sampling test would have reported
#
# Environment:
#
#   UPPER, EAST, WEST   the three clusters' nodes, space separated
#   TBL                 the table (created and dropped)
#   CFG_DOWN            an encoded CfgTabl: upper originates, east and west
#                       hold and may not originate. No field layout is
#                       printed in this book.
#   PATIENCE            seconds to wait for a change to cross, default 15.
#                       The chapter's figure is "a second later", so 15 is
#                       generous on purpose - an absence has to be absence.
#
#   UPPER="u1 u2" EAST="e1 e2" WEST="w1 w2" TBL=dict CFG_DOWN=... \
#     ./dictionary-down.sh
#
# WARNING. Creates and configures one table and writes to it from the top.
# Phase 6 attempts writes on every lower node, which must be refused; any
# acceptance leaves a row below that no rule placed there.

set -u

: "${UPPER:?set UPPER to the upper cluster's nodes}"
: "${EAST:?set EAST to the east cluster's nodes}"
: "${WEST:?set WEST to the west cluster's nodes}"
: "${TBL:?set TBL to the table name}"
: "${CFG_DOWN:?set CFG_DOWN - this book prints no field layout for CfgTabl}"
PATIENCE="${PATIENCE:-15}"

U0="$(echo "$UPPER" | awk '{print $1}')"
BELOW="$EAST $WEST"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

LE=""; LW=""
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

mark() {
    case "$1" in
        "$LE"|"$LW") echo "LEADER" ;;
        *) echo "      " ;;
    esac
}

# Enumerate every node below, marking leaders, and print one value per node.
# The marking is the whole point: leader-only arrival is the failure mode a
# sample cannot see.
enumerate() {
    _label="$1"; _sql="$2"
    echo "  $_label"
    for h in $BELOW; do
        printf "    %-14s %s %s\n" "$h" "$(mark "$h")" "$(qt "$h" "$_sql")"
    done
}

say "0. the layout, and the two hops"
echo "  upper: $UPPER   (writes)"
echo "  east:  $EAST"
echo "  west:  $WEST"
echo ""
echo "  Downward is leader-terminated, so a row reaching a follower below"
echo "  has crossed twice: the feed to that cluster's leader, then ordinary"
echo "  in-cluster replication onward. Every phase enumerates every node"
echo "  because only the second hop's failure is invisible."

say "1. leaders, marked"
LE=$(leader_of "$EAST") || LE=""
LW=$(leader_of "$WEST") || LW=""
echo "  east leader: ${LE:-NONE}"
echo "  west leader: ${LW:-NONE}"
if [ -z "$LE" ] || [ -z "$LW" ]; then
    echo ""
    echo "  A lower cluster with no leader has nowhere for the feed to"
    echo "  terminate, so nothing below will receive anything and every"
    echo "  phase would report a uniform absence. That is a different"
    echo "  finding from the one this directory is about. Stopping."
    exit 1
fi

say "2. the table at the top, and its rule"
psql -X -q -h "$U0" <<SQL 2>&1 | sed 's/^/    /'
drop table if exists $TBL;
create table $TBL (code text primary key, label text);
SQL
psql -X -q -h "$U0" -v tbl="$TBL" -v cfg="$CFG_DOWN" <<'SQL' 2>&1 | sed 's/^/    /'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
sleep "$PATIENCE"
enumerate "the rule, as each node below holds it:" \
    "select coalesce(max(value), '-') from public.yt_config
      where module = 'A' and name like '%.' || '$TBL'"
echo ""
echo "  A node below with no rule will not hold the table either, and its"
echo "  refusal in phase 6 would be a missing table rather than an enforced"
echo "  rule. Note any dash here before reading phase 6."

say "3. the insert, enumerated"
psql -X -q -h "$U0" <<SQL 2>&1 | sed 's/^/    /'
insert into $TBL (code, label) values
  ('AA', 'alpha'), ('BB', 'beta'), ('CC', 'gamma'), ('DD', 'delta');
SQL
sleep "$PATIENCE"
enumerate "rows per node (expect 4 everywhere):" "select count(*) from $TBL"
echo ""
echo "  4 on the leaders and fewer elsewhere is LEADER-ONLY ARRIVAL: the"
echo "  feed worked and the second hop did not. 4 everywhere is the pass for"
echo "  the easiest of the three changes."

say "4. the update - the chapter's own word"
echo "  \"every tier below receives as an update\". Changing one label at the"
echo "  top:"
psql -X -q -h "$U0" -c "update $TBL set label = 'ALPHA-v2' where code = 'AA'" \
    2>&1 | sed 's/^/    /'
sleep "$PATIENCE"
enumerate "label for AA (expect ALPHA-v2 everywhere):" \
    "select coalesce(max(label), '-') from $TBL where code = 'AA'"
echo ""
cat <<'TXT'
  A node still holding 'alpha' has the OLD VALUE and will serve it with
  complete confidence. The row count in phase 3 was 4 there and is still 4,
  so a count-based check passes on exactly this failure. This is why the
  phase reads the value and not the count.
TXT

say "5. the delete - the dangerous one"
psql -X -q -h "$U0" -c "delete from $TBL where code = 'DD'" \
    2>&1 | sed 's/^/    /'
sleep "$PATIENCE"
enumerate "rows per node (expect 3 everywhere):" "select count(*) from $TBL"
enumerate "DD present? (expect 0 everywhere):" \
    "select count(*) from $TBL where code = 'DD'"
echo ""
cat <<'TXT'
  A node still holding DD serves an entry that no longer exists anywhere
  above - and here is why it is the worst of the three:

    IT CANNOT BE FOUND BY COMPARING AGAINST THE TOP. A comparison walks the
    top's rows and checks each one below. DD is not in the top's rows, so
    nothing walks it, and the stale row below is never visited.

  A digest comparison would catch it, which is chapter 23's argument for a
  frame comparison over a position. A row-by-row check driven from the
  authoritative side would not. Note which kind of check a suite is using
  before trusting it on deletes.
TXT

say "6. the refusal, at every node, with holding proved first"
cat <<'TXT'
  "A zone holding a table it may not write" is TWO facts, so both are read
  on the same node and the pair is what is recorded. A refusal on a node
  that does not hold the table says nothing about the rule.

    holds + refused    correct. The dictionaries-down case.
    holds + ACCEPTED   the origin rule is not enforced at this node.
    absent + refused   proves nothing. There is no table to write to.
    absent + accepted  the worst: a node that creates its own copy.
TXT
echo ""
for h in $BELOW; do
    _n=$(qt "$h" "select count(*) from $TBL")
    _r=$(psql -X -q -A -t -h "$h" \
         -c "insert into $TBL (code, label) values ('ZZ', 'local')" 2>&1)
    if [ -z "$_n" ]; then _hold="absent"; else _hold="holds($_n)"; fi
    if [ -z "$_r" ]; then
        printf "    %-14s %s %-10s ACCEPTED\n" "$h" "$(mark "$h")" "$_hold"
    else
        printf "    %-14s %s %-10s refused: %s\n" "$h" "$(mark "$h")" "$_hold" \
            "$(echo "$_r" | head -1 | cut -c1-45)"
    fi
done
echo ""
echo "  Any ZZ that was accepted is now a row below that no rule placed"
echo "  there. Remove it, and check whether it travelled - a local write"
echo "  that replicated sideways or upward is a second finding."
echo ""
echo "  ZZ, per node:"
for h in $UPPER $BELOW; do
    printf "    %-14s %s\n" "$h" "$(qt "$h" "select count(*) from $TBL where code = 'ZZ'")"
done

say "7. what a sampling test would have reported"
cat <<TXT
  The same run, had it read one node per lower cluster - the leaders, as a
  sampling test usually does because a leader is the node whose address is
  known:

    phase 3  ${LE} and ${LW} only
    phase 4  ${LE} and ${LW} only
    phase 5  ${LE} and ${LW} only
    phase 6  ${LE} and ${LW} only

  Every one of those confirms hop 1 and says nothing about hop 2. On a build
  where the feed is perfect and in-cluster replication of a received row is
  broken, a sampling test reports FOUR PASSES and the followers below hold
  nothing.

  The chapter's figure is "every member of both lower clusters", and the word
  is load-bearing: a cluster of four where one node has the dictionary is not
  a cluster with the dictionary. Count the nodes in the pass, not the
  clusters.
TXT

say "cleanup"
echo "  drop table $TBL on every node that has it, remove its row from"
echo "  public.yt_config in all three clusters, and remove any ZZ row phase"
echo "  6 managed to insert."
echo ""
