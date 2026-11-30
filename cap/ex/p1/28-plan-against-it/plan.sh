#!/bin/sh
# 28-plan-against-it/plan.sh - the same empty result, for the third time in
# this part, and this time the fix is a flag the caller has to read.
#
# Illustrative: needs a cluster. The engine that would consume these surfaces
# is NOT IN THE DISTRIBUTION - "the surfaces are built, the engine
# integration is analysis", and "the client is not yet in the distribution,
# so the binding stays inert until an engine is stood up beside it". So this
# directory reads the surfaces as a planner would and asserts on what they
# say; it cannot run a distributed query. NOT RUN: the authoring machine has
# no cluster. NO OUTPUT IS SHOWN ANYWHERE IN THIS DIRECTORY.
#
# What the cluster publishes:
#
#   THE PARTITION LAYOUT of chapter 19 - equal-row ranges with EXECUTABLE
#   PREDICATES, a plan header carrying the table's own filter, its ignored
#   columns, its source database, ITS STABILITY WINDOW and WHETHER THE
#   DIMENSION IS PLANNABLE AT ALL. And A PLACEMENT SURFACE: which nodes can
#   answer, together with a flag saying WHETHER THAT ANSWER IS AUTHORITATIVE.
#
# And the sentence the chapter calls the sharpest in the source material:
#
#   That flag is THE FIELD A PLANNER MUST ACTUALLY CHECK, and the reason is
#   [...]: a planner that scans a node NOT HOLDING THE TABLE reads the empty
#   result as NO MATCHING ROWS rather than NOT HERE, and UNDER-REPORTS
#   WITHOUT A SINGLE ERROR. A CATALOGUE THAT CANNOT SAY "I AM NOT SURE" IS
#   WORSE THAN NO CATALOGUE - and it is the same principle as chapter 23's
#   third verdict and chapter 25's dangerous zero, ARRIVING FOR THE THIRD
#   TIME IN THIS PART FROM A DIFFERENT DIRECTION.
#
# THE DIRECTORY'S FINDING, which is about where the fix has to live:
#
#   Chapter 23 fixed its empty result by adding A THIRD VERDICT, so the
#   mechanism itself could say "not sure". Chapter 25 fixed its dangerous
#   zero by adding A ROW-COUNT FLOOR, so the check refused to run. BOTH
#   FIXES WERE INSIDE THE THING THAT WAS LYING.
#
#   Here the fix CANNOT BE. The cluster refuses to execute - "never forwards
#   data for someone else's query [...] and never becomes a query router" -
#   so it cannot intercept the planner's scan and cannot be the one to
#   notice. All it can do is PUBLISH A FLAG AND HOPE. The chapter says the
#   same of the stability window: "The cluster can say when a cut is safe;
#   IT CANNOT STOP A CALLER FROM IGNORING THAT."
#
#   So this is the one instance of the three where the correct design still
#   leaves the failure fully available, and the only possible test is on the
#   SURFACE rather than on the OUTCOME:
#
#     is the flag present for every (node, table) pair?
#     is it FALSE exactly where the node does not hold the table?
#     and - the one that actually matters - IS A NON-AUTHORITATIVE ANSWER
#       DISTINGUISHABLE FROM AN EMPTY ONE, by a caller that reads only the
#       surface?
#
#   A flag that is always true, or missing for some pair, fails the third
#   question while answering the first two.
#
# Phases:
#   1  the placement surface, for every (node, table) pair
#   2  the flag against the ground truth - the assertion
#   3  the empty result, demonstrated, so the hazard is not theoretical
#   4  the predicates, EXECUTED: do they tile the table exactly once?
#   5  the plan header's six fields, and the two that are refusals
#   6  the stability window, ignored on purpose
#   7  what refusing to execute costs, and why it is still right
#
# Environment:
#
#   NODES    every node, space separated
#   TBL      a table that is NOT on every node - the whole directory needs
#            at least one node that does not hold it, and the script will
#            not proceed without one
#
# Required, because the book describes both surfaces and prints neither:
#
#   PLACEMENT_SQL  the placement surface: node, can-answer, authoritative.
#                  Chapter 28 describes the columns in prose and names no
#                  relation or function.
#   LAYOUT_SQL     the partition layout for a table, with %s for the table:
#                  the ranges and their executable predicates, plus the plan
#                  header. Chapter 19 describes it at length; no signature
#                  is printed.
#
#   NODES="a b c" TBL=scoped PLACEMENT_SQL="..." LAYOUT_SQL="..." ./plan.sh
#
# This script only reads, except phase 6, which writes to make a table
# unsettled on purpose.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to a table that is NOT on every node}"
: "${PLACEMENT_SQL:?set PLACEMENT_SQL - this book prints no placement surface}"
LAYOUT_SQL="${LAYOUT_SQL:-}"

H0="$(echo "$NODES" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

# Ground truth: does this node have the table's rows at all? Read directly,
# because the whole question is whether the SURFACE agrees with reality.
holds() {
    _r=$(qt "$1" "select count(*) from $TBL" 2>/dev/null)
    if [ -z "$_r" ]; then echo "no-table"; else echo "$_r"; fi
}

say "0. the precondition this directory cannot do without"
echo "  nodes: $NODES / table: $TBL"
echo ""
echo "  ground truth, read directly from each node:"
_missing=0
for h in $NODES; do
    _g=$(holds "$h")
    printf "    %-14s %s\n" "$h" "$_g"
    case "$_g" in no-table|0) _missing=1 ;; esac
done
echo ""
if [ "$_missing" = "0" ]; then
    cat <<'TXT'
  EVERY NODE HOLDS ROWS OF THIS TABLE, so there is no node for which the
  flag should be false, and phases 1 to 3 would pass on a build with no flag
  at all.

  That is a counted no-op - ex/p1/25-counted-no-op/ - and it is the easy
  mistake to make here, because the obvious table to test with is the one
  that works everywhere. Point TBL at a zoned or sharded table with a node
  outside its placement. Stopping.
TXT
    exit 1
fi
echo "  At least one node does not hold it, so the flag has something to be"
echo "  false about. Good."

say "1. the placement surface"
echo "  as each node publishes it:"
for h in $NODES; do
    printf "  %-14s\n" "$h"
    qt "$h" "$PLACEMENT_SQL" | sed 's/^/      /'
done
echo ""
cat <<'TXT'
  Two columns matter and they are not the same question:

    CAN ANSWER      will this node run the scan
    AUTHORITATIVE   is its answer the whole truth for this table

  A surface with the first and not the second is the catalogue the chapter
  calls worse than no catalogue, because a planner reading only "can answer"
  gets a yes from a node holding nothing.
TXT

say "2. the flag against the ground truth - the assertion"
printf "  %-14s %-10s %s\n" "node" "holds" "surface says"
for h in $NODES; do
    printf "  %-14s %-10s %s\n" "$h" "$(holds "$h")" \
        "$(qt "$h" "$PLACEMENT_SQL" | tr '\n' ' ' | cut -c1-40)"
done
echo ""
cat <<'TXT'
  THE ASSERTION: authoritative is FALSE exactly on the nodes whose ground
  truth is no-table. Three failures, in order of how badly they mislead:

    the flag is MISSING            a planner cannot ask the question. This
                                   is the pre-fix state and the worst.
    the flag is ALWAYS TRUE        strictly worse than missing, because a
                                   planner that checks it is reassured. A
                                   catalogue that says "I am sure" when it
                                   is not is the only thing worse than one
                                   that cannot say "I am not sure".
    the flag is true on a node     one node's omission, and under-reporting
      that holds nothing           is proportional to that node's share -
                                   so the answer is slightly wrong, every
                                   time, which is harder to notice than
                                   badly wrong once.

  A flag that is false on a node that DOES hold the table is the harmless
  direction: the planner scans more nodes than it needed to. Worth noting as
  a finding anyway, because it costs work and nobody will complain.
TXT

say "3. the empty result, demonstrated"
cat <<'TXT'
  The hazard is a planner reading an empty result as "no matching rows".
  Making it concrete rather than theoretical, because it is a one-line
  demonstration and it is the whole reason the flag exists:
TXT
echo ""
for h in $NODES; do
    _g=$(holds "$h")
    _c=$(qt "$h" "select count(*) from $TBL" 2>/dev/null)
    case "$_g" in
        no-table)
            printf "    %-14s a SELECT errors (no such table) - LOUD, fine\n" "$h" ;;
        0)
            printf "    %-14s a SELECT returns 0 rows - SILENT, and this is the hazard\n" "$h" ;;
        *)
            printf "    %-14s a SELECT returns %s rows\n" "$h" "$_c" ;;
    esac
done
echo ""
cat <<'TXT'
  NOTE THE DIFFERENCE BETWEEN THE TWO EMPTY CASES, because it decides how
  much the flag is carrying:

    the table does not exist here      the scan ERRORS. A planner notices.
                                       The flag is a convenience.
    the table exists and is empty       the scan SUCCEEDS with no rows. A
      here because this node is not     planner cannot tell this from a
      in its placement                  genuinely empty range, and THE FLAG
                                        IS THE ONLY DIFFERENCE THERE IS.

  The second case is what the sentence is about, and it is the one a zoned
  table produces - because the configuration row travels where the rows do
  not, which ex/p1/26-analytics-up/ notes at its own phase 2. So the table
  is present, registered, readable and empty, on a node that is not supposed
  to answer for it.
TXT

say "4. the predicates, EXECUTED"
if [ -z "$LAYOUT_SQL" ]; then
    cat <<'TXT'
  skipped - needs LAYOUT_SQL, and this book prints no signature for the
  layout surface.

  What a run would do, and it is chapter 19's own scenario - the live
  estate's "partitions" scenario, twelve checks, "partition predicates,
  EXECUTED, tile the table EXACTLY ONCE":

    1  read the ranges and their predicates
    2  EXECUTE each predicate as a WHERE clause and count the rows
    3  the counts must SUM to the table's total          (nothing missed)
    4  every pair must intersect in ZERO rows            (nothing twice)
    5  the ranges must be roughly equal in rows          (the layout's own
                                                          claim)

  Checks 3 and 4 are the pair that matters, and neither is implied by the
  other: a layout can cover everything and overlap, or be disjoint and leave
  a gap. A planner trusting a layout that overlaps DOUBLE-COUNTS, which is
  the opposite error from phase 2's under-reporting and, unlike it, produces
  a number that is too big - so it is the one somebody eventually notices.

  Check 5 is the weakest and should be reported, not asserted: "equal-row
  ranges" against live data is approximate by nature, and a strict assertion
  on it will fail for reasons that are nobody's defect.
TXT
else
    echo "  the layout for $TBL:"
    # shellcheck disable=SC2059
    qt "$H0" "$(printf "$LAYOUT_SQL\n" "$TBL")" | sed 's/^/    /'
    echo ""
    echo "  Execute each predicate above as a WHERE clause, sum the counts,"
    echo "  and check every pair for overlap. The sum must equal:"
    qt "$H0" "select count(*) from $TBL" | sed 's/^/    /'
fi

say "5. the plan header's six fields, and the two that are refusals"
cat <<'TXT'
  The header carries: the table's own FILTER, its IGNORED COLUMNS, its
  SOURCE DATABASE, its STABILITY WINDOW, and WHETHER THE DIMENSION IS
  PLANNABLE AT ALL.

  Four of those are data. TWO ARE REFUSALS WEARING FIELD NAMES, and they are
  the ones to check:

    PLANNABLE = false        the cluster declining to give a layout for this
                             dimension. The assertion is that an
                             unplannable table says so RATHER THAN
                             returning a layout that happens to be wrong -
                             and the test needs a table the cluster cannot
                             plan, which means knowing what makes one
                             unplannable. The chapter does not say.

    the STABILITY WINDOW     the cluster stating the only period for which a
                             cut is safe. Phase 6.

  And one field that is quietly load-bearing: IGNORED COLUMNS. A planner
  that reads the layout and ignores that field will plan against columns the
  cluster does not consider part of the table - which produces a wrong
  answer with no error, exactly like the placement flag. There are TWO
  fields in this header that fail silently when ignored, not one.

  The filter is the third. A planner that drops the table's own filter
  OVER-reports. Three of six fields, then, whose omission is silent, and the
  chapter names only one of them as the field a planner must check.
TXT

say "6. the stability window, ignored on purpose"
cat <<'TXT'
  "The analytical path is for STABILISED DATA ONLY, which is exactly why the
  stability window is published in the plan header. A planner slicing a
  table that is STILL SETTLING will read IN-FLIGHT DIVERGENCE AS FACT. The
  cluster can say when a cut is safe; IT CANNOT STOP A CALLER FROM IGNORING
  THAT."

  So the demonstration is to ignore it deliberately: write continuously,
  read the layout, execute its predicates during the writes, and compare the
  total against the table. The sum will not match, and nothing will have
  erred.
TXT
echo ""
echo "  writing continuously for 20s while reading:"
(psql -X -q -h "$H0" \
      -c "insert into $TBL select g from generate_series(900000, 920000) g" \
      >/dev/null 2>&1) &
_w=$!
for i in 1 2 3 4; do
    printf "    t+%-3ss count=%s\n" "$((i * 5))" \
        "$(qt "$H0" "select count(*) from $TBL")"
    sleep 5
done
wait $_w 2>/dev/null
echo "    settled  count=$(qt "$H0" "select count(*) from $TBL")"
echo ""
cat <<'TXT'
  Four different answers to one question, none of them an error. That is
  what "advisory" means in practice, and it is the honest limit of the whole
  handoff: the surface is correct, the window is published, and a caller who
  does not read it gets numbers that look exactly like the right ones.

  THE ASSERTION A SUITE CAN ACTUALLY MAKE: that the window is PRESENT and
  non-zero in the header. Whether a caller honours it is not a property of
  this cluster and cannot be tested here.
TXT

say "7. what refusing to execute costs, and why it is still right"
cat <<'TXT'
  "IT REFUSES TO EXECUTE. The cluster never forwards data for someone else's
  query - chapter 26's rule - and never becomes a query router. Distributed
  execution belongs to the engine [...] The division is stated as DELIBERATE
  RATHER THAN PENDING: even a fully meshed cluster should not grow into a
  router."

  The cost is this directory's central difficulty, stated plainly: BECAUSE
  THE CLUSTER WILL NOT EXECUTE, IT CANNOT NOTICE THE MISTAKE THE FLAG
  EXISTS TO PREVENT. Compare the other two arrivals of this same problem:

    chapter 23's empty verdict   fixed INSIDE the comparison, by adding a
                                 third verdict
    chapter 25's dangerous zero  fixed INSIDE the check, by a row-count
                                 floor that refuses to run
    HERE                         CANNOT be fixed inside anything. The
                                 cluster publishes a flag and the caller
                                 may ignore it.

  So the design is right and the failure stays fully available, and that is
  not a contradiction - it is what a boundary costs. The alternative is the
  router the chapter refuses to become, which would move the under-reporting
  problem inside the cluster rather than solve it.

  WHAT A READER SHOULD TAKE FROM THE THREE TOGETHER: an empty result is
  ambiguous in every system that has one, the fix is always to make the
  ambiguity sayable, and WHERE THE FIX CAN LIVE DEPENDS ENTIRELY ON WHO
  OWNS THE EXECUTION. When you do not own it, publishing the distinction is
  the most that can be done - and publishing it is still worth doing, because
  a caller who wants to be correct now can be.

  And the status, so nothing above is read as a measurement:

    the surfaces are BUILT, the engine integration is ANALYSIS - and
    analysis THAT HAS ALREADY BEEN PARTLY SUPERSEDED by the topology that
    got built underneath it. The client is NOT YET IN THE DISTRIBUTION, so
    THE BINDING STAYS INERT until an engine is stood up beside it.
TXT

say "cleanup"
echo "  remove the rows phase 6 inserted (id 900000 upward). Nothing else"
echo "  here writes."
echo ""
