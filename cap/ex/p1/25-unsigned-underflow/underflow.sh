#!/bin/sh
# 25-unsigned-underflow/underflow.sh - the twenty-digit requirement, and the
# two separate defects behind it.
#
# Illustrative: needs a cluster with zones. NOT RUN. No output is shown
# anywhere in this directory, because the authoring machine has no cluster.
#
# The first row of the chapter's table of nine:
#
#   Commit threshold against scope | presented as EVERY SCOPED WRITE ABORTS,
#   CITING A TWENTY-DIGIT NODE REQUIREMENT | root cause: THE THRESHOLD COUNTED
#   AGAINST THE CLUSTER WHILE THE PARTY WAS FILTERED BY SCOPE, and an unsigned
#   subtraction went below zero | correctness
#
# And the sentence the chapter gives it, which is the one to keep:
#
#   it is the most honest error message in the table: AN UNSIGNED COUNT THAT
#   GOES BELOW ZERO DOES NOT REPORT A NEGATIVE NUMBER, IT REPORTS AN ENORMOUS
#   ONE, and an enormous number in an error message is a subtraction that
#   should have been checked.
#
# THERE ARE TWO DEFECTS HERE AND THEY FAIL SEPARATELY. This is the whole
# reason the directory exists, because fixing the cheap one looks like a fix:
#
#   the arithmetic  an unsigned subtraction with no floor. Fixing it makes the
#                   message sane: "needs 4, has 2". The write STILL ABORTS.
#
#   the denominator chapter 19's: the threshold was counted against the whole
#                   cluster while the party was filtered by scope. Fixing it
#                   makes the write SUCCEED, which is the actual requirement.
#
# So phase 4 asserts the message is sane AND phase 5 asserts the write is
# accepted, and a run that passes 4 and fails 5 is the trap this chapter's
# second question is about: IS IT MEASURING THE THING IT NAMES? A test that
# only greps for a big number passes on a build that cannot write at all.
#
# Phases:
#   1  the arithmetic, locally, so the expected digit string is derived and
#      not a magic constant
#   2  the estate: which nodes are in which zone, and how big the party is
#   3  a scoped table with a threshold that the scope cannot satisfy
#   4  the write, and the message - defect one
#   5  the write, accepted or not - defect two
#   6  a threshold sweep across the scope boundary, which localises the
#      denominator rather than asserting about it
#   7  the general form: no message anywhere should carry a number this size
#
# Environment:
#
#   NODES    every node, space separated
#   TBL      the table (created and dropped)
#   ZONE     the zone to scope the table to
#   SETTLE   seconds after a write, default 3
#
# Required, because this book prints encoded configuration and no field names:
#
#   CFG_SCOPED   an encoded CfgTabl for a table scoped to $ZONE with a commit
#                threshold the scope CANNOT satisfy - the defect's conditions.
#                Chapter 16 shows these as base64 protocol buffers, like
#                CggSAhACGgIQAQ==, and chapters 19 and 20 describe the
#                threshold and the scope; NO FIELD LAYOUT IS PRINTED, so this
#                comes from the operator tool.
#
#   CFG_SWEEP    a command that encodes a rule for threshold N scoped to
#                $ZONE, with %d for N. Phase 6 is skipped without it. Phase 6
#                is the most informative phase and also the one that needs
#                the operator tool in a loop.
#
# Optional:
#
#   ZONE_SQL     SQL listing node and zone as the cluster sees it. Without
#                it phase 2 asks the operator to state the party size in
#                PARTY, because a threshold is only meaningful against a
#                known denominator - which is the entire subject.
#   PARTY        the number of nodes in $ZONE, if ZONE_SQL is not available.
#
#   NODES="a b c d e f" TBL=scoped ZONE=z1 PARTY=2 CFG_SCOPED=... ./underflow.sh
#
# WARNING. Phase 3 writes a configuration row that makes a table unwritable on
# purpose. It is removed at the end of a complete run; if interrupted, remove
# it by hand or that table stays refused.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name}"
: "${ZONE:?set ZONE to the zone to scope the table to}"
: "${CFG_SCOPED:?set CFG_SCOPED - this book prints no field layout for CfgTabl}"
SETTLE="${SETTLE:-3}"
CFG_SWEEP="${CFG_SWEEP:-}"
ZONE_SQL="${ZONE_SQL:-}"
PARTY="${PARTY:-}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"

say() { echo ""; echo "=== $*"; }

qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

set_rule() {
    psql -X -q -h "$HOME_NODE" -v tbl="$TBL" -v cfg="$1" <<'SQL' 2>&1 | sed 's/^/    /'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
}

clear_rule() {
    psql -X -q -h "$HOME_NODE" -v tbl="$TBL" <<'SQL' >/dev/null 2>&1
delete from public.yt_config
 where module = 'A'
   and name = '.' || current_database() || '.public.' || :'tbl';
SQL
}

say "1. the arithmetic, so the signature is derived rather than guessed"
# Derive the wrap values locally. This is plain numeric arithmetic in
# PostgreSQL, not a product call - the point is to produce the digit strings
# the error message would contain, so the grep below is not a magic constant.
U64=$(qt "$HOME_NODE" "select (2::numeric ^ 64)::numeric(21,0)")
U64=${U64:-18446744073709551616}
echo "  2^64 = $U64"
echo ""
echo "  An unsigned 64-bit count of 'how many more nodes do I need' is"
echo "  computed as required - present. When present exceeds required the"
echo "  result does not go negative, it wraps:"
echo ""
for d in 1 2 3 4; do
    _v=$(qt "$HOME_NODE" "select ($U64 - $d)::numeric(21,0)")
    printf "    present - required = -%-2d  reported as  %s  (%d digits)\n" \
        "$d" "${_v:-?}" "$(printf '%s' "${_v:-}" | wc -c | tr -d ' ')"
done
echo ""
cat <<'TXT'
  TWENTY DIGITS, and the chapter's observation is that this is the most
  honest message of the nine: it could not possibly be a real node count, so
  it names its own cause. Compare the other eight, which presented as zeros,
  as silence, or as nothing at all.

  A useful consequence: THE SIGNATURE IS GREPPABLE. Any error message
  carrying a run of 19 or 20 digits in this range is an unchecked
  subtraction, whatever subsystem produced it. Phase 7 makes that a rule.
TXT

say "2. the estate, and the denominator"
echo "nodes: $NODES"
echo "scope: zone $ZONE"
if [ -n "$ZONE_SQL" ]; then
    echo ""
    echo "  node and zone, as the cluster reports it:"
    qt "$HOME_NODE" "$ZONE_SQL" | sed 's/^/    /'
    PARTY=$(qt "$HOME_NODE" "$ZONE_SQL" | grep -c "|$ZONE\$" 2>/dev/null || echo "")
fi
if [ -z "$PARTY" ]; then
    echo ""
    echo "  PARTY is unset and ZONE_SQL gave nothing. Set PARTY to the number"
    echo "  of nodes in $ZONE. A threshold has no meaning without the"
    echo "  denominator it counts against, and the denominator being the wrong"
    echo "  one IS THIS DEFECT - so the script will not guess it."
    exit 1
fi
_total=$(echo "$NODES" | wc -w | tr -d ' ')
echo ""
echo "  cluster size: $_total"
echo "  party in $ZONE: $PARTY"
echo ""
cat <<TXT
  The two denominators, and the gap between them is the whole bug:

    counted against the cluster   a majority is $(( _total / 2 + 1 )) of $_total
    counted against the scope     a majority is $(( PARTY / 2 + 1 )) of $PARTY

  On the unfixed build the threshold used the first and the party used the
  second, so a scoped write needed more acknowledgements than there were
  nodes able to give one. The subtraction then underflowed, which is how a
  denominator mistake arrived as a twenty-digit number.
TXT
if [ "$PARTY" -ge "$(( _total / 2 + 1 ))" ]; then
    echo ""
    echo "  WARNING: the party in $ZONE can satisfy a cluster majority on its"
    echo "  own, so this zone cannot reproduce the defect. Pick a smaller"
    echo "  zone, or the run below will pass for the wrong reason - which is"
    echo "  a counted no-op, the subject of ex/p1/25-counted-no-op/."
fi

say "3. the scoped table, with a threshold its scope cannot satisfy"
psql -X -q -h "$HOME_NODE" <<SQL 2>&1 | sed 's/^/    /'
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL
set_rule "$CFG_SCOPED"
sleep "$SETTLE"
echo ""
echo "  rule in force. Chapter 19's three enforcement points mean this has to"
echo "  be read as effective rather than as written - see phase 6."

say "4. defect one: the message"
ERR=$(psql -X -q -A -t -h "$HOME_NODE" \
      -c "insert into $TBL (id, n) values (1, 1)" 2>&1)
if [ -z "$ERR" ]; then
    echo "  the write was ACCEPTED, so there is no message to inspect."
    echo "  Phase 5 is the phase that matters on this build. Skipping to it."
    BIG=""
else
    echo "$ERR" | sed 's/^/    /'
    echo ""
    BIG=$(echo "$ERR" | grep -oE '[0-9]{15,}' | head -1)
    if [ -n "$BIG" ]; then
        echo "  TWENTY-DIGIT SIGNATURE FOUND: $BIG"
        echo "  ($(printf '%s' "$BIG" | wc -c | tr -d ' ') digits)"
        echo ""
        echo "  The unsigned subtraction is unfloored. This is the defect as"
        echo "  it presented, and it is the easy half."
    else
        echo "  no enormous number in the message, so the arithmetic is"
        echo "  floored. DO NOT RECORD THIS AS A PASS FOR THE DEFECT - the"
        echo "  write still aborted, and a sane refusal is still a refusal."
        echo "  Phase 5 is the one that decides."
    fi
fi

say "5. defect two: whether the write is accepted at all"
cat <<'TXT'
  This is the assertion that matters, and it is a different one from phase 4.
  The chapter's root cause has two clauses joined by "and":

    the threshold counted against the cluster while the party was filtered by
    scope, AND an unsigned subtraction went below zero

  Fixing the second clause produces a correct error message about an
  incorrect requirement. The requirement is the defect.
TXT
echo ""
_r=$(psql -X -q -A -t -h "$HOME_NODE" \
     -c "insert into $TBL (id, n) values (2, 2)" 2>&1)
if [ -z "$_r" ]; then
    echo "    ACCEPTED - the threshold is being counted against the scope."
    sleep "$SETTLE"
    echo ""
    echo "    and where it landed, which is chapter 20's zone rule and the"
    echo "    reason acceptance alone is not enough:"
    for h in $NODES; do
        printf "      %-18s %s\n" "$h" \
            "$(qt "$h" "select count(*) from $TBL where id = 2")"
    done
    echo ""
    echo "    Rows inside $ZONE and nowhere else is the full pass. Rows"
    echo "    everywhere means the scope is not being applied, and then the"
    echo "    acceptance proves nothing about the threshold."
else
    echo "$_r" | sed 's/^/    /'
    echo ""
    if [ -n "$BIG" ]; then
        echo "    REFUSED, with the twenty-digit number. Both defects present."
    else
        echo "    REFUSED, with a sane message. THIS IS THE TRAP: the"
        echo "    arithmetic has been fixed and the denominator has not. A"
        echo "    test that greps for a big number now passes, and every"
        echo "    scoped write still aborts."
        echo ""
        echo "    Chapter 25's second question, exactly: before trusting a"
        echo "    failing test, is it measuring the thing it names? Here it"
        echo "    is the reverse - before trusting a PASSING one."
    fi
fi

say "6. the threshold sweep, which localises rather than asserts"
if [ -z "$CFG_SWEEP" ]; then
    cat <<TXT
  skipped - needs CFG_SWEEP, because every threshold is a separate encoded
  rule and this book prints no field layout.

  What a run would do: set the threshold to 1, 2, ... up to the cluster size,
  writing once at each, and record where acceptance stops.

    stops after $PARTY            correct. The denominator is the scope.
    stops after $(( _total / 2 + 1 ))            the cluster majority. Chapter 19's denominator
                      bug, still present, now with a readable message.
    stops after $_total            the whole cluster is the denominator.
    never stops       the threshold is not being enforced at all, which is
                      a different and worse finding than the one this
                      directory is about.

  A sweep says WHICH denominator is in use. Phases 4 and 5 only say whether
  one particular threshold works, and chapter 19's three enforcement points
  are the reason that is not the same thing: a rule can hold at one point and
  not another, and a single threshold may cross only one of them.
TXT
else
    _i=1
    while [ "$_i" -le "$_total" ]; do
        # shellcheck disable=SC2059
        _cfg=$(printf "$CFG_SWEEP\n" "$_i" | sh)
        set_rule "$_cfg" >/dev/null 2>&1
        sleep "$SETTLE"
        _r=$(psql -X -q -A -t -h "$HOME_NODE" \
             -c "insert into $TBL (id, n) values (100 + $_i, $_i)" 2>&1)
        _b=$(echo "$_r" | grep -oE '[0-9]{15,}' | head -1)
        if [ -z "$_r" ]; then
            printf "    threshold %-3d accepted\n" "$_i"
        elif [ -n "$_b" ]; then
            printf "    threshold %-3d REFUSED, twenty-digit: %s\n" "$_i" "$_b"
        else
            printf "    threshold %-3d refused: %s\n" "$_i" \
                "$(echo "$_r" | head -1 | cut -c1-50)"
        fi
        _i=$((_i + 1))
    done
    echo ""
    echo "  Read where acceptance stops against the table in the skip branch"
    echo "  above. The boundary is the denominator, and it is the only phase"
    echo "  here that reports it rather than inferring it."
fi

say "7. the general form, which outlives this defect"
cat <<'TXT'
  The specific bug is fixed and will not come back in this subsystem. The
  class will, somewhere else, so the rule is worth more than the test:

    NO ERROR MESSAGE SHOULD EVER CONTAIN A NUMBER NEAR 2^64.

  It costs one grep over a run's whole log output, it needs no knowledge of
  any subsystem, and it finds every unfloored unsigned subtraction in the
  product rather than this one. The chapter's own phrasing is the
  justification: an enormous number in an error message IS a subtraction that
  should have been checked - not evidence of one, but the thing itself.

  As a check over a log file:

    grep -nE '[0-9]{18,20}' run.log

  Three honest caveats, because a check that cries wolf gets switched off:
  identifiers, nanosecond timestamps and hashes are all long digit runs. The
  narrow version matches the wrap range specifically - 184467440737095516xx
  and its near neighbours - and misses underflows of smaller unsigned types,
  which report 4294967295 and 65535 and read like plausible numbers. THOSE
  ARE THE DANGEROUS ONES, and they are not greppable at all. Only the u64
  case is kind enough to be obvious, which is the chapter's point about this
  being the most honest of the nine.
TXT

say "cleanup"
clear_rule
echo "  configuration row removed. Drop table $TBL when finished, and check"
echo "  that no row for it survives in public.yt_config on any node."
echo ""
