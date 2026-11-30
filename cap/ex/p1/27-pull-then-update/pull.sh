#!/bin/sh
# 27-pull-then-update/pull.sh - the return value means three different things
# and the caller cannot tell which, so a test needs a second discriminator.
#
# Illustrative: the feature does not exist. The chapter's status is "analysis
# and architecture, NO CODE", with four phases planned and their test criteria
# written. This is one of those criteria.
#
# The pattern, which is SQL's "select for update" with the lock replaced by a
# copy, because the lock is unavailable twice over - there is no local row to
# lock, and PostgreSQL rejects locking a union:
#
#   begin;
#     select yt_pullshard('public.orders', '[ ... store_id = 7, id = 42 ... ]');
#     update <the view> set status = 'paid' where store_id = 7 and id = 42;
#   commit;
#
# The specification is an array of conditions - a column, an operator
# (equality, membership, or a half-open range), values and their type - and
# THE SHARD COLUMN MUST BE AMONG THEM with equality or membership, because
# otherwise the server cannot know whose owners to ask.
#
# THE FINDING THIS DIRECTORY IS BUILT AROUND, and it is in the chapter's own
# sentence:
#
#   The call returns HOW MANY ROWS IT PULLED, OR HOW MANY WERE ALREADY HERE,
#   OR ZERO.
#
# Three meanings, one integer. A return of 2 means either "I pulled two" or
# "two were already here", and THOSE ARE DIFFERENT CODE PATHS WITH IDENTICAL
# RETURN VALUES. For the application that is fine - it only needs to know
# whether to update or insert. FOR A TEST IT IS FATAL:
#
#   a pull that worked        returns 2
#   a pull that did nothing   returns 2
#   because the rows were
#   already here
#
# So a test cannot assert on the return value alone, and the natural test -
# pull, check it returned 2, done - PASSES ON A BUILD WHERE THE PULL IS A
# NO-OP, as long as something else put the rows there. The discriminator has
# to be the copy table's contents, or a count that changed, or time.
#
# The four behaviours the chapter calls decisions, each of which is a phase:
#
#   ROWS ALREADY HERE ARE NOT PULLED AGAIN, because a stale copy is caught at
#   the update rather than at the pull.
#
#   A PULL OVER THE CLUSTER'S LIMIT FAILS WHOLE, INSERTING NOTHING - and the
#   reason is the good one: A PARTIAL COPY WOULD READ AS THE WHOLE SET TO
#   EVERY LATER CALL.
#
#   The copies are held for the caller's transaction with a share lock, so
#   nothing can drop them while it runs.
#
#   Under repeatable read or serializable the call is REFUSED INSIDE A
#   TRANSACTION BLOCK, because the transaction's snapshot is older than the
#   copies the server just committed. On its own it still works, and the next
#   transaction sees the rows. That is a limit stated rather than papered
#   over.
#
# And the part the chapter says should be copied by anyone building something
# similar:
#
#   NO SQL TEXT REACHES THE OWNERS. Each column is checked against the
#   catalogue, each type resolved by the database's own type lookup, the
#   identifiers quoted, and the values bound as parameters and CAST AT THE
#   OWNER in its own session - SO AN ISO DATE READS THE SAME UNDER ANY DATE
#   STYLE.
#
# Phases:
#   1  the return value's three meanings, and a discriminator for each
#   2  rows already here, which is the second meaning
#   3  over the limit: fails whole, and the NEXT call must still say zero
#   4  the strict isolation levels, where the failure is a WRONG ANSWER
#   5  the upsert race, and the retry that must take the update path
#   6  no SQL text: the catalogue check, and the date style
#   7  staleness, caught at the write and refreshed before the client sees it
#
# Environment (phases 1 to 7 all need the unbuilt feature):
#
#   NODES    every node, space separated
#   TBL      a sharded table with a disjoint rule
#   VIEW     the view's name, read from configuration
#   FOREIGN  a key value this node does not own
#   SHADOW   the schema the copies live in, so their contents can be read
#   LIMIT    the cluster's pull limit, for phase 3. The script will not guess
#            it: a guess that is too high makes phase 3 succeed and report a
#            pass for the opposite reason.
#
#   NODES="a b c" TBL=orders VIEW=... FOREIGN=7 SHADOW=... LIMIT=1000 ./pull.sh
#
# WARNING. Phase 3 attempts a pull designed to exceed a cluster limit. Phase
# 5 needs two concurrent sessions and runs one in the background.

set -u

NODES="${NODES:-}"
TBL="${TBL:-}"
VIEW="${VIEW:-}"
FOREIGN="${FOREIGN:-}"
SHADOW="${SHADOW:-}"
LIMIT="${LIMIT:-}"

say() { echo ""; echo "=== $*"; }
H0="$(echo "${NODES:-localhost}" | awk '{print $1}')"
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

READY=1
for v in "$NODES" "$TBL" "$VIEW" "$FOREIGN" "$SHADOW"; do
    [ -z "$v" ] && READY=0
done

# The discriminator the return value cannot be: how many rows are actually in
# the copies right now.
copied_rows() {
    [ -z "$SHADOW" ] && { echo "?"; return; }
    qt "$H0" "select count(*) from (
                select 1 from pg_class c
                  join pg_namespace n on n.oid = c.relnamespace
                 where n.nspname = '$SHADOW' and c.relkind = 'r') s"
}

say "0. the feature"
printf "  pull function present: "
if [ -n "$(qt "$H0" "select 1 from pg_proc where proname = 'yt_pullshard'")" ]
then echo "yes"
else
    echo "NO - as expected. The chapter's status is no code."
    READY=0
fi
echo ""
echo "  Everything below is a test criterion for an unbuilt phase. Run it on"
echo "  the day; read it today for what it says about testing an API whose"
echo "  return value is overloaded."

say "1. the return value's three meanings"
cat <<'TXT'
  "The call returns how many rows it pulled, OR how many were already here,
  OR zero."

  Three states behind one integer:

    n, freshly pulled      the pull worked
    n, already here        the pull did nothing and was right not to
    0                      the owner has no such rows

  The first two are indistinguishable from the return value, and a test that
  asserts "it returned 2" passes on both. SO EVERY PHASE BELOW PAIRS THE
  RETURN VALUE WITH A DISCRIMINATOR:

    copy tables present      changes when a new window opens
    rows visible through     changes when rows arrive, whatever the integer
      the view               said
    a second identical call  must return the same integer by the SECOND
                            meaning, which is itself the assertion in
                            phase 2

  A fourth state has no return value at all and is worth naming: the call
  REFUSED. Phase 4 is entirely about one of those, and a refusal must never
  be read as zero.
TXT
echo ""
if [ "$READY" = "1" ]; then
    echo "  copy tables before: $(copied_rows)"
    echo "  first pull:"
    qt "$H0" "select yt_pullshard('public.$TBL',
                 '[{\"col\":\"shard_id\",\"op\":\"=\",\"val\":$FOREIGN}]')" \
        | sed 's/^/    returned: /'
    echo "  copy tables after:  $(copied_rows)"
    echo "  rows through the view:"
    qt "$H0" "select count(*) from $VIEW where shard_id = $FOREIGN" \
        | sed 's/^/    /'
    echo ""
    echo "  The condition format above is a guess at the shape. The chapter"
    echo "  says the format belongs to the server rather than to the"
    echo "  extension, so it can gain operators without a new extension"
    echo "  version - AND PRINTS NO SCHEMA FOR IT. Replace it with the real"
    echo "  one before reading any result here."
fi

say "2. rows already here are not pulled again"
cat <<'TXT'
  The reason given is the interesting part: "because A STALE COPY IS CAUGHT
  AT THE UPDATE rather than at the pull".

  So this is not an optimisation. It is a deliberate refusal to re-fetch, on
  the grounds that the freshness check lives somewhere else - and that makes
  the second pull's return value load-bearing: it must report the rows as
  already here, NOT re-pull them, and NOT return zero.

  THE THREE WRONG ANSWERS, and each is a different defect:

    re-pulls them    harmless-looking, and it moves the freshness check to
                     the pull, where the chapter says it does not belong.
                     Detectable only by watching the owner, or by timing.
    returns zero     the application concludes the row does not exist and
                     takes the INSERT path, which then fails as a duplicate
                     at the owner. A wrong answer, recoverable.
    returns n and    the copy is empty and the update that follows finds
    copies nothing   nothing. A wrong answer, NOT recoverable, because the
                     application was told it had the row.
TXT
echo ""
if [ "$READY" = "1" ]; then
    echo "  second identical pull:"
    qt "$H0" "select yt_pullshard('public.$TBL',
                 '[{\"col\":\"shard_id\",\"op\":\"=\",\"val\":$FOREIGN}]')" \
        | sed 's/^/    returned: /'
    echo "  copy tables now:    $(copied_rows)"
    echo ""
    echo "  Same integer as phase 1, different code path. The copy-table"
    echo "  count is what says which one ran."
fi

say "3. over the limit: fails whole, and the NEXT call must still say zero"
cat <<'TXT'
  "A pull over the cluster's limit FAILS WHOLE, INSERTING NOTHING - and the
  reason is the good one: A PARTIAL COPY WOULD READ AS THE WHOLE SET TO
  EVERY LATER CALL."

  TWO ASSERTIONS, and the second is the one that matters:

    1  the call fails
    2  THE COPY CONTAINS NOTHING AFTERWARDS - and therefore a later,
       smaller pull for a subset of the same keys must report them as NOT
       already here

  Assertion 2 is the chapter's reason made testable. A partial copy does not
  announce itself; it announces itself as SUCCESS, on the next call, by
  saying "already here" about rows that are half missing. This is chapter
  25's counted no-op in a new costume - a later call's cheerful number that
  could not have been anything else.

  The limit must be stated, not guessed. A LIMIT that is too high makes the
  pull succeed and the phase reports a pass for the opposite reason.
TXT
echo ""
if [ "$READY" = "1" ] && [ -n "$LIMIT" ]; then
    echo "  attempting a pull of more than $LIMIT rows:"
    qt "$H0" "select yt_pullshard('public.$TBL',
                 '[{\"col\":\"shard_id\",\"op\":\"=\",\"val\":$FOREIGN},
                   {\"col\":\"id\",\"op\":\"[)\",\"val\":[0,$((LIMIT * 10))]}]')" \
        2>&1 | sed 's/^/    /'
    echo "  rows in the copies afterwards (must be unchanged):"
    qt "$H0" "select count(*) from $VIEW where shard_id = $FOREIGN" \
        | sed 's/^/    /'
else
    echo "  not run - needs LIMIT and the feature."
fi

say "4. the strict isolation levels, where the failure is a WRONG ANSWER"
cat <<'TXT'
  "Under repeatable read or serializable the call is REFUSED INSIDE A
  TRANSACTION BLOCK, because the transaction's snapshot is older than the
  copies the server just committed. On its own it still works, and the next
  transaction sees the rows."

  THE REFUSAL IS A FEATURE AND ITS ABSENCE IS NOT AN ERROR. That is the
  whole phase. If the refusal is missing:

    the pull "succeeds" and returns n
    the copies are committed, outside the caller's snapshot
    the update that follows SEES NOTHING and affects 0 rows
    no error is raised anywhere
    the application concludes the row does not exist

  A silent empty update, not an exception. So the test's assertion cannot be
  "no error occurred" - it must be either "the call was refused" or, on a
  build without the refusal, "the update affected zero rows while the owner
  holds the row", which is the symptom the refusal exists to prevent.

  Three cases, and the third is easy to forget:

    repeatable read, in a transaction block   REFUSED
    serializable, in a transaction block      REFUSED
    repeatable read, ON ITS OWN               WORKS, and the next
                                              transaction sees the rows
TXT
echo ""
if [ "$READY" = "1" ]; then
    for lvl in "repeatable read" serializable; do
        echo "  $lvl, inside a transaction block:"
        psql -X -q -A -t -h "$H0" <<SQL 2>&1 | sed 's/^/    /'
begin isolation level $lvl;
  select yt_pullshard('public.$TBL',
           '[{"col":"shard_id","op":"=","val":$FOREIGN}]');
  update $VIEW set n = 1 where shard_id = $FOREIGN;
rollback;
SQL
        echo ""
    done
    echo "  repeatable read, on its own (must work):"
    psql -X -q -A -t -h "$H0" -c "set default_transaction_isolation = 'repeatable read'" \
         -c "select yt_pullshard('public.$TBL',
                      '[{\"col\":\"shard_id\",\"op\":\"=\",\"val\":$FOREIGN}]')" \
        2>&1 | sed 's/^/    /'
fi

say "5. the upsert race, and the retry that must take the update path"
cat <<'TXT'
  "An upsert is not available as one statement, because PostgreSQL DOES NOT
  SUPPORT CONFLICT HANDLING ON A VIEW WITH INSTEAD-OF TRIGGERS. The pattern
  becomes: pull, then update if it found something, insert if it did not -
  and AN INSERT THAT LOSES A RACE FAILS AS A DUPLICATE FROM THE OWNER, with
  THE RETRY TAKING THE UPDATE PATH."

  So the retry loop is part of the specification rather than a client's
  defensive habit, and the test needs two concurrent sessions both taking
  the insert path for the same new key. Required outcomes:

    one session   inserts, commits
    the other     fails as a DUPLICATE, with the error coming FROM THE
                  OWNER rather than from a local constraint - and the two
                  are distinguishable, because locally there is no row and
                  no unique index on a copy would be violated by an insert
                  of a key that is not there
    the retry     pulls, finds the row, takes the update path, succeeds

  THE ASSERTION A TEST WOULD MISS: that the retry's pull now returns
  non-zero. If the loser's retry pulls and gets zero, the loop spins - it
  insert-fails and pull-finds-nothing forever. A single pass of the test
  would show a duplicate error and look correct.
TXT
echo ""
if [ "$READY" = "1" ]; then
    echo "  two concurrent inserts of the same new foreign key:"
    (psql -X -q -A -t -h "$H0" \
          -c "insert into $VIEW (shard_id, id, n) values ($FOREIGN, 7777, 1)" \
          2>&1 | sed 's/^/    A: /') &
    psql -X -q -A -t -h "$H0" \
         -c "insert into $VIEW (shard_id, id, n) values ($FOREIGN, 7777, 2)" \
         2>&1 | sed 's/^/    B: /'
    wait
    echo ""
    echo "  the loser's retry, which must find the row:"
    qt "$H0" "select yt_pullshard('public.$TBL',
                 '[{\"col\":\"shard_id\",\"op\":\"=\",\"val\":$FOREIGN},
                   {\"col\":\"id\",\"op\":\"=\",\"val\":7777}]')" \
        | sed 's/^/    returned: /'
fi

say "6. no SQL text: the catalogue check, and the date style"
cat <<'TXT'
  "Each column is CHECKED AGAINST THE CATALOGUE, each type resolved by the
  database's own type lookup, the identifiers quoted, and the values bound
  as parameters and CAST AT THE OWNER in its own session - so AN ISO DATE
  READS THE SAME UNDER ANY DATE STYLE."

  Three checkable claims, and the third is the one with a clean experiment:

    a column that does not exist        must be refused by the catalogue
                                        check, naming the column
    a value containing SQL text         must be treated as A VALUE. The
                                        test is that it does not error and
                                        matches nothing, rather than that
                                        it errors
    AN ISO DATE UNDER A NON-ISO         must pull the SAME ROWS as under
      DateStyle AT THE CALLER           ISO

  The third is worth the phase. Set DateStyle to a day-first style at the
  caller, pull with a date condition that is ambiguous under it - the fifth
  of March against the third of May - and compare the rows against the same
  pull under ISO. IDENTICAL IS THE PASS. Different is the defect, and note
  it is a defect that NEVER ERRORS: it silently pulls the wrong day's rows,
  and the update that follows modifies them.

  The shard column rule is the fourth check and the cheapest:

    no shard column among the conditions   must be refused, because the
                                           server cannot know whose owners
                                           to ask
    the shard column with a range          must be refused: the chapter
      operator rather than equality or     says equality or membership
      membership
TXT
echo ""
if [ "$READY" = "1" ]; then
    echo "  a column that does not exist:"
    qt "$H0" "select yt_pullshard('public.$TBL',
                 '[{\"col\":\"no_such_column\",\"op\":\"=\",\"val\":1}]')" \
        2>&1 | sed 's/^/    /'
    echo "  no shard column among the conditions:"
    qt "$H0" "select yt_pullshard('public.$TBL',
                 '[{\"col\":\"n\",\"op\":\"=\",\"val\":1}]')" \
        2>&1 | sed 's/^/    /'
    echo "  a value containing SQL text (must match nothing, not error):"
    qt "$H0" "select yt_pullshard('public.$TBL',
                 '[{\"col\":\"shard_id\",\"op\":\"=\",\"val\":\"1 or true\"}]')" \
        2>&1 | sed 's/^/    /'
fi

say "7. staleness, caught at the write and refreshed before the client sees it"
cat <<'TXT'
  "A copy can be stale, and the design says where that is caught: AT THE
  WRITE, by the owner's compare-and-set - chapter 16's refusal code, doing
  exactly the job chapter 16 gave it. BEFORE THAT FAILURE REACHES THE CLIENT
  the server refreshes the copy from the owner's row, so the client's retry
  works on fresh data."

  The experiment: pull a row, change it AT THE OWNER out of band, then
  update it here. Required:

    the update fails with the compare-and-set refusal
    AND the copy now holds the owner's new image, so an immediate retry
    SUCCEEDS WITHOUT A SECOND PULL

  The second half is the testable part of "refreshes before the failure
  reaches the client", and a test that stops at the refusal cannot tell that
  design from one that simply fails - which would leave the client retrying
  forever against the same stale copy.

  And the sentence that bounds the whole feature, worth quoting in any
  report of a run:

    this node is not an owner and RECEIVES NO LATER CHANGES of these rows,
    so A COPY CAN BE STALE FOR READS WHILE IT LIVES. Writes are always
    checked at the owner.

  Which is why there is no phase here asserting that a copy is current. It
  is not meant to be.
TXT

say "what this directory is"
cat <<'TXT'
  Acceptance criteria for an unbuilt phase, with one finding that stands
  without the feature:

    AN API WHOSE RETURN VALUE HAS THREE MEANINGS CANNOT BE TESTED ON ITS
    RETURN VALUE. Pair every assertion with a discriminator the caller does
    not normally look at.

  And two others worth carrying away:

    A PARTIAL RESULT THAT WOULD READ AS COMPLETE TO THE NEXT CALLER is a
    reason to fail whole - and the assertion is on the next caller, not on
    the failure.

    A MISSING GUARD WHOSE SYMPTOM IS A CORRECT-LOOKING EMPTY RESULT cannot
    be tested by asserting that no error occurred.
TXT
echo ""
echo "  cleanup: drop any rows this left, and note that the copies expire on"
echo "  their own window - see ex/p1/27-one-view-change/ for the drop."
echo ""
