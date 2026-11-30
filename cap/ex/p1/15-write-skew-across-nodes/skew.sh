#!/bin/sh
# 15-write-skew-across-nodes/skew.sh - G2-item, four times, with the cure.
#
# Illustrative: rounds 1 and 2 need one PostgreSQL; rounds 3 and 4 need a
# cluster of two or more nodes. Nothing here was run for the book. Hosts come
# from the environment - no host, key or path from anybody's cluster appears
# in this file.
#
# The chapter's finding, from the project's own published Jepsen results:
#
#   The histories are not serializable, and the project says so and says why.
#   The anomaly that stands is cross-node write skew - Elle's G2-item: two
#   transactions on two different nodes, each reading a row the other is
#   writing, both committing. Each read was correct when it happened; the pair
#   of them is not a serial order.
#
# and the sentence a reader is meant to carry away:
#
#   You may assume no lost update and no dirty or intermediate read; you may
#   not assume that a row you read is still true, on another node, by the time
#   you commit.
#
# Four rounds, and the order is the argument:
#
#   1  one node, REPEATABLE READ   -> the anomaly. Plain PostgreSQL does this.
#   2  one node, SERIALIZABLE      -> refused. SSI closes it, locally.
#   3  two nodes, SERIALIZABLE     -> the anomaly again. SSI is per-node.
#   4  two nodes, the CURE         -> refused, by a constraint on one row.
#
# Round 2 is in here because without it a reader could conclude the cluster
# is worse than PostgreSQL at something PostgreSQL also gets wrong by default.
# It is not: round 1 is PostgreSQL's own behaviour at the isolation level most
# applications actually run. What round 3 shows is that the one tool which
# fixes round 1 does not reach across nodes, because `SIREAD` predicate locks
# are held in the local lock table and nowhere else.
#
# Usage:
#   export NODES="host-a host-b"            # two or more for rounds 3 and 4
#   export PGDATABASE=... PGUSER=...
#   export CFG_TWO=...                      # from the operator tool
#   ./skew.sh

set -eu

here=$(dirname "$0")
: "${NODES:?set NODES to a space-separated list of hosts}"
: "${CFG_TWO:?set CFG_TWO from the operator tool, never hand-written}"

A=$(echo "$NODES" | awk '{print $1}')
B=$(echo "$NODES" | awk '{print $2}')
: "${B:?rounds 3 and 4 need at least two hosts in NODES}"

GAP=${GAP:-2}            # seconds between steps, so the overlap is real

say() { printf '\n== %s\n' "$*"; }

reset_all() {
  psql -X -h "$A" -v ON_ERROR_STOP=1 -f "$here/reset.sql" >/dev/null
  sleep 1
}

cover() {                # cover <label>
  printf '\n  %-24s %12s %12s\n' node predicate_shape one_row_shape
  for n in $NODES; do
    psql -X -At -h "$n" -F ' ' -c "
      select (select count(*) from on_call
               where shift = 'night' and on_call),
             (select on_call from shift_cover where shift = 'night')" | {
      read pred one
      printf '  %-24s %12s %12s\n' "$n" "$pred" "$one"
    }
  done
  printf '\n  %s\n' "$1"
}

# --------------------------------------------------------------------------
# The pair. Both transactions READ before either WRITES: that is what makes
# this G2-item rather than a lost update. Each one then writes a row the
# other read and did not write.
#
# pair <host-for-T1> <host-for-T2> <isolation> <shape>
# --------------------------------------------------------------------------
pair() {
  h1=$1; h2=$2; iso=$3; shape=$4

  work=$(mktemp -d)
  f1="$work/t1"; f2="$work/t2"
  mkfifo "$f1" "$f2"

  # ON_ERROR_STOP off throughout: a refusal is the expected result in two of
  # the four rounds, and stopping on it would discard the output that is the
  # whole point.
  ( psql -X -h "$h1" -v ON_ERROR_STOP=0 -f "$f1" 2>&1 | sed 's/^/  T1 | /' ) &
  p1=$!
  ( psql -X -h "$h2" -v ON_ERROR_STOP=0 -f "$f2" 2>&1 | sed 's/^/  T2 | /' ) &
  p2=$!
  exec 3>"$f1"
  exec 4>"$f2"
  t1() { printf '%s\n' "$*" >&3; }
  t2() { printf '%s\n' "$*" >&4; }

  t1 "\set VERBOSITY verbose"
  t2 "\set VERBOSITY verbose"
  t1 "begin isolation level $iso;"
  t2 "begin isolation level $iso;"
  sleep 1

  if [ "$shape" = predicate ]; then
    # Both read the PREDICATE. Two on call, so each concludes it may stand
    # down - and each conclusion was correct when it was reached.
    t1 "select count(*) as t1_sees_on_call from on_call where shift = 'night' and on_call;"
    t2 "select count(*) as t2_sees_on_call from on_call where shift = 'night' and on_call;"
    sleep "$GAP"
    t1 "update on_call set on_call = false, last_by = 'T1' where doctor = 'alice';"
    t2 "update on_call set on_call = false, last_by = 'T2' where doctor = 'bob';"
  else
    # The cure: the same decision, taken against ONE ROW that carries the
    # invariant. Both still read first, so the shape of the transaction is
    # unchanged - what changed is where the decision is held.
    t1 "select on_call as t1_sees_cover from shift_cover where shift = 'night';"
    t2 "select on_call as t2_sees_cover from shift_cover where shift = 'night';"
    sleep "$GAP"
    t1 "update shift_cover set on_call = on_call - 1, last_by = 'T1' where shift = 'night';"
    t2 "update shift_cover set on_call = on_call - 1, last_by = 'T2' where shift = 'night';"
  fi

  sleep "$GAP"
  t1 "\echo '-- T1 commits'"
  t1 "commit;"
  sleep 1
  t2 "\echo '-- T2 commits'"
  t2 "commit;"
  sleep "$GAP"

  exec 3>&-
  exec 4>&-
  wait "$p1" 2>/dev/null || true
  wait "$p2" 2>/dev/null || true
  rm -rf "$work"
}

# --------------------------------------------------------------------------

say "setup, on $A"
psql -X -h "$A" -v ON_ERROR_STOP=1 -v two="$CFG_TWO" -f "$here/setup.sql"

say "ROUND 1: one node ($A), REPEATABLE READ, predicate shape"
echo "   Expect BOTH to commit, and the night shift to end up with 0 on call."
echo "   This is plain PostgreSQL. Nothing about the cluster is on trial here."
reset_all
pair "$A" "$A" "repeatable read" predicate
cover "0 in the predicate column is the anomaly, and it is PostgreSQL's."

say "ROUND 2: one node ($A), SERIALIZABLE, predicate shape"
echo "   Expect ONE commit to fail with 40001. SSI tracks the read set in the"
echo "   local lock table and detects the dangerous structure at commit."
reset_all
pair "$A" "$A" serializable predicate
cover "1 in the predicate column: SSI refused one of the two."

say "ROUND 3: two nodes ($A and $B), SERIALIZABLE, predicate shape"
echo "   Expect BOTH to commit again, and 0 on call on every node."
echo "   This is the published finding - Elle's G2-item, cross-node."
reset_all
pair "$A" "$B" serializable predicate
cover "0 again, at SERIALIZABLE, on two nodes. That is the standing anomaly."

say "ROUND 4: two nodes ($A and $B), the cure - one row, one constraint"
echo "   Expect ONE refusal: 40409 if the conflict is caught as a sequential"
echo "   consistency conflict on the same row, 23514 if both decrements are"
echo "   applied in order and the CHECK refuses the second, 40001 if local SSI"
echo "   gets there first. Any of the three is the cure working."
reset_all
pair "$A" "$B" serializable one_row
cover "1 in the one_row column: the constraint held the decision, not a read."

cat <<'MSG'

== how to read the four rounds

Round 1 and round 3 produce the SAME broken state by different routes, and
that is the useful comparison. Round 1 is what PostgreSQL does at the
isolation level most applications run at; round 3 is what the cluster does at
the strongest level it offers. The difference between them is not behaviour,
it is that one has a local fix available and the other does not.

Round 2 is that local fix. It works, and it works for a reason that does not
cross a network: SERIALIZABLE in PostgreSQL tracks what a transaction read as
SIREAD locks in that backend's lock table, and compares them at commit
against what has committed since. Those locks exist on one node. A node has
no record of what a transaction on another node read, so nothing on either
node can see the dangerous structure that spans them. Closing it would mean
shipping read sets - which the chapter says is not the goal and is not
planned, and the honest reason is cost: the read set of a reporting query can
be larger than the write set of everything else in the system.

Round 4 is the chapter's rule, applied: "the thing that has to hold the
decision is a constraint in the database - evaluated at commit, on the node
that holds the row - or the two rows must be written in one transaction at a
level that makes both their nodes parties to it. What must not hold the
decision is the value the transaction read."

Both transactions in round 4 still read before they write. Nothing was done
about the read, and nothing needed to be. What changed is that the decision
rests on `on_call >= min_cover` evaluated where the row lives, and the second
transaction's attempt to break it is refused there - by whichever of the three
mechanisms gets to it first, which is why three error codes are named above
instead of a prediction.

== if a round comes out differently

  * Round 1 refusing: the two transactions did not overlap. Raise GAP and
    run it again.
  * Round 3 REFUSING is a stronger result than the project publishes. It
    would mean something caught a cross-node read-write conflict, and the
    thing to do is keep the full output of both sessions, note the error
    code, and check it against the Jepsen report rather than assume the
    report is wrong - most likely the two transactions overlapped on one row
    somewhere this script did not intend.
  * Round 4 letting both through, so the one_row column reads 0: that is
    either a CHECK that is not there (look at `\d shift_cover`) or a sequential
    consistency level in CFG_TWO that does not put both nodes in the commit.
    The second is the interesting one, and chapter 16 is where the levels and
    what each buys are set out.
MSG
