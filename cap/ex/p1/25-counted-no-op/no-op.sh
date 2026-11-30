#!/bin/sh
# 25-counted-no-op/no-op.sh - a comparison of two empty tables passes, and a
# floor is what turns it back into a test.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# The chapter's first question, which it says is worth more than any coverage
# figure:
#
#   Before trusting a passing test: WHAT WOULD IT TAKE FOR THIS TO FAIL? If
#   the answer is "nothing, given the current data", it is not a test. It is
#   a counted no-op - AND A COUNTED NO-OP IS MORE DANGEROUS THAN NO TEST AT
#   ALL, BECAUSE IT IS COUNTED.
#
# A digest comparison between two empty tables is the purest instance. Two
# nodes, no rows, the digests match, the check passes, and it would have
# passed for every build ever made, including one with the comparison
# entirely removed. It contributes a green tick and zero information, and
# the tick is worse than nothing because it is in the total that gets quoted
# - the 231 in this chapter's title.
#
# This script demonstrates it in the only way that is convincing, which is
# to show the SAME check passing on a build where the thing it checks is
# demonstrably broken. Phase 2 compares two empty tables, which passes.
# Phase 3 compares two tables whose contents are KNOWN TO DIFFER, which must
# fail. If phase 2 passes and phase 3 passes, the comparison is not working
# and phase 2 said nothing about that - which is the whole lesson, observed.
#
# Then phase 4 is the fix the chapter names: a row-count floor. A check that
# refuses to report a pass on a table below some number of rows converts a
# silent no-op into a loud skip. The difference matters:
#
#   PASS on no data   counted as evidence, is not evidence
#   SKIP on no data   counted as a gap, which is what it is
#
# Phase 5 then turns the question on this script itself, because a directory
# about counted no-ops that contains one would be embarrassing.
#
# Environment, because no lab host belongs in a file:
#
#   NODES   at least two nodes, space separated. The first is the origin.
#   TBL     the table (created and dropped)
#   FLOOR   the row-count floor to apply in phase 4, default 1
#   SETTLE  seconds after a write, default 3
#
# Required, because this book names no comparison call:
#
#   DIGEST_SQL  SQL returning a digest or checksum for this table on the
#               node it is run against, with %s for the table name. Chapter
#               23 describes the frame comparison and chapter 25 calls this
#               a digest comparison, and chapter 11 names yt_merge "and the
#               diff helpers" - but no signature is printed in this book.
#               A plain SQL fallback is fine for the lesson:
#                 "select md5(string_agg(t::text, ',' order by t::text))
#                    from %s t"
#
#   NODES="a b" TBL=digest_demo DIGEST_SQL="..." ./no-op.sh
#
# WARNING. Phase 3 corrupts a row out of band on purpose so that a real
# difference exists to be found. It creates its own table. Drop it after.

set -u

: "${NODES:?set NODES to at least two nodes, space separated}"
: "${TBL:?set TBL to the table name}"
: "${DIGEST_SQL:?set DIGEST_SQL - this book does not name the comparison call}"
FLOOR="${FLOOR:-1}"
SETTLE="${SETTLE:-3}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"
OTHER="$(echo "$NODES" | awk '{print $2}')"
: "${OTHER:?NODES needs at least two hosts - a comparison needs two sides}"

say() { echo ""; echo "=== $*"; }

digest_on() {
    # shellcheck disable=SC2059
    _sql=$(printf "$DIGEST_SQL\n" "$TBL")
    psql -X -q -A -t -h "$1" -c "$_sql" 2>/dev/null
}

rows_on() {
    psql -X -q -A -t -h "$1" -c "select count(*) from $TBL" 2>/dev/null
}

# The comparison as a test would write it: two digests, equal or not.
compare() {
    _a=$(digest_on "$HOME_NODE")
    _b=$(digest_on "$OTHER")
    _ra=$(rows_on "$HOME_NODE")
    _rb=$(rows_on "$OTHER")
    echo "    $HOME_NODE: rows=${_ra:-x} digest=${_a:-null}"
    echo "    $OTHER: rows=${_rb:-x} digest=${_b:-null}"
    if [ "$_a" = "$_b" ]; then
        echo "    VERDICT: equal  -> a test asserting equality PASSES"
        return 0
    fi
    echo "    VERDICT: differ -> a test asserting equality FAILS"
    return 1
}

# The same comparison with the chapter's fix in front of it.
compare_with_floor() {
    _ra=$(rows_on "$HOME_NODE")
    _rb=$(rows_on "$OTHER")
    _ra=${_ra:-0}
    _rb=${_rb:-0}
    if [ "$_ra" -lt "$FLOOR" ] || [ "$_rb" -lt "$FLOOR" ]; then
        echo "    SKIPPED: fewer than $FLOOR row(s) on a side"
        echo "             (rows: $HOME_NODE=$_ra $OTHER=$_rb)"
        echo "    A skip is recorded as a GAP. A pass here would have been"
        echo "    recorded as evidence."
        return 2
    fi
    compare
}

say "0. an empty table on both nodes"
echo "origin: $HOME_NODE / other: $OTHER"
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL
sleep "$SETTLE"
echo "  rows: $HOME_NODE=$(rows_on "$HOME_NODE") $OTHER=$(rows_on "$OTHER")"

say "1. the question, asked before the check is run"
cat <<'TXT'
  What would it take for the next comparison to fail?

  Nothing. Both tables are empty, so both digests are whatever the digest of
  nothing is, and they are equal. There is no build, no configuration and no
  defect that would make this comparison report a difference. It cannot
  fail, so it is not a test.

  The chapter's point is that this is worse than having no check, because
  this one is COUNTED - it goes into the total, and the total is what gets
  quoted as coverage.
TXT

say "2. the comparison, on two empty tables"
compare
echo ""
echo "  A pass. Record what it establishes: nothing."

say "3. the same comparison, where a real difference exists"
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (id, n) select g, g from generate_series(1, 20) g"
sleep "$SETTLE"
echo "  seeded 20 rows through the cluster, then corrupting one on $OTHER:"
psql -X -q -h "$OTHER" -c "update $TBL set n = -1 where id = 7" \
    2>&1 | sed 's/^/    /'
sleep "$SETTLE"
compare
_rc=$?
echo ""
if [ "$_rc" -eq 0 ]; then
    cat <<'TXT'
    IT PASSED, AND THAT IS THE FINDING. A known difference was not
    detected, so the comparison does not work on this build - and phase 2
    passed too, identically, saying nothing about it.

    That is the counted no-op doing its damage: the green tick in phase 2
    was produced by a check that cannot distinguish a healthy cluster from
    a broken comparison.
TXT
else
    cat <<'TXT'
    A fail, which is what should happen. The comparison works. Note that
    phase 2's pass told us none of this - the same check, the same build,
    and only phase 3 carried any information.
TXT
fi

say "4. the floor, which converts a silent pass into a loud skip"
psql -X -q -h "$HOME_NODE" -c "truncate $TBL" >/dev/null 2>&1
sleep "$SETTLE"
echo "  back to empty. The comparison as a test would write it:"
compare
echo ""
echo "  the same comparison with a row-count floor of $FLOOR in front of it:"
compare_with_floor
echo ""
cat <<'TXT'
  The fix is not a better comparison - the comparison was fine. It is a
  refusal to report a pass on data that cannot produce a failure. One is
  recorded as evidence and the other as a gap, and only the second is true.

  The general form, which is reusable well beyond digests: A CHECK WHOSE
  INPUT CANNOT PRODUCE A FAILURE SHOULD SKIP, NOT PASS. Everything else
  about this defect class follows from counting those passes.
TXT

say "5. the question, turned on this script"
cat <<'TXT'
  A directory about counted no-ops should not contain one, so:

  WHAT WOULD IT TAKE FOR THIS SCRIPT TO FAIL TO SHOW ANYTHING?

  Three things, and they are the honest limits of the run:

  1. If DIGEST_SQL is a plain md5 over the table's own rows, phase 3's
     fail only proves md5 works. It says nothing about the PRODUCT's
     comparison, which is the thing the chapter's 231 tests were counting.
     Point DIGEST_SQL at the product's own diff helper to make phase 3
     mean something about the product.

  2. If the seed in phase 3 did not replicate, $OTHER has no rows, the
     digests differ for the wrong reason, and phase 3 "fails" without
     testing anything. The row counts printed on every comparison are
     there to catch exactly that - the chapter's own rule, NEVER VERIFY A
     SEED ON ONE NODE AND ASSERT ON ANOTHER.

  3. If the out-of-band update in phase 3 replicated instead of staying
     local, both sides agree and there is no difference to find. The row
     counts will match and the digests will match, and that reads the same
     as a broken comparison. Check the corrupted row directly before
     believing phase 3's verdict either way.
TXT
echo ""
echo "cleanup: drop table $TBL when finished."
echo ""
