#!/bin/sh
# 29-written-not-applied/inert.sh - the fourth arrival of one problem in this
# part, and the first where the fix is a list of what was ignored.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster.
#
# The mechanism, which the chapter gives its own sentence:
#
#   a lint pass reports rows that are misplaced or will never be loaded.
#
#   That last one deserves its own sentence, because it is THE COUNTERPART
#   OF CHAPTER 25'S LESSON ABOUT SILENT NOTHING: a row IN THE WRONG MODULE,
#   or IN A DATABASE NOBODY LOADS CONFIGURATION FROM, is WRITTEN AND NEVER
#   APPLIED. THE CLUSTER LISTS SUCH ROWS IN ITS OWN ANSWER SURFACE and the
#   tool reports them, rather than leaving an operator with A SETTING THAT
#   IS PRESENT AND INERT.
#
# THE FINDING: THIS IS THE SAME PROBLEM FOUR TIMES, AND THE FOUR FIXES LIVE
# IN FOUR DIFFERENT PLACES.
#
#   chapter 23   a comparison that returned "no divergence" when it had not
#                looked. Fixed by A THIRD VERDICT - inside the mechanism.
#
#   chapter 25   a digest comparison of two empty tables. Fixed by A
#                ROW-COUNT FLOOR that refuses to run - inside the check.
#
#   chapter 28   a planner scanning a node that does not hold the table,
#                reading empty as "no rows". Fixed by AN AUTHORITATIVE FLAG
#                - published, and the caller may ignore it, because the
#                cluster refuses to execute and so cannot intervene.
#
#   chapter 29   a configuration row that is present and inert. Fixed by A
#                LIST OF WHAT WAS IGNORED - the system enumerating its own
#                unread input.
#
#   Read as a progression, the fourth form is the one most systems could
#   adopt tomorrow. It needs no change to the mechanism, no new verdict, no
#   cooperation from the caller, and no knowledge of what the input was
#   meant to do. It only needs the reader to keep what it skipped.
#
#     ENUMERATE WHAT YOU IGNORED.
#
#   And it is strictly more informative than the alternatives, because a
#   verdict or a flag says "this answer is unsure" while a list says
#   "THESE SPECIFIC THINGS had no effect" - which is actionable without
#   further diagnosis.
#
# SECOND FINDING: A LIST'S COMPLETENESS CAN ONLY BE TESTED BY PLANTING.
#
#   The list exists to catch rows nobody knew were inert. A row that is
#   inert AND MISSING FROM THE LIST is exactly the defect the list was built
#   to prevent, and nothing in the list's own output says it is short - the
#   same structure as ex/p1/29-effective-value/ phase 4's companion call.
#
#   So the only test is to plant each kind of inert row and check all of
#   them come back. Four kinds, below, and they are not equally easy to
#   detect: an unknown module letter is a lexical check, while a row in a
#   database nobody loads from requires knowing which databases are loaded -
#   module U - and that is a different question entirely.
#
# THIRD FINDING: NOT EVERY SURPRISING ROW IS AN INERT ONE, AND THE
# DIFFERENCE MATTERS MORE THAN THE LIST.
#
#   A row in module Z written on a NON-LEADER is applied and travels,
#   because chapter 29 records that Z and G are NOT leader-restricted. It
#   is not inert; it is the opposite - it worked, from a node an operator
#   may not have expected could do that. A lint that listed it would be
#   wrong, and a lint that stays silent about it is right and still leaves
#   the operator surprised.
#
#   So the list cannot be the only thing an operator reads. Phase 5 is the
#   check that has no list behind it.
#
# Phases:
#   1  the list, as the cluster publishes it
#   2  plant four kinds of inert row
#   3  the list again - all four, or the list is short
#   4  the one that is hardest: a database nobody loads from
#   5  the opposite case: applied, and from a node you did not expect
#   6  the four arrivals, side by side
#
# Environment:
#
#   NODES    every node, space separated
#
# Required, because the chapter names the surface and prints no call:
#
#   INERT_SQL   the cluster's own list of rows that are misplaced or will
#               never be loaded. This is the whole directory; without it
#               phases 1 and 3 cannot run and the planting in phase 2 is
#               just litter.
#
# Optional:
#
#   LINT_CMD    the operator tool's lint pass, which the chapter says
#               reports the same rows. Running both and comparing is worth
#               more than either, because the tool is "a client of the same
#               surfaces" and a disagreement between them is a finding
#               about that claim.
#   DBS_SQL     module U - which databases are replicated - for phase 4.
#   OTHER_DB    a database that is NOT in module U, for phase 4.
#
#   NODES="a b c" INERT_SQL="..." LINT_CMD="yt lint" ./inert.sh
#
# WARNING. Phase 2 writes four deliberately wrong configuration rows. They
# are removed at the end. An interrupted run leaves rows that are, by
# construction, inert - which is harmless and is also exactly the state the
# list exists to report, so the list should find them.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${INERT_SQL:?set INERT_SQL - the cluster's own list is the whole directory}"
LINT_CMD="${LINT_CMD:-}"
DBS_SQL="${DBS_SQL:-}"
OTHER_DB="${OTHER_DB:-}"

H0="$(echo "$NODES" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

plant() {
    psql -X -q -h "$1" -v m="$2" -v n="$3" -v v="$4" <<'SQL' 2>&1 | sed 's/^/      /'
insert into public.yt_config (module, name, value)
     values (:'m', :'n', :'v')
on conflict (module, name) do update set value = excluded.value;
SQL
}

unplant() {
    psql -X -q -h "$H0" \
         -c "delete from public.yt_config where name like '.inertdemo%'" \
        >/dev/null 2>&1
}

say "0. the module letters, which are the vocabulary for everything below"
cat <<'TXT'
  Chapter 29's letter table is the only place in this book that names them:

    S  server facts and the operator's typed command   never travels
    C  the cluster knobs, per-node values, runtime     leader-only
    N  the roster                                      leader-only
    K  key material, named by other rows               leader-only
    Z  the zone map                                    NOT leader-only
    G  shard groups                                    NOT leader-only
    A  the per-table rule, encoded                     leader-only
    J  a pending join                                  never travels
    B  an object store, one row per setting            leader-only
    M  what the schema tool may do                     leader-only
    U  which databases are replicated                  leader-only
    F  small maps by prefix: feed, tracing, repair     leader-only

  A letter not in that list is a row nothing reads. That is the simplest
  kind of inert row and the only one detectable without any other
  knowledge.
TXT

say "1. the list, as the cluster publishes it"
echo "  rows the cluster says are misplaced or will never be loaded:"
qt "$H0" "$INERT_SQL" | sed 's/^/    /'
_n0=$(qt "$H0" "$INERT_SQL" | wc -l | tr -d ' ')
echo "    ($_n0 row(s))"
echo ""
if [ -n "$LINT_CMD" ]; then
    echo "  and the tool's lint pass, which should report the same:"
    printf "%s\n" "$LINT_CMD" | sh 2>&1 | head -20 | sed 's/^/    /'
    echo ""
    echo "  THE COMPARISON IS THE POINT. The chapter says 'the command-line"
    echo "  tool is NOT A SECOND CONTROL PLANE [...] it reads the same"
    echo "  answers'. A row the cluster lists and the tool does not - or the"
    echo "  reverse - is a finding about that claim, not about the row."
else
    echo "  LINT_CMD unset. Worth setting: the chapter's claim is that the"
    echo "  tool is a client of the same surfaces, and running both is the"
    echo "  only way to check it."
fi

say "2. plant four kinds of inert row"
cat <<'TXT'
  Four kinds, in increasing order of how much knowledge is needed to detect
  them - and that ordering is itself the finding about the list:
TXT
echo ""
echo "  (a) an unknown module letter - a lexical check, needs nothing:"
plant "$H0" "Q" ".inertdemo.unknown-letter" "1"
echo ""
echo "  (b) a known letter, wrong KIND of row for it - needs the schema of"
echo "      each module. A cluster knob's name under module N, the roster:"
plant "$H0" "N" ".inertdemo.sql_timeout_sec" "99"
echo ""
echo "  (c) a name no module member has - needs the name list. The chapter"
echo "      says the knobs are 'over a hundred names', so a typo is the"
echo "      commonest real instance of this:"
plant "$H0" "C" ".inertdemo.sql_timeuot_sec" "99"
echo ""
echo "  (d) a row in a database nobody loads configuration from - phase 4,"
echo "      because it needs module U and another database."
echo ""
cat <<'TXT'
  NOTE WHAT (c) IS. It is a typo in a setting name, and it is the one an
  operator will actually produce - not once, but routinely, because there
  are over a hundred names and they are typed. Of the four, (c) is the
  cheapest for a human to create and needs the most knowledge to detect.

  A list that catches (a) and not (c) catches the kind of mistake nobody
  makes and misses the kind everybody makes.
TXT

say "3. the list again - all four, or the list is short"
sleep 5
echo "  the cluster's list now:"
qt "$H0" "$INERT_SQL" | sed 's/^/    /'
_n1=$(qt "$H0" "$INERT_SQL" | wc -l | tr -d ' ')
echo "    ($_n1 row(s), was $_n0)"
echo ""
echo "  and specifically, the three planted so far:"
for _k in "unknown-letter" "sql_timeout_sec" "sql_timeuot_sec"; do
    printf "    %-22s " "$_k"
    if qt "$H0" "$INERT_SQL" | grep -q "$_k"; then echo "LISTED"
    else echo "NOT LISTED"; fi
done
echo ""
cat <<'TXT'
  EACH "NOT LISTED" IS A FINDING, and it is the defect the list exists to
  prevent rather than a gap in the list's coverage - because the list's
  entire purpose is to catch rows nobody knew were inert. Nothing in its
  output says it is short.

  That is the same structure as ex/p1/29-effective-value/ phase 4's
  companion call, and it generalises: A FILTERED LIST CAN ONLY BE TESTED BY
  PLANTING. There is no way to audit one from its own output.

  And if all three are listed, the planting was worth it for a second
  reason: it establishes that the list can be trusted when it is EMPTY,
  which is the state it will be in on a healthy cluster and the state in
  which it is indistinguishable from a list that does not work.
TXT

say "4. the hardest kind: a database nobody loads from"
if [ -z "$DBS_SQL" ] || [ -z "$OTHER_DB" ]; then
    cat <<'TXT'
  skipped - needs DBS_SQL (module U) and OTHER_DB.

  What a run would do: write a perfectly correct configuration row, in a
  perfectly correct module, with a perfectly correct name - IN A DATABASE
  THAT IS NOT IN MODULE U. Nothing is wrong with the row. It is simply
  somewhere nothing reads.

  WHY THIS ONE IS DIFFERENT FROM THE OTHER THREE: (a), (b) and (c) are
  wrong about the row. This one is wrong about the PLACE, and detecting it
  requires joining two facts that live in different modules - the row's
  database, and module U's list of replicated databases.

  It is also the one most likely to happen for a good reason: an operator
  connects to the database they were already in. Chapter 16 notes that a
  table's configuration "lives in the table's own database" because "a
  PostgreSQL function cannot write across databases" - so being in the
  right database is a real and recurring requirement, and being in the
  wrong one is a natural mistake rather than a careless one.
TXT
else
    echo "  databases module U says are replicated:"
    qt "$H0" "$DBS_SQL" | sed 's/^/    /'
    echo ""
    echo "  planting a CORRECT row in $OTHER_DB, which is not among them:"
    psql -X -q -h "$H0" -d "$OTHER_DB" <<'SQL' 2>&1 | sed 's/^/    /'
insert into public.yt_config (module, name, value)
     values ('C', '.inertdemo.right-row-wrong-database', '1')
on conflict (module, name) do update set value = excluded.value;
SQL
    sleep 5
    printf "  listed? "
    if qt "$H0" "$INERT_SQL" | grep -q "right-row-wrong-database"; then
        echo "LISTED - the list joins the row's database against module U"
    else
        echo "NOT LISTED - and this is the kind an operator is most likely"
        echo "  to create, because they connect to the database they were"
        echo "  already in."
    fi
    psql -X -q -h "$H0" -d "$OTHER_DB" \
         -c "delete from public.yt_config where name like '.inertdemo%'" \
        >/dev/null 2>&1
fi

say "5. the opposite case: applied, and from a node you did not expect"
cat <<'TXT'
  NOT EVERY SURPRISING ROW IS AN INERT ONE, and this is the case with no
  list behind it.

    Z AND G ARE NOT LEADER-RESTRICTED. The zone map and the shard groups -
    the rules chapters 20 and 21 enforce at three points each - CAN BE
    WRITTEN ON ANY NODE, while the commit levels and the roster cannot.
    Chapter 20 recorded the gap and the mitigating fact, which is that
    writing such a row ALREADY REQUIRES DATABASE ACCESS ON THAT NODE. IT
    REMAINS AN ASYMMETRY AN OPERATOR SHOULD KNOW ABOUT RATHER THAN DISCOVER.

  A zone-map row written on a follower is APPLIED AND TRAVELS. It is not
  inert; it is the opposite. A lint that listed it would be WRONG, and a
  lint that stays silent is RIGHT and still leaves the operator surprised.

  So the test is a comparison of two modules under the same conditions:
TXT
echo ""
_nonleader=""
for h in $NODES; do
    _r=$(psql -X -q -A -t -h "$h" 2>&1 <<'SQL'
insert into public.yt_config (module, name, value)
     values ('C', '.inertdemo.probe', 'p')
on conflict (module, name) do update set value = excluded.value;
SQL
)
    if [ -n "$_r" ]; then _nonleader="$h"; break; fi
done
if [ -z "$_nonleader" ]; then
    echo "  every node accepted a module C write, so no non-leader was found"
    echo "  and this phase cannot run. On a healthy cluster exactly one node"
    echo "  should accept - if all do, module C is not leader-restricted on"
    echo "  this build, which is a larger finding than this phase's."
else
    echo "  non-leader: $_nonleader"
    echo ""
    echo "  module C (leader-only) on $_nonleader - must be REFUSED:"
    plant "$_nonleader" "C" ".inertdemo.c-on-follower" "1"
    echo ""
    echo "  module Z (NOT leader-only) on $_nonleader - will be ACCEPTED:"
    plant "$_nonleader" "Z" ".inertdemo.z-on-follower" "1"
    sleep 5
    echo ""
    echo "  and whether the Z row travelled, which is the part that matters:"
    for h in $NODES; do
        printf "    %-14s %s\n" "$h" \
            "$(qt "$h" "select count(*) from public.yt_config
                         where name = '.inertdemo.z-on-follower'")"
    done
    echo ""
    echo "  Present on every node is the documented behaviour. Neither the"
    echo "  list nor the lint will mention it, correctly - so this phase is"
    echo "  the one an operator has to run deliberately, and it is the one"
    echo "  thing chapter 29 says they could be harmed by not knowing."
fi

say "6. the four arrivals, side by side"
cat <<'TXT'
  One problem, four chapters, four places the fix could live:

    ch 23  a comparison that said "no divergence" without looking
           fix: A THIRD VERDICT                    inside the mechanism
           ex/p1/23-corrupt-and-heal/

    ch 25  a digest comparison of two empty tables
           fix: A ROW-COUNT FLOOR, refuse to run   inside the check
           ex/p1/25-counted-no-op/

    ch 28  a planner scanning a node without the table
           fix: AN AUTHORITATIVE FLAG              published; the caller
                                                   may ignore it
           ex/p1/28-plan-against-it/

    ch 29  a configuration row present and inert
           fix: A LIST OF WHAT WAS IGNORED         the system enumerates
                                                   its own unread input
           this directory

  THE FOURTH FORM IS THE ONE MOST SYSTEMS COULD ADOPT TOMORROW. It needs no
  change to the mechanism, no new verdict, no cooperation from a caller, and
  no knowledge of what the input was meant to do. It needs only that the
  reader KEEP WHAT IT SKIPPED.

  It is also strictly more informative than the other three: a verdict or a
  flag says "this answer is unsure", while a list says "THESE SPECIFIC
  THINGS HAD NO EFFECT" - which is actionable without further diagnosis.

  And the pairing the chapter itself draws, which belongs here because it is
  the test-estate half of the same idea:

    A TEST OF A KNOWN GAP FAILS UNTIL THE GAP IS FIXED, so it blocks the
    release too. Set that beside chapter 25's finding - that a test which
    cannot fail is more dangerous than no test - and you have the pair that
    makes an estate trustworthy: A PASSING SUITE MUST BE ABLE TO FAIL, AND A
    KNOWN DEFECT MUST BE EXPRESSED AS A FAILURE RATHER THAN AS A NOTE.

  That is the same move as this directory's, applied to a test estate
  instead of a configuration table: do not leave the known gap as prose.
  Make the system say it.
TXT

say "cleanup"
unplant
echo "  planted rows removed. Confirm with the list - it should be back to"
echo "  $_n0 row(s). If it is not, something planted here is still inert,"
echo "  which the list is now proving it can tell you."
echo ""
