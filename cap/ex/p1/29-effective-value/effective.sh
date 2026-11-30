#!/bin/sh
# 29-effective-value/effective.sh - one layer set is nothing to be wrong
# about, so the order must be tested with every layer disagreeing at once.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster.
#
# The surface:
#
#   "WHAT IS THIS SETTING, REALLY, AND WHO SET IT?" The effective-value call
#   returns THE VALUE IN FORCE, THE SOURCE IT CAME FROM - a default, the
#   cluster catalogue, this node's own row, a database override, or a session
#   setting - and EACH LAYER'S VALUE BESIDE IT. A companion call lists EVERY
#   SETTING WHOSE EFFECTIVE VALUE DIFFERS FROM ITS DEFAULT, with provenance.
#   This is chapter 16's distinction between a stored value and an effective
#   one, GIVEN AN INTERFACE.
#
# FINDING 1: ONE LAYER SET IS NOTHING TO BE WRONG ABOUT.
#
#   The obvious test is: set a value, read it back, check it won. That test
#   passes on an implementation whose resolution order is COMPLETELY
#   REVERSED, because with one layer populated every order gives the same
#   answer. It is not a weak test of the order; it is not a test of the
#   order at all.
#
#   Five sources are named, so the experiment is a LADDER: give all five
#   distinguishable values at once, read the effective value, then remove
#   the winner and read again, five times down to the compiled-in default.
#   Five reads test four orderings, and every read is a comparison rather
#   than a lookup.
#
#     all five set        -> must be the session setting
#     session removed     -> must be the database override
#     override removed    -> must be this node's own row
#     node row removed    -> must be the cluster catalogue
#     catalogue removed   -> must be the compiled-in default
#
#   A single step out of place shows up as exactly one wrong read, which is
#   why the ladder is better than any number of single-layer tests.
#
# FINDING 2: "EACH LAYER'S VALUE BESIDE IT" IS THE HALF THAT MAKES THE CALL
# WORTH HAVING, AND THE HALF A TEST WILL SKIP.
#
#   A call that returns only the winner answers "what is it" and not "who
#   set it", and the second is the question the surface exists for. So the
#   assertion is that the SHADOWED values are still visible AND still carry
#   their own values - not blanked, not collapsed to the winner.
#
#   A call that shows five layers all holding the effective value has
#   technically answered and is useless, and it would pass any assertion
#   written about the winner.
#
# FINDING 3: THE COMPANION CALL IS A DIFF, SO ITS FAILURE MODE IS OMISSION,
# AND OMISSION CANNOT BE SEEN IN ITS OWN OUTPUT.
#
#   "every setting whose effective value differs from its default" is a
#   filtered list. A setting that differs and is NOT listed is invisible -
#   and nothing in the list says it is short. The only check is to compute
#   the same set independently: enumerate every setting, read each one's
#   effective value and default, and compare the two sets.
#
#   That is a cross-check of a surface against itself, and it is the only
#   kind of check a filtered list admits.
#
# Phases:
#   1  the five sources, and which of them this lab can write
#   2  the ladder: all five set, then removed one at a time
#   3  the shadowed layers - are they still there, with their own values?
#   4  the companion call, cross-checked against a full enumeration
#   5  a per-node value, which is the layer most likely to surprise
#   6  the runtime letters, which are computed and never stored
#
# Environment:
#
#   NODES    every node, space separated
#   KNOB     a cluster knob with a compiled-in default, something harmless -
#            a timeout, a tick, a limit. NOT a knob that changes placement.
#
# Required, because this book names the calls and prints no signatures:
#
#   EFF_SQL    the effective-value call for one setting, with %s for the
#              name. It must return the value, the source, and each layer -
#              chapter 29 describes exactly that and names no function.
#   DIFF_SQL   the companion call: every setting differing from its default.
#   ALL_SQL    every setting with its effective value and its default, for
#              phase 4's cross-check. If the surface has no such call, the
#              cross-check cannot be done and phase 4 says so.
#
# Optional, one per layer that can be written here:
#
#   SET_CAT_SQL / SET_NODE_SQL / SET_DB_SQL   with %s for the value
#   SET_SESSION   the session setting's name, if it has one
#
#   NODES="a b c" KNOB=sql_timeout_sec EFF_SQL="..." ./effective.sh
#
# WARNING. Phase 2 writes the same knob at up to four layers and removes
# them again. An interrupted run leaves a knob set at several layers, and
# the whole point of the directory is that such a state is hard to read -
# so note the knob's name before starting.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${KNOB:?set KNOB to a harmless cluster knob}"
: "${EFF_SQL:?set EFF_SQL - this book names the call and prints no signature}"
DIFF_SQL="${DIFF_SQL:-}"
ALL_SQL="${ALL_SQL:-}"
SET_CAT_SQL="${SET_CAT_SQL:-}"
SET_NODE_SQL="${SET_NODE_SQL:-}"
SET_DB_SQL="${SET_DB_SQL:-}"
SET_SESSION="${SET_SESSION:-}"

H0="$(echo "$NODES" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

eff() {
    # shellcheck disable=SC2059
    qt "$1" "$(printf "$EFF_SQL\n" "$KNOB")"
}

setlayer() {
    _sql="$1"; _val="$2"
    [ -z "$_sql" ] && return 1
    # shellcheck disable=SC2059
    psql -X -q -h "$H0" -c "$(printf "$_sql\n" "$_val")" >/dev/null 2>&1
}

say "0. why configuration is a table at all"
cat <<'TXT'
  The chapter's six reasons are about PEOPLE rather than elegance, and the
  sixth is the one this directory depends on:

    The node returns its RUNTIME parameters IN THE SAME FORMAT AS THE
    TABLE, so one query reads the stored and the live values alike.

  "The read surface and the write surface have the same shape, which is why
  an operator can learn one thing and get two." Every phase below is one
  query shape against five different kinds of row.
TXT

say "1. the five sources, and which this lab can write"
cat <<TXT
  The resolution order, highest precedence first:

    5  a session setting
    4  a database override
    3  this node's own row
    2  the cluster catalogue
    1  the compiled-in default

  Note that chapter 16 gave FOUR layers for a TABLE's settings - the
  table's own row, the database's override, the catalogue default, the
  compiled-in default - and this chapter gives FIVE for a cluster knob. They
  are different ladders for different kinds of setting, and a test that
  assumes one list for both will mis-read one of them. ex/p1/29-table-rule/
  is the four-layer one.
TXT
echo ""
printf "  %-22s %s\n" "session" \
    "$([ -n "$SET_SESSION" ] && echo writable || echo "not configured")"
printf "  %-22s %s\n" "database override" \
    "$([ -n "$SET_DB_SQL" ] && echo writable || echo "not configured")"
printf "  %-22s %s\n" "this node's own row" \
    "$([ -n "$SET_NODE_SQL" ] && echo writable || echo "not configured")"
printf "  %-22s %s\n" "cluster catalogue" \
    "$([ -n "$SET_CAT_SQL" ] && echo writable || echo "not configured")"
printf "  %-22s %s\n" "compiled-in default" "never writable, by definition"
echo ""
_n=0
for v in "$SET_SESSION" "$SET_DB_SQL" "$SET_NODE_SQL" "$SET_CAT_SQL"; do
    [ -n "$v" ] && _n=$((_n + 1))
done
echo "  writable layers: $_n"
if [ "$_n" -lt 2 ]; then
    cat <<'TXT'

  FEWER THAN TWO WRITABLE LAYERS MEANS THERE IS NO ORDER TO TEST. Finding 1
  says it plainly: with one layer populated, every resolution order gives
  the same answer. A run from here would set one value, read it back, and
  report a pass that is not about precedence at all.

  Phases 3, 4 and 6 still work. Phase 2 does not, and the script will say so
  rather than running a ladder with one rung.
TXT
fi

say "2. the ladder"
echo "  starting state, nothing set by this script:"
eff "$H0" | sed 's/^/    /'
echo ""
if [ "$_n" -lt 2 ]; then
    echo "  skipped - see phase 1."
else
    echo "  setting every writable layer to a DISTINGUISHABLE value, so a"
    echo "  wrong answer names its own source:"
    setlayer "$SET_CAT_SQL"  2 && echo "    cluster catalogue := 2"
    setlayer "$SET_NODE_SQL" 3 && echo "    node's own row    := 3"
    setlayer "$SET_DB_SQL"   4 && echo "    database override := 4"
    [ -n "$SET_SESSION" ] && echo "    session setting   := 5 (set per read below)"
    sleep 3
    echo ""
    echo "  all set - the effective value must be the HIGHEST layer present:"
    if [ -n "$SET_SESSION" ]; then
        # shellcheck disable=SC2059
        psql -X -q -A -t -h "$H0" \
             -c "set $SET_SESSION = 5" \
             -c "$(printf "$EFF_SQL\n" "$KNOB")" 2>/dev/null | sed 's/^/    /'
    else
        eff "$H0" | sed 's/^/    /'
    fi
    echo ""
    echo "  now removing the winner, one rung at a time. Each read must drop"
    echo "  to exactly the next value, and A SINGLE STEP OUT OF PLACE SHOWS"
    echo "  UP AS EXACTLY ONE WRONG READ:"
    for _rung in "database override:$SET_DB_SQL" "node row:$SET_NODE_SQL" \
                 "catalogue:$SET_CAT_SQL"; do
        _name="${_rung%%:*}"; _sql="${_rung#*:}"
        [ -z "$_sql" ] && continue
        # a layer is removed by writing an empty value, which is the
        # question the whole directory is about - see ex/p1/29-table-rule/
        setlayer "$_sql" ""
        sleep 2
        printf "    after removing %-18s " "$_name:"
        eff "$H0" | tr '\n' ' '
        echo ""
    done
    echo ""
    cat <<'TXT'
  ONE HONEST DIFFICULTY, AND IT IS THE DIRECTORY'S OWN SUBJECT: "removing a
  layer" is written above as setting it to an empty value, and whether that
  removes the layer or sets it to zero is exactly the ambiguity
  ex/p1/29-table-rule/ is about. If a rung does not drop, check whether the
  layer was removed or merely zeroed before calling the order wrong. A
  surface that cannot distinguish them makes this ladder untestable, which
  is a finding about the surface.
TXT
fi

say "3. the shadowed layers - still there, with their own values?"
cat <<'TXT'
  "and EACH LAYER'S VALUE BESIDE IT."

  This is the half that makes the call worth having and the half a test
  skips, because the winner is the obvious thing to assert on. Three
  outcomes:

    every layer shown with its own value   correct, and debuggable
    only the winner shown                  answers "what is it" and not
                                           "who set it" - which is the
                                           question the surface exists for
    every layer shown holding the          technically an answer, useless,
      WINNER's value                       AND IT PASSES ANY ASSERTION
                                           WRITTEN ABOUT THE WINNER

  The third is the one to look for, because it is the only one that looks
  right.
TXT
echo ""
if [ "$_n" -ge 2 ]; then
    setlayer "$SET_CAT_SQL" 2 >/dev/null 2>&1
    setlayer "$SET_NODE_SQL" 3 >/dev/null 2>&1
    sleep 2
    echo "  catalogue := 2, node row := 3. The call should show BOTH:"
    eff "$H0" | sed 's/^/    /'
    echo ""
    echo "  Count the distinct values in that output. Two different numbers"
    echo "  is the pass. One number repeated is the third outcome."
fi

say "4. the companion call, cross-checked"
if [ -z "$DIFF_SQL" ]; then
    echo "  skipped - needs DIFF_SQL."
else
    echo "  settings differing from their default, as the surface lists them:"
    qt "$H0" "$DIFF_SQL" | head -20 | sed 's/^/    /'
    echo "    ... $(qt "$H0" "$DIFF_SQL" | wc -l | tr -d ' ') row(s) in total"
    echo ""
    if [ -z "$ALL_SQL" ]; then
        cat <<'TXT'
  NO CROSS-CHECK POSSIBLE - ALL_SQL is unset.

  And that is worth recording rather than passing over, because finding 3
  says a filtered list's failure mode is OMISSION and omission cannot be
  seen in the list's own output. Everything above is consistent with a list
  that is missing half the changed settings.

  The chapter says the knobs are "over a hundred names". A list of twelve
  looks plausible whether it is complete or not.
TXT
    else
        echo "  the same set, computed independently from the full enumeration:"
        qt "$H0" "$ALL_SQL" | head -20 | sed 's/^/    /'
        echo ""
        echo "  THE ASSERTION IS SET EQUALITY, in both directions:"
        echo "    in the list, not in the computed set  -> the list"
        echo "       over-reports. Harmless and worth reporting."
        echo "    in the computed set, NOT IN THE LIST  -> the list is"
        echo "       SHORT, and every setting missing from it is a change"
        echo "       nobody can see. This is the finding."
    fi
fi

say "5. a per-node value, the layer most likely to surprise"
cat <<'TXT'
  Module C holds "the cluster knobs - over a hundred names - PLUS PER-NODE
  VALUES and node-local runtime rows", and the chapter's warning about that
  table is worth repeating here because this is where it bites:

    THE SAME TABLE HOLDS ROWS THAT TRAVEL AND ROWS THAT NEVER DO. [...] A
    table that mixes cluster-wide configuration with node-local state is
    convenient and IS ALSO A TRAP FOR ANYONE WHO ASSUMES THAT EVERYTHING IN
    IT MEANS THE SAME THING EVERYWHERE.

  So the effective value of one knob can legitimately DIFFER PER NODE, and
  that is not a replication failure. The test is that each node's own answer
  names its own source:
TXT
echo ""
for h in $NODES; do
    printf "  %-14s " "$h"
    eff "$h" | tr '\n' ' '
    echo ""
done
echo ""
echo "  Differing values with source = 'this node's own row' everywhere is"
echo "  correct. Differing values all claiming source = 'cluster catalogue'"
echo "  is a real finding: the catalogue is cluster-wide, so its layer"
echo "  cannot legitimately differ between nodes."

say "6. the runtime letters, computed and never stored"
cat <<'TXT'
  "The letters that answer are NEVER STORED - they are computed per call -
  which is how the surface STAYS HONEST ABOUT LIVE STATE."

  That is a claim with a cheap and conclusive test: read a runtime answer
  twice across something that changes, and it must change. The stronger
  version is the one that catches a cache:

    read a runtime letter, change the thing it reports, read again without
    waiting. A stored copy lags; a computed answer cannot.

  And the inverse test, which is the one that would catch the opposite
  defect: a runtime letter must NOT appear in the configuration table. A
  row with a runtime letter in the stored table is a cached answer that
  will eventually be wrong, and the chapter says these are computed per
  call precisely so that cannot happen.

  The runtime letters carry, by the chapter's own list: the reconciliation
  counters of chapter 23, the alert rows, the per-node result of applying
  the analytical store's definition of chapter 28, the partition plan of
  chapter 19, the placement answer of chapter 28 with its authoritative
  flag, and the leadership move of chapter 18 - WHICH IS AN OPERATOR
  COMMAND ISSUED THROUGH THE SAME FUNCTION, not a separate administrative
  protocol.

  That last clause is the chapter's thesis in one example: the command and
  the question have the same shape.
TXT

say "cleanup"
echo "  remove whatever layers this run set for $KNOB, and confirm the"
echo "  effective value is back to what phase 2's first read reported. Note"
echo "  the knob's name in the run record - an interrupted run leaves it"
echo "  set at several layers, which is the state this directory exists to"
echo "  make readable."
echo ""
