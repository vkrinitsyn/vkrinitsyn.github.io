#!/bin/sh
# 27-refusal/refusal.sh - the defect and the fix both produce a failed
# insert, so "it must fail" is not the assertion.
#
# Illustrative, AND FOR A DIFFERENT REASON FROM THE REST OF THIS TREE. The
# other directories were not run because the authoring machine has no
# cluster. THIS ONE CANNOT BE RUN BY ANYBODY YET, because the chapter's own
# status is:
#
#   analysis and architecture, NO CODE. Four implementation phases are
#   planned with their test criteria written, and this chapter is careful
#   throughout to say which claims are about behaviour and which are about
#   intent.
#
#   Nothing is measured. Not the forwarded write, not the pull, not the drop,
#   not the one-off serialization failure. THE PHASES NAME THEIR TEST
#   CRITERIA; NO NUMBERS EXIST.
#
# So this script is one of those test criteria, written out. It is an
# acceptance test for the chapter's FIRST implementation phase, which is
# worth noting on its own:
#
#   The first phase is not the mechanism. IT IS THE ERROR MESSAGE.
#
# Phase 0 below detects that the feature is absent and says so. On today's
# builds that is the expected outcome and it is not a failure of the script.
# ONE PHASE - phase 5 - RUNS TODAY AND IS WORTH RUNNING TODAY.
#
# The specification, as the chapter tabulates it:
#
#   inserting a foreign row, the feature OFF
#       -> an error naming the row's OWNER and THE SETTING TO TURN ON
#   inserting a foreign row, the feature ON
#       -> an error naming the row's OWNER and THE VIEW TO WRITE THROUGH
#   updating or deleting a foreign row
#       -> MATCHES NOTHING: the row is not here, so no trigger fires
#   anything on an owned row
#       -> as today
#
# And the two things the chapter says are worth more than the feature:
#
#   each refusal NAMES THE NEXT ACTION - chapter 03's rule that a refusal
#   with a message is a correct outcome, applied to a case where the
#   application genuinely cannot guess. The second is what it replaces:
#   TODAY THAT REFUSAL HAS NO SQL STATE OF ITS OWN, SO THE CLIENT SEES A LOST
#   CONNECTION. A refusal that arrives as a transport error is chapter 25's
#   lying signal in its purest form, and the fix is A CODE IN A VENDOR CLASS
#   THAT CANNOT COLLIDE WITH THE DATABASE'S OWN.
#
# THE FINDING THIS SCRIPT IS BUILT AROUND. The defect is a lost connection.
# A lost connection makes the insert fail. So an assertion of the form
#
#     "inserting a foreign row must fail"
#
# PASSES ON THE DEFECT, completely and silently. The thing being fixed is
# not whether the statement fails but HOW - which means every assertion here
# is on the SQLSTATE, and a run that captures only success or failure settles
# nothing at all.
#
# Phases:
#   0  is the feature present? on today's builds, no
#   1  a foreign insert with the feature off - the SQLSTATE, not the failure
#   2  a foreign insert with the feature on - a DIFFERENT message
#   3  an owned row, as the control
#   4  update and delete: the one zero in this book that is correct
#   5  the vendor class, which can be checked today and should be
#
# Environment:
#
#   NODES    every node, space separated
#   TBL      a sharded table with a disjoint rule (created and dropped)
#   FOREIGN  a key value this node does not own. The script will try to find
#            one if FIND_FOREIGN is set; otherwise state it, because
#            guessing which key is foreign is how this test ends up
#            inserting an owned row and passing.
#
# Required when the feature exists:
#
#   CFG_OFF, CFG_ON   encoded CfgTabl rows with the infinite-DML flag off
#                     and on. The chapter says the flag is REFUSED WITHOUT
#                     the timestamp column name and the seconds, so CFG_ON
#                     must carry all three.
#   VIEW              the view's name, which the chapter says is RECORDED IN
#                     CONFIGURATION rather than composed, so it has to be
#                     read rather than derived.
#
# Optional:
#
#   OWNER_SQL   SQL returning the owners of a key, with %s for the key.
#               Phase 4 needs it: a zero locally is only correct if the row
#               is present at its owner.
#
#   NODES="a b c" TBL=orders FOREIGN=7 ./refusal.sh
#
# This script inserts and deletes a handful of rows in its own table.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to a sharded table name}"
FOREIGN="${FOREIGN:-}"
CFG_OFF="${CFG_OFF:-}"
CFG_ON="${CFG_ON:-}"
VIEW="${VIEW:-}"
OWNER_SQL="${OWNER_SQL:-}"

H0="$(echo "$NODES" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

# The whole point: capture the SQLSTATE, not just whether it worked.
# psql's VERBOSITY verbose prints the code; a lost connection prints no code
# at all, which is the distinction this directory exists for.
try_sql() {
    psql -X -q -A -t -h "$1" -v VERBOSITY=verbose -c "$2" 2>&1
}

sqlstate_of() {
    echo "$1" | sed -n 's/.*SQLSTATE: *\([0-9A-Za-z]*\).*/\1/p' | head -1
}

verdict() {
    _out="$1"
    _st=$(sqlstate_of "$_out")
    if echo "$_out" | grep -qiE 'server closed the connection|terminating connection|connection to server.*lost|EOF'; then
        echo "LOST CONNECTION - no SQLSTATE. This is the defect."
    elif [ -z "$_st" ]; then
        if [ -z "$_out" ]; then echo "accepted"
        else echo "failed with no SQLSTATE captured"; fi
    else
        echo "SQLSTATE $_st"
    fi
}

say "0. is the feature present?"
cat <<'TXT'
  The chapter's own status: analysis and architecture, no code. So the
  expected answer today is no, and a run that stops here has not failed -
  it has recorded the state of the world.

  Three things have to exist before phases 1 to 4 mean anything:
TXT
echo ""
_present=1
printf "  the pull function (chapter names yt_pullshard): "
if [ -n "$(qt "$H0" "select 1 from pg_proc where proname = 'yt_pullshard'")" ]; then
    echo "present"
else
    echo "ABSENT"; _present=0
fi
printf "  the three-field configuration triple (flag, column, seconds): "
if [ -n "$CFG_ON" ] && [ -n "$CFG_OFF" ]; then echo "supplied"
else echo "NOT SUPPLIED"; _present=0; fi
printf "  the view's name, read from configuration: "
if [ -n "$VIEW" ]; then echo "$VIEW"
else echo "NOT SUPPLIED"; _present=0; fi
echo ""
if [ "$_present" = "0" ]; then
    cat <<'TXT'
  THE FEATURE IS NOT HERE. Phases 1 to 4 are described below and not run.
  Phase 5 runs anyway, and is the one assertion in this directory that is
  worth making today.

  Record this directory as what it is: a test criterion for an unbuilt
  phase, not a result.
TXT
fi

say "1. a foreign insert, the feature off"
cat <<'TXT'
  THE ASSERTION IS NOT "IT FAILS". A lost connection fails. The defect
  fails. Every build in the world fails this insert; the question is what
  the client is told:

    no SQLSTATE, connection gone   the defect, verbatim
    a PostgreSQL SQLSTATE          wrong: it collides with the database's
                                   own meanings, so a driver's error
                                   handling will mis-route it
    a vendor-class SQLSTATE        the fix

  And then, and only then, the message content: it must name THE ROW'S
  OWNER and THE SETTING TO TURN ON.
TXT
echo ""
if [ "$_present" = "0" ]; then
    echo "  not run - see phase 0."
elif [ -z "$FOREIGN" ]; then
    echo "  FOREIGN unset. Refusing to guess which key is foreign: a guess"
    echo "  that happens to pick an owned key makes this phase insert a row"
    echo "  successfully and report a pass for the control's reason."
else
    _o=$(try_sql "$H0" "insert into $TBL (shard_id, id, n) values ($FOREIGN, 1, 1)")
    echo "$_o" | sed 's/^/    /'
    echo ""
    echo "    verdict: $(verdict "$_o")"
    echo ""
    echo "    does it name the owner? grep the message above for a node"
    echo "    name or address. Does it name the setting? A message that"
    echo "    says 'not permitted' and stops is chapter 03's refusal"
    echo "    without the half that makes it useful."
fi

say "2. a foreign insert, the feature on - a DIFFERENT message"
cat <<'TXT'
  Same statement, same table, one configuration field apart, and the
  message must change: with the feature on it names THE VIEW TO WRITE
  THROUGH, not the setting to turn on.

  Why this is its own phase: telling an application to switch on a setting
  that is already on is worse than saying nothing. It sends the reader to
  check a thing that is correct, and the actual next action - write the view
  - goes unsaid. A test that checks only "the owner is named" passes with
  the wrong instruction in the message.
TXT
echo ""
if [ "$_present" = "0" ]; then
    echo "  not run - see phase 0."
else
    psql -X -q -h "$H0" -v tbl="$TBL" -v cfg="$CFG_ON" <<'SQL' >/dev/null 2>&1
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
    sleep 3
    _o=$(try_sql "$H0" "insert into $TBL (shard_id, id, n) values ($FOREIGN, 2, 2)")
    echo "$_o" | sed 's/^/    /'
    echo ""
    echo "    verdict: $(verdict "$_o")"
    echo ""
    echo "    the two messages from phases 1 and 2 must differ, and the"
    echo "    SQLSTATE may or may not - the chapter does not say whether"
    echo "    one code covers both cases or two. EITHER IS DEFENSIBLE AND"
    echo "    THE CHOICE SHOULD BE DELIBERATE: one code with two messages"
    echo "    is easier for a driver, two codes are easier for a test."
fi

say "3. an owned row, as the control"
echo "  \"anything on an owned row - as today.\" Without this the directory"
echo "  cannot tell a working refusal from a table that refuses everything:"
echo ""
_o=$(try_sql "$H0" "insert into $TBL (shard_id, id, n) values (1, 100, 100)")
if [ -z "$_o" ]; then echo "    accepted - the control holds"
else echo "$_o" | sed 's/^/    /'; echo "    verdict: $(verdict "$_o")"; fi
echo ""
echo "  A refusal here means shard_id = 1 is not owned by $H0 either, and"
echo "  phases 1 and 2 were measuring a table nobody can write."

say "4. update and delete - the one zero in this book that is correct"
cat <<'TXT'
  The chapter:

    updating or deleting a foreign row - MATCHES NOTHING: the row is not
    here, so no trigger fires [...] The design records it as "won't work
    anyway, by design" rather than inventing a partial behaviour.

  So the specified answer is UPDATE 0. This part of the book has spent three
  chapters on zeros that meant a mechanism never ran - chapter 23's
  "0 rounds, 0 rows checked", chapter 25's never-ran class, chapter 24's
  zero-row apply - and here a zero is right.

  WHICH MEANS THE TEST FOR IT IS INDISTINGUISHABLE FROM THE TEST FOR A
  BROKEN TRIGGER, unless the row's existence elsewhere is established:

    0 locally + present at the owner   correct, and the design's intent
    0 locally + absent everywhere      the row does not exist; the zero is
                                       about nothing and proves nothing
TXT
echo ""
if [ -z "$FOREIGN" ]; then
    echo "  FOREIGN unset - not run."
else
    echo "  local update and delete of a foreign key:"
    psql -X -q -h "$H0" \
         -c "update $TBL set n = 99 where shard_id = $FOREIGN and id = 1" \
        2>&1 | sed 's/^/    /'
    psql -X -q -h "$H0" \
         -c "delete from $TBL where shard_id = $FOREIGN and id = 1" \
        2>&1 | sed 's/^/    /'
    echo ""
    if [ -n "$OWNER_SQL" ]; then
        echo "  and the owners of that key, so the zero is about something:"
        # shellcheck disable=SC2059
        qt "$H0" "$(printf "$OWNER_SQL\n" "$FOREIGN")" | sed 's/^/    /'
    else
        echo "  OWNER_SQL unset, so whether the row exists at its owner is"
        echo "  unknown and the zeros above are uninterpretable. Reading"
        echo "  them as a pass is the mistake the phase is about."
    fi
    echo ""
    echo "  rows for that key, per node - the direct version of the same"
    echo "  question:"
    for h in $NODES; do
        printf "    %-14s %s\n" "$h" \
            "$(qt "$h" "select count(*) from $TBL where shard_id = $FOREIGN")"
    done
fi

say "5. the vendor class - the one thing worth checking today"
cat <<'TXT'
  "the fix is a code in a vendor class that cannot collide with the
  database's own."

  THIS IS CHECKABLE WITHOUT THE FEATURE, and it is the only assertion in
  this directory that is. PostgreSQL's own SQLSTATE classes are enumerable
  from its documentation and from the server itself; a code chosen for this
  refusal must be in none of them, and that is a property of the choice
  rather than of the implementation.

  The classes PostgreSQL defines, two characters each:
TXT
echo ""
qt "$H0" "select string_agg(distinct substr(t, 1, 2), ' ' order by substr(t, 1, 2))
            from (select unnest(array['00','01','02','03','08','09','0A','0B',
                                      '0F','0L','0P','0Z','20','21','22','23',
                                      '24','25','26','27','28','2B','2D','2F',
                                      '34','38','39','3B','3D','3F','40','42',
                                      '44','53','54','55','57','58','72','F0',
                                      'HV','P0','XX']) t) s" | fold -w 68 \
    | sed 's/^/    /'
echo ""
cat <<'TXT'
  That list is from PostgreSQL's appendix of error codes and is what a
  vendor code must avoid. Note 'P0' is PL/pgSQL's and 'XX' is internal
  error - both are tempting and both are taken.

  THE HONEST CAVEAT: this list is typed into this script from the
  documentation, not read from the server, because PostgreSQL exposes no
  catalogue of its own SQLSTATE classes. So the check is only as current as
  this file. A newer PostgreSQL that defines a new class would not be
  reflected here, and the collision it introduces would pass - which makes
  this a weaker check than it looks and is exactly the kind of thing this
  part of the book keeps asking to be said out loud.

  A stronger version pins the chosen code and asserts the server does not
  produce it for anything else, by running the suite and grepping every
  SQLSTATE it emits. That is a harness-level check and it is the right one.
TXT

say "what this directory is"
cat <<'TXT'
  An acceptance test for an implementation phase that does not exist,
  written from the chapter's own tabulated criteria. The chapter says the
  phases name their test criteria and no numbers exist; this is one of those
  criteria in runnable form, so that the phase landing has something to be
  run against on the day.

  The directory's single transferable finding, which does not depend on the
  feature at all:

    WHEN THE DEFECT AND THE FIX BOTH PRODUCE A FAILED STATEMENT, "IT MUST
    FAIL" IS NOT AN ASSERTION. Assert the SQLSTATE.
TXT
echo ""
echo "  cleanup: drop table $TBL and remove its configuration row."
echo ""
