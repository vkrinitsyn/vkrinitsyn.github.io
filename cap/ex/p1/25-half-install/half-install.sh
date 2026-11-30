#!/bin/sh
# 25-half-install/half-install.sh - a control plane stored in the thing it
# controls, and why the fix had to be node-local.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# The defect, which the chapter gives a full page because it is the most
# instructive of the nine:
#
#   Registering a table for replication does two things: it CREATES A TRIGGER,
#   which is local data definition, and it WRITES A CONFIGURATION ROW. Once
#   the configuration table is ITSELF registered - the normal end state -
#   that second write *is* a cluster write, and on a node that is not the
#   leader it is refused.
#
#   The refusal aborts the statement, and the rollback takes the trigger
#   creation with it. The node ends up with NEITHER, while the leader's copy
#   of the configuration says the table is registered. Every later write on
#   that node fails with a message that names neither the table nor the
#   reason. And WHICH NODES WERE AFFECTED DEPENDED ON WHICH NODE WON THE LAST
#   ELECTION.
#
# The measured consequence on a fresh six-node cluster is worth reading twice,
# because it inverts:
#
#   the bootstrap registration of the configuration table itself succeeded on
#   five nodes and failed on one - leaving that one as THE ONLY NODE WITHOUT a
#   configuration trigger, and therefore THE ONLY NODE ON WHICH THE NEXT
#   REGISTRATION COULD SUCCEED. One node in six could originate a write. The
#   other five were silently inert.
#
# And the fix, which is two mechanical changes plus one semantic one:
#
#   The fix suppresses the trigger for the configuration write and puts that
#   write in its own subtransaction, so it can never roll back the data
#   definition. It also makes registration purely node-local, and that is the
#   correct semantics rather than a convenient shortcut: creating a trigger is
#   local data definition and never replicates, so letting only the
#   configuration row travel produced the worst of both worlds - peers holding
#   a configuration row for a table with no trigger, half-registered and
#   silently so.
#
#   A CLUSTER THAT CANNOT ELECT A LEADER MUST STILL BE INSTALLABLE.
#
# What this script is built around: the dangerous state is HALF, so every
# assertion checks BOTH HALVES ON THE SAME NODE. Checking the trigger on one
# node and the configuration row on another would report health on a cluster
# in exactly the broken state - which is this chapter's own trap, "never
# verify a seed on one node and assert on another", wearing different clothes.
#
# Phases:
#   1  which node is the leader - because the defect's blast radius was an
#      election outcome, the phase has to record one
#   2  register on a NON-LEADER, and look at both halves there
#   3  the same on the leader, as the control
#   4  a write on every node, which is where the half-install was first felt
#   5  the bootstrap inversion: does every node hold a configuration trigger?
#   6  installable without a leader - described, and gated behind a variable
#
# Environment:
#
#   NODES   every node, space separated
#   TBL     the table (created and dropped)
#   SETTLE  seconds after a write, default 3
#
# Required, because this book prints no signature for the registration call:
#
#   SETUP_SQL  SQL that registers a table, with %s for the table name.
#              Chapters 11 and 16 name `yt_setup` as the call that registers
#              a table and writes its configuration row "on every node with
#              the trigger suppressed", but NO SIGNATURE IS PRINTED IN THIS
#              BOOK, so it is supplied from outside:
#                "select yt_setup('public.%s')"      -- or whatever it takes
#
#   CFG_TBL    the configuration table, default public.yt_config. Chapter 16
#              says it lives in the table's own database, so this is a local
#              name, not a cluster-wide one.
#
# Optional:
#
#   LEADER_SQL  SQL returning something that identifies the leader as seen
#               from the node it is run against. Chapter 11 names `yt_info`
#               for a node's state and chapter 12 covers terms and elections;
#               no column list is printed, so phase 1 falls back to asking
#               each node whether a cluster write is accepted, which finds
#               the leader by behaviour instead of by report. The fallback is
#               slower and it is also the more honest test - chapter 25's
#               own rule is DEMAND PROOF, NOT REPORTS.
#
#   STOP_CMD    a command that stops a node, with %s for the host. Phase 6
#               is skipped without it. It is needed because "installable
#               without a leader" cannot be tested on a healthy cluster.
#
#   NODES="a b c d e f" TBL=halfdemo SETUP_SQL="select yt_setup('public.%s')" \
#     ./half-install.sh
#
# WARNING. Phase 2 registers a table on a non-leader on purpose, which on an
# unfixed build is the defect. It creates its own table and reports what it
# leaves behind; a failed registration may leave a configuration row on the
# leader with no trigger anywhere, and that row has to be removed by hand.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name}"
: "${SETUP_SQL:?set SETUP_SQL - this book prints no signature for the registration call}"
CFG_TBL="${CFG_TBL:-public.yt_config}"
SETTLE="${SETTLE:-3}"
LEADER_SQL="${LEADER_SQL:-}"
STOP_CMD="${STOP_CMD:-}"

say() { echo ""; echo "=== $*"; }

qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

# The two halves, asked of ONE node. This is the whole point of the script and
# the reason neither question is asked on its own anywhere below.
has_trigger() {
    qt "$1" "select count(*) from pg_trigger t
                join pg_class c on c.oid = t.tgrelid
               where c.relname = '$2' and not t.tgisinternal"
}

has_cfg_row() {
    qt "$1" "select count(*) from $CFG_TBL
              where name like '%.' || '$2'"
}

# - trigger present, - config row present, and the verdict a test would record.
halves_on() {
    _t=$(has_trigger "$1" "$TBL")
    _c=$(has_cfg_row "$1" "$TBL")
    _t=${_t:-x}
    _c=${_c:-x}
    printf "    %-18s trigger=%-3s cfg_row=%-3s  " "$1" "$_t" "$_c"
    if [ "$_t" = "x" ] || [ "$_c" = "x" ]; then
        echo "UNREACHABLE"
    elif [ "$_t" -gt 0 ] && [ "$_c" -gt 0 ]; then
        echo "installed"
    elif [ "$_t" = "0" ] && [ "$_c" = "0" ]; then
        echo "not installed"
    elif [ "$_t" = "0" ]; then
        echo "HALF - config row, no trigger"
    else
        echo "HALF - trigger, no config row"
    fi
}

all_halves() {
    for h in $NODES; do halves_on "$h"; done
}

# Find the leader by behaviour: whoever accepts a cluster write is it.
leader_by_behaviour() {
    for h in $NODES; do
        _r=$(psql -X -q -A -t -h "$h" 2>&1 <<SQL
insert into $CFG_TBL (module, name, value)
     values ('C', '.probe.' || current_database(), 'probe')
on conflict (module, name) do update set value = excluded.value;
delete from $CFG_TBL where module = 'C' and name like '.probe.%';
SQL
)
        if [ -z "$_r" ]; then
            echo "$h"
            return 0
        fi
    done
    return 1
}

say "0. the estate"
echo "nodes: $NODES"
echo "configuration table: $CFG_TBL"
echo ""
echo "  The chapter's estate was six nodes, three zones, two tiers, on"
echo "  PostgreSQL 18. The five-of-six inversion in phase 5 needs six; the"
echo "  defect itself needs two - a leader and something else."

say "1. who is the leader, and on what evidence"
LEADER=""
if [ -n "$LEADER_SQL" ]; then
    echo "  as each node reports it:"
    for h in $NODES; do
        printf "    %-18s %s\n" "$h" "$(qt "$h" "$LEADER_SQL")"
    done
    echo ""
    echo "  A report. Chapter 25's second rule says to prefer proof, so the"
    echo "  behavioural probe runs as well:"
fi
LEADER=$(leader_by_behaviour) || LEADER=""
if [ -z "$LEADER" ]; then
    echo "  NO NODE ACCEPTED A CLUSTER WRITE."
    echo ""
    echo "  Either there is no leader right now, or $CFG_TBL is not itself"
    echo "  registered - and that second case matters, because the defect only"
    echo "  exists once the configuration table is registered. On a cluster"
    echo "  where it is not, phase 2 will succeed everywhere for a reason that"
    echo "  has nothing to do with the fix. Do not read a pass here as one."
    echo ""
    echo "  Phase 6 is the case where this is the expected state. Stopping."
    exit 1
fi
echo "  leader by behaviour: $LEADER"
NONLEADER=""
for h in $NODES; do
    [ "$h" = "$LEADER" ] || { NONLEADER="$h"; break; }
done
: "${NONLEADER:?NODES needs at least two hosts - the defect needs a non-leader}"
echo "  non-leader for phase 2: $NONLEADER"
echo ""
echo "  Record this. The chapter's sentence is that WHICH NODES WERE AFFECTED"
echo "  DEPENDED ON WHICH NODE WON THE LAST ELECTION, so a run of this script"
echo "  is about one election outcome and a re-run after an election is a"
echo "  different experiment."

say "2. register on a non-leader - the defect's exact conditions"
psql -X -q -h "$NONLEADER" <<SQL 2>&1 | sed 's/^/    /'
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL
echo ""
echo "  registering on $NONLEADER:"
# shellcheck disable=SC2059
psql -X -h "$NONLEADER" -c "$(printf "$SETUP_SQL\n" "$TBL")" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
echo ""
echo "  both halves, on $NONLEADER itself:"
halves_on "$NONLEADER"
echo ""
echo "  both halves, everywhere:"
all_halves
echo ""
cat <<'TXT'
  Three outcomes, and they are not degrees of the same thing:

    installed on the registering node    the fix is in. Registration is
                                         node-local, which is what chapter 16
                                         means by "on every node with the
                                         trigger suppressed".

    HALF anywhere                        the worst state, and the one the
                                         chapter calls half-install. A
                                         configuration row describing a table
                                         with no trigger is a control plane
                                         that is lying about the thing it
                                         controls.

    not installed, with a refusal above  the unfixed build. The refusal rolled
                                         the trigger back with it, so this
                                         node has neither - while the leader's
                                         copy may well say otherwise. Compare
                                         the leader's line.
TXT

say "3. the leader, as the control"
echo "  The same registration on the leader had no reason to fail even on the"
echo "  unfixed build, so it is the control that tells a broken registration"
echo "  from a leader-restricted one:"
psql -X -q -h "$LEADER" -c "drop table if exists ${TBL}_ctl" >/dev/null 2>&1
psql -X -q -h "$LEADER" -c "create table ${TBL}_ctl (id int primary key, n int)" \
    2>&1 | sed 's/^/    /'
# shellcheck disable=SC2059
psql -X -h "$LEADER" -c "$(printf "$SETUP_SQL\n" "${TBL}_ctl")" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
_t=$(has_trigger "$LEADER" "${TBL}_ctl")
_c=$(has_cfg_row "$LEADER" "${TBL}_ctl")
printf "    %-18s trigger=%-3s cfg_row=%-3s\n" "$LEADER" "${_t:-x}" "${_c:-x}"
echo ""
echo "  If phase 2 refused and this succeeded, the difference is the election"
echo "  and nothing else. That asymmetry IS the defect - not the refusal, but"
echo "  that a refusal to write configuration took local data definition down"
echo "  with it."

say "4. a write on every node - where this was first felt"
cat <<'TXT'
  The defect did not present as a failed registration. It presented later, as

    yt_complete: not connected

  on an ordinary write, NAMING NEITHER THE TABLE NOR THE REASON. That is the
  thing to reproduce, because it is what somebody's morning actually looked
  like. One insert per node, each into its own key:
TXT
echo ""
_i=0
for h in $NODES; do
    _i=$((_i + 1))
    printf "    %-18s " "$h"
    _r=$(psql -X -q -A -t -h "$h" \
         -c "insert into $TBL (id, n) values ($_i, $_i)" 2>&1)
    if [ -z "$_r" ]; then echo "accepted"; else echo "$_r" | tr '\n' ' '; echo ""; fi
done
echo ""
echo "  Read any refusal against that node's line in phase 2. A node with"
echo "  neither half refuses; a node with a configuration row and no trigger"
echo "  ACCEPTS AND DOES NOT REPLICATE, which is worse and which phase 2's"
echo "  HALF verdict is the only warning of."

say "5. the bootstrap inversion"
echo "  The configuration table registers itself, so the same defect applies"
echo "  to the bootstrap - and there it inverts. A node that FAILED to get a"
echo "  configuration trigger is the only node on which the next registration"
echo "  can succeed. Chapter's measurement: five of six succeeded, and the"
echo "  one failure became the only node able to originate a write."
echo ""
echo "  configuration trigger, per node:"
_cfg_short=$(echo "$CFG_TBL" | sed 's/.*\.//')
_with=0
_without=""
for h in $NODES; do
    _t=$(has_trigger "$h" "$_cfg_short")
    _t=${_t:-x}
    printf "    %-18s trigger on %s = %s\n" "$h" "$_cfg_short" "$_t"
    if [ "$_t" = "x" ]; then
        :
    elif [ "$_t" -gt 0 ]; then
        _with=$((_with + 1))
    else
        _without="$_without $h"
    fi
done
echo ""
if [ -n "$_without" ]; then
    echo "  NODES WITHOUT A CONFIGURATION TRIGGER:$_without"
    echo ""
    echo "  On the unfixed build those are the nodes that can still originate"
    echo "  a configuration write, and every other node is silently inert."
    echo "  That is the inversion, and it is why the count alone reads as"
    echo "  health: $_with of them look correct."
else
    echo "  All reachable nodes hold a configuration trigger, which is the"
    echo "  state after the fix - and note that the pre-fix cluster showed"
    echo "  five of six here, so this check only distinguishes the two when"
    echo "  it is run on a FRESHLY BOOTSTRAPPED cluster. On a long-lived one"
    echo "  a pass means the bootstrap worked, not that it would work again."
fi

say "6. installable without a leader"
if [ -z "$STOP_CMD" ]; then
    cat <<'TXT'
  skipped - needs STOP_CMD, because a healthy cluster cannot demonstrate it.

  What a run would do: stop enough nodes that no leader can be elected, then
  register a table on a survivor, then check BOTH HALVES on that survivor.

  The sentence the project left behind is the assertion:

    A CLUSTER THAT CANNOT ELECT A LEADER MUST STILL BE INSTALLABLE.

  Note it is not a convenience. Chapter 20 recorded that the zone and shard
  configuration modules are not leader-restricted, and this is the other side
  of that coin - the asymmetry is deliberate, and this phase is the only one
  in the directory that tests the DESIGN rather than the bug.

  It is also the phase most worth running, because it is the one a later
  change could break without breaking anything else: every phase above passes
  on a build where registration quietly started needing a leader again.
TXT
else
    echo "  stopping all but one node to make a leaderless cluster:"
    for h in $NODES; do
        [ "$h" = "$NONLEADER" ] && continue
        # shellcheck disable=SC2059
        printf "$STOP_CMD\n" "$h" | sh 2>&1 | sed 's/^/      /'
    done
    sleep "$SETTLE"
    echo "  registering on the survivor $NONLEADER, with no leader possible:"
    psql -X -q -h "$NONLEADER" -c "drop table if exists ${TBL}_nl" >/dev/null 2>&1
    psql -X -q -h "$NONLEADER" -c "create table ${TBL}_nl (id int primary key)" \
        2>&1 | sed 's/^/    /'
    # shellcheck disable=SC2059
    psql -X -h "$NONLEADER" -c "$(printf "$SETUP_SQL\n" "${TBL}_nl")" \
        2>&1 | sed 's/^/    /'
    _t=$(has_trigger "$NONLEADER" "${TBL}_nl")
    _c=$(has_cfg_row "$NONLEADER" "${TBL}_nl")
    printf "    %-18s trigger=%-3s cfg_row=%-3s\n" "$NONLEADER" "${_t:-x}" "${_c:-x}"
    echo ""
    echo "  Both halves present is the pass. Either half missing fails the"
    echo "  project's own sentence, and a refusal fails it loudest."
    echo ""
    echo "  THE STOPPED NODES ARE STILL STOPPED. Restart them by hand."
fi

say "what to clean up"
echo "  tables $TBL, ${TBL}_ctl and possibly ${TBL}_nl, on every node that"
echo "  has them, plus their rows in $CFG_TBL. A half-install leaves a"
echo "  configuration row with no table, and nothing will clean that up for"
echo "  you - which is itself a small demonstration of the subject."
echo ""
