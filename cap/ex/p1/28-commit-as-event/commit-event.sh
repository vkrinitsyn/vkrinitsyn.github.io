#!/bin/sh
# 28-commit-as-event/commit-event.sh - the sum of the per-node streams is the
# assertion, and a failed send cannot be seen from the write path at all.
#
# Illustrative: needs a cluster and four destinations. NOT RUN. No output is
# shown anywhere in this directory, because the authoring machine has no
# cluster, no analytical store, no object store and no etcd client.
#
# The mechanism:
#
#   A table declares what should happen when one of its rows commits, and the
#   cluster dispatches it. NO POLLING, no external change-capture process, no
#   second copy of the schema to keep in step with the first.
#
#   Four fields on the table's configuration row name four destinations: A
#   STORED FUNCTION, THE KEY-VALUE SURFACE, A QUEUE, AND THE ANALYTICAL
#   STORE. They fire on rows THIS NODE HAS LOCALLY COMMITTED, which matters
#   more than it looks: the shard rule of chapter 21 and the zone rule of
#   chapter 20 have already decided what this node holds, SO A SINK SEES A
#   CORRECTLY FILTERED STREAM WITHOUT KNOWING THAT EITHER RULE EXISTS.
#
# FINDING 1: "LOCALLY COMMITTED" MAKES THE ASSERTION A SUM, NOT A PRESENCE.
#
#   On a sharded table each row is committed on its owners and nowhere else,
#   so no single node's stream is the table. The checkable claim is:
#
#     sum over nodes of (rows that node's sink emitted) == total rows,
#     each row exactly once
#
#   and the two failure modes sit on either side of it:
#
#     a sink that fired on every node    N times too many, and EVERY ROW IS
#                                        PRESENT - so a test that checks
#                                        "did row 42 arrive" passes
#     a sink that fired on the leader    far too few, and every row that IS
#       only                             there is correct - so a test that
#                                        samples passes
#
#   Both pass a presence check. Only the sum and the per-row count catch
#   them, and the duplicate case is the one that matters because the chapter
#   says an insert and an update BOTH APPEND: duplicates are
#   indistinguishable from updates on the analytical side by construction.
#
# FINDING 2: A FAILED SEND IS INVISIBLE FROM THE WRITE PATH, BY DESIGN.
#
#   A failed send is logged and is NEVER FATAL - by the time it runs, the
#   cluster transaction has already committed. [...] the write path cannot
#   be allowed to fail because a destination did, WHICH ALSO MEANS A
#   DESTINATION CAN SILENTLY FALL BEHIND THE TRUTH.
#
#   So no assertion about a sink can be made at the writing session. Break
#   the destination and the insert still succeeds, with no warning and no
#   notice. The ONLY evidence is a log line - which sends this directly to
#   ex/p1/25-log-on-change/, because a log line below the production level
#   is no evidence at all, and this is exactly the kind of once-per-operation
#   result that section is about.
#
# FINDING 3: THE DELETE NOT TRAVELLING IS CORRECT, AND LOOKS LIKE CHAPTER
# 26'S WORST BUG.
#
#   An insert and an update both APPEND a row, so a table that needs only
#   the latest version needs the right engine on the analytical side to
#   collapse them. A DELETE AND A TRUNCATE DO NOT TRAVEL AT ALL, because
#   there is nothing to append.
#
#   ex/p1/26-dictionary-down/ phase 5 calls a lost delete the worst of the
#   three changes, because a stale row cannot be found by comparing against
#   the authoritative side. Here the same outcome is the SPECIFICATION. The
#   test must assert the absence of travel, and a reader must not read that
#   phase against the other one without noticing which is which.
#
# Phases:
#   1  the four fields, and which destinations this lab actually has
#   2  one insert, and where it arrives
#   3  the sum over nodes - the assertion
#   4  an update: appended, not replaced
#   5  a delete and a truncate: must NOT travel
#   6  a broken destination: the write must still succeed
#   7  what a consumer can never learn from here
#
# Environment:
#
#   NODES    every node, space separated
#   TBL      a sharded table (created and dropped)
#   CFG_SINKS  an encoded CfgTabl naming the destinations. The chapter says
#              four fields name them and chapter 16 shows the row as base64;
#              NO FIELD LAYOUT IS PRINTED, so this comes from the operator
#              tool.
#
# One per destination, each optional - a run with none of them settles
# nothing, and the script says so rather than passing:
#
#   OLAP_SQL    a query against the analytical store returning the rows it
#               holds for this table. The chapter says rows are posted as
#               row-per-line JSON over HTTP; no schema is printed.
#   KV_CMD      a command listing keys under the queue prefix, with %s for
#               the prefix. The surface is the etcd protocol on its own
#               port, so an ordinary etcd client is the right tool - which
#               is the chapter's point about a standard interface.
#   FN_SQL      a query returning what the stored function recorded.
#   BREAK_CMD / FIX_CMD   make a destination unreachable and restore it,
#                         for phase 6.
#
#   NODES="a b c" TBL=events CFG_SINKS=... OLAP_SQL="..." ./commit-event.sh
#
# WARNING. Phase 5 truncates the table. Phase 6 breaks a destination on
# purpose and restores it with FIX_CMD; an interrupted run leaves it broken.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to a sharded table name}"
: "${CFG_SINKS:?set CFG_SINKS - this book prints no field layout for CfgTabl}"
OLAP_SQL="${OLAP_SQL:-}"
KV_CMD="${KV_CMD:-}"
FN_SQL="${FN_SQL:-}"
BREAK_CMD="${BREAK_CMD:-}"
FIX_CMD="${FIX_CMD:-}"
SETTLE="${SETTLE:-5}"

H0="$(echo "$NODES" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

olap_rows() {
    [ -z "$OLAP_SQL" ] && { echo "?"; return; }
    psql -X -q -A -t -c "$OLAP_SQL" 2>/dev/null || echo "?"
}

say "0. which destinations this lab has"
_have=0
for v in "OLAP_SQL=$OLAP_SQL" "KV_CMD=$KV_CMD" "FN_SQL=$FN_SQL"; do
    printf "  %-12s %s\n" "${v%%=*}" \
        "$([ -n "${v#*=}" ] && { echo available; _have=1; } || echo "not configured")"
done
if [ "$_have" = "0" ]; then
    cat <<'TXT'

  NO DESTINATION IS READABLE. Every assertion in this directory is made at a
  destination, because finding 2 says the write path cannot see a sink's
  failure. A run from here would observe four successful inserts and nothing
  else, and reading that as a pass is the counted no-op of
  ex/p1/25-counted-no-op/ applied to a whole directory.

  Stopping. Configure at least one destination.
TXT
    exit 1
fi

say "1. the configuration row that names them"
psql -X -q -h "$H0" <<SQL 2>&1 | sed 's/^/    /'
drop table if exists $TBL;
create table $TBL (shard_id int, id bigint, n int, primary key (shard_id, id));
SQL
psql -X -q -h "$H0" -v tbl="$TBL" -v cfg="$CFG_SINKS" <<'SQL' 2>&1 | sed 's/^/    /'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
sleep "$SETTLE"
echo ""
echo "  The chapter's point about this row, which is worth stating because"
echo "  it is what the four fields replace: no polling, no external"
echo "  change-capture process, and NO SECOND COPY OF THE SCHEMA TO KEEP IN"
echo "  STEP WITH THE FIRST. A sink that drifts from the schema is the"
echo "  failure this design cannot have, because there is only one schema."

say "2. one insert, and where it arrives"
psql -X -q -h "$H0" -c "insert into $TBL values (1, 1, 10)" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
echo "    analytical store rows: $(olap_rows)"
if [ -n "$KV_CMD" ]; then
    echo "    key-value surface:"
    # shellcheck disable=SC2059
    printf "$KV_CMD\n" "/$TBL/" | sh 2>&1 | head -5 | sed 's/^/      /'
fi
if [ -n "$FN_SQL" ]; then
    echo "    stored function recorded: $(qt "$H0" "$FN_SQL")"
fi

say "3. the sum over nodes - the assertion"
echo "  Writing one row per node, each a different shard key, so every node"
echo "  commits something locally:"
_i=0
for h in $NODES; do
    _i=$((_i + 1))
    printf "    %-14s " "$h"
    _r=$(psql -X -q -A -t -h "$h" \
         -c "insert into $TBL values ($_i, 100, $_i)" 2>&1)
    [ -z "$_r" ] && echo "accepted" || echo "$(echo "$_r" | head -1 | cut -c1-45)"
done
sleep "$SETTLE"
echo ""
echo "  rows in the table, per node (the transactional truth):"
_total=0
for h in $NODES; do
    _c=$(qt "$h" "select count(*) from $TBL")
    printf "    %-14s %s\n" "$h" "${_c:-x}"
done
echo ""
echo "  distinct rows in the table, cluster-wide:"
qt "$H0" "select count(distinct (shard_id, id)) from $TBL" | sed 's/^/    /'
echo "  rows in the analytical store: $(olap_rows)"
echo ""
cat <<'TXT'
  THE THREE READINGS:

    store count == distinct rows         correct. Each row was emitted by
                                         exactly the node(s) that committed
                                         it, once.
    store count == rows summed over      every holder emitted. On a
      all nodes (higher)                 replicated table that is N copies
                                         of each row, and because an insert
                                         and an update BOTH APPEND, the
                                         analytical side cannot tell those
                                         duplicates from updates.
    store count much lower               some nodes are not emitting - which
                                         may be the node-level feeder switch
                                         working exactly as designed. See
                                         ex/p1/28-one-feeder/, and do not
                                         call this a defect without checking
                                         the switch first.

  THE THIRD READING IS WHY THIS DIRECTORY AND 28-one-feeder MUST BE RUN AND
  READ TOGETHER. In isolation, each one's pass is the other's failure.
TXT

say "4. an update: appended, not replaced"
_before=$(olap_rows)
psql -X -q -h "$H0" -c "update $TBL set n = 999 where shard_id = 1 and id = 1" \
    2>&1 | sed 's/^/    /'
sleep "$SETTLE"
_after=$(olap_rows)
echo "    store rows before: $_before    after: $_after"
echo ""
cat <<'TXT'
  The count must GO UP. An update appends; it does not replace.

  "so a table that needs only the latest version needs the right engine on
  the analytical side to collapse them" - which is a requirement placed on
  the destination, not on the cluster, and the only thing the cluster can be
  tested for is that it appended.

  A count that stayed the same means something is collapsing rows, and that
  something is NOT the cluster. Worth knowing which engine is in the lab
  before reading this phase at all.
TXT

say "5. a delete and a truncate: must NOT travel"
_before=$(olap_rows)
psql -X -q -h "$H0" -c "delete from $TBL where shard_id = 1 and id = 1" \
    2>&1 | sed 's/^/    /'
sleep "$SETTLE"
echo "    store rows after the delete: $(olap_rows)   (was $_before)"
_before=$(olap_rows)
psql -X -q -h "$H0" -c "truncate $TBL" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
echo "    store rows after the truncate: $(olap_rows)   (was $_before)"
echo ""
cat <<'TXT'
  UNCHANGED IS THE PASS, both times. "A delete and a truncate do not travel
  at all, because there is nothing to append."

  AND READ THIS BESIDE ex/p1/26-dictionary-down/ PHASE 5, which calls a lost
  delete the worst of three failures - because a stale row cannot be found
  by comparing against the authoritative side. Here that same outcome is the
  specification, and the consequence is stated by the chapter rather than
  hidden:

    the analytical side ACCUMULATES ROWS THE TRANSACTIONAL SIDE NO LONGER
    HAS. That is an application's problem BY DESIGN, and the design says so.

  Two directories, the same observation, opposite verdicts. The difference
  is entirely in what was promised, which is the only thing that ever makes
  an absence a defect.
TXT

say "6. a broken destination: the write must still succeed"
if [ -z "$BREAK_CMD" ]; then
    cat <<'TXT'
  skipped - needs BREAK_CMD, because this phase has to make a destination
  unreachable.

  What a run would show, and it is three assertions of which only the first
  is easy:

    1  the insert SUCCEEDS. "A failed send is logged and is never fatal."
    2  the row never arrives at the destination.
    3  SOMETHING SAYS SO. This is the whole difficulty: assertion 1 and
       assertion 2 together describe both a working design AND a silently
       broken sink, and only a log line separates them.

  Which makes this phase a dependency on ex/p1/25-log-on-change/: a
  once-per-operation result logged below the level production runs at is no
  evidence at all, and a failed send is exactly that kind of result. If the
  log is silent, this phase cannot distinguish "the sink reported its
  failure" from "the sink failed silently", and the second is the one the
  chapter admits is a worse gap than the loss itself.
TXT
else
    echo "  breaking the destination:"
    # shellcheck disable=SC2059
    printf "$BREAK_CMD\n" | sh 2>&1 | sed 's/^/    /'
    _before=$(olap_rows)
    printf "  the insert, against a broken destination: "
    _r=$(psql -X -q -A -t -h "$H0" -c "insert into $TBL values (1, 2, 20)" 2>&1)
    [ -z "$_r" ] && echo "SUCCEEDED - correct" || echo "FAILED: $_r"
    sleep "$SETTLE"
    echo "  store rows: $(olap_rows)   (was $_before)"
    echo ""
    echo "  now look in the node's log for the failed send. If nothing is"
    echo "  there at the production level, assertion 3 FAILS and the two"
    echo "  passes above are worth nothing."
    [ -n "$FIX_CMD" ] && { echo "  restoring:"; printf "$FIX_CMD\n" | sh 2>&1 | sed 's/^/    /'; }
fi

say "7. what a consumer can never learn from here"
cat <<'TXT'
  The chapter's own list of what this design does not provide, which is the
  honest frame for every pass above:

    the dropping queue is CORRECT AND LOSSY. Bounding it is the right
    decision, and the consequence is that rows are discarded under
    pressure. THIS CHAPTER CANNOT TELL YOU HOW A CONSUMER LEARNS THAT
    HAPPENED, WHICH IS A WORSE GAP THAN THE LOSS ITSELF.

    An analytical copy is OUTSIDE EVERY GUARANTEE IN THIS PART. The
    reconciliation of chapter 23 does not check it, the commit levels of
    chapter 16 do not cover it, and deletes never travel.

  So no phase here can be turned into a monitoring check that says "the
  analytical store is correct", because there is no definition of correct to
  check against. What CAN be monitored is the sum in phase 3, read against
  the feeder switch, with the understanding that a shortfall has at least
  three innocent explanations and one guilty one.

  The queue's drop behaviour is ex/p1/28-one-feeder/'s phase. It is the
  single most useful measurement in the chapter and the least covered.
TXT

say "cleanup"
echo "  drop table $TBL, remove its configuration row, and clear whatever"
echo "  this left in the analytical store and under the queue prefix - the"
echo "  cluster will not, because a delete does not travel."
echo ""
