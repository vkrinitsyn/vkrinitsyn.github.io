#!/bin/sh
# 28-one-feeder/one-feeder.sh - one feeder is right for a replicated table and
# wrong for a sharded one, and the chapter does not say so.
#
# Illustrative: needs a cluster and a readable analytical store. NOT RUN. No
# output is shown anywhere in this directory, because the authoring machine
# has neither.
#
# The switch:
#
#   A NODE-LEVEL SWITCH decides whether this node feeds the analytical store,
#   SO ONE NODE CAN BE DESIGNATED THE FEEDER rather than every node
#   duplicating the same write.
#
# THE FINDING, and it is an inference the chapter leaves to the reader:
#
#   "Rather than every node duplicating the same write" is only true WHEN
#   MORE THAN ONE NODE HOLDS THE ROW. Put that beside the previous section's
#   sentence -
#
#     They fire on rows THIS NODE HAS LOCALLY COMMITTED
#
#   - and the two combine into something neither says alone:
#
#     REPLICATED TABLE, every node feeding    N copies of each row. The
#                                             switch is the fix.
#     REPLICATED TABLE, one feeder            exactly one copy. Correct.
#     SHARDED TABLE, every node feeding       exactly one copy of each row,
#                                             because each row is committed
#                                             on its owners only. ALREADY
#                                             CORRECT WITHOUT THE SWITCH.
#     SHARDED TABLE, one feeder               ONLY THAT NODE'S SHARD REACHES
#                                             THE STORE. The rest of the
#                                             table is silently absent.
#
#   The fourth row is the finding. Designating one feeder is the documented
#   advice and it is a data-loss configuration on a sharded table - and
#   nothing reports it, because every row that does arrive is correct and
#   the analytical side has no idea how many it should have.
#
#   This is why ex/p1/28-commit-as-event/ phase 3 and this directory cannot
#   be read apart: a low count there is EITHER this configuration working as
#   designed OR this configuration quietly dropping most of the table, and
#   the table's placement rule is the only thing that decides which.
#
# THE SECOND SUBJECT: THE QUEUE THAT DROPS.
#
#   Committed rows are queued for the analytical store, and that queue is
#   BOUNDED AT TEN THOUSAND ROWS AND DROPS RATHER THAN GROWS. A sink that
#   grew would eventually apply back-pressure to the transactional path,
#   which is the thing the sink exists to stay out of.
#
#   And the chapter's own verdict on the gap:
#
#     the dropping queue is CORRECT AND LOSSY. [...] THIS CHAPTER CANNOT
#     TELL YOU HOW A CONSUMER LEARNS THAT HAPPENED, WHICH IS A WORSE GAP
#     THAN THE LOSS ITSELF.
#
#   So phase 5 does the only thing that can be done: overrun the queue,
#   measure the shortfall, and then look for any signal of it and find none.
#   THE ABSENCE OF A SIGNAL IS THE RESULT. A run that reports the shortfall
#   and stops has measured the loss and missed the finding.
#
# Phases:
#   1  which nodes are feeding, and the table's placement rule
#   2  a REPLICATED table, every node feeding - the duplication the switch
#      exists for
#   3  the same table, one feeder - the switch working
#   4  a SHARDED table, one feeder - the finding
#   5  the bounded queue: overrun it, measure the loss, look for the signal
#   6  the configuration row that redefines the store, without a restart
#
# Environment:
#
#   NODES      every node, space separated
#   OLAP_SQL   a query against the analytical store returning its row count
#              for a given table, with %s for the table name. WITHOUT IT
#              NOTHING HERE RUNS - every measurement is at the store.
#
#   TBL_REP    a table to configure as replicated (created and dropped)
#   TBL_SHARD  a table to configure as sharded (created and dropped)
#   CFG_REP, CFG_SHARD   their encoded rules, both with the analytical sink
#                        enabled. No field layout is printed in this book.
#
#   FEED_ON_CMD / FEED_OFF_CMD   set the node-level switch, with %s for the
#                                host. The chapter calls it a node-level
#                                switch and prints no surface for it.
#
# Optional:
#
#   QUEUE_MAX  the queue bound, default 10000 - the chapter's figure. Phase 5
#              writes more than this in one burst.
#   STORE_CFG_CMD  rewrites the analytical store's cluster definition, for
#                  phase 6.
#
#   NODES="a b c" OLAP_SQL="..." TBL_REP=rep TBL_SHARD=shd ./one-feeder.sh
#
# WARNING. Phase 5 writes more than QUEUE_MAX rows as fast as it can, in
# order to overrun a queue on purpose. On a shared cluster that is a load
# test nobody asked for. Phase 6 rewrites a configuration row.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${OLAP_SQL:?set OLAP_SQL - every measurement in this directory is at the store}"
TBL_REP="${TBL_REP:-}"
TBL_SHARD="${TBL_SHARD:-}"
CFG_REP="${CFG_REP:-}"
CFG_SHARD="${CFG_SHARD:-}"
FEED_ON_CMD="${FEED_ON_CMD:-}"
FEED_OFF_CMD="${FEED_OFF_CMD:-}"
QUEUE_MAX="${QUEUE_MAX:-10000}"
STORE_CFG_CMD="${STORE_CFG_CMD:-}"
SETTLE="${SETTLE:-10}"

H0="$(echo "$NODES" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

store_count() {
    # shellcheck disable=SC2059
    psql -X -q -A -t -c "$(printf "$OLAP_SQL\n" "$1")" 2>/dev/null
}

set_rule() {
    psql -X -q -h "$H0" -v tbl="$1" -v cfg="$2" <<'SQL' >/dev/null 2>&1
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
}

feed() {
    _cmd="$2"
    [ -z "$_cmd" ] && return 1
    # shellcheck disable=SC2059
    printf "$_cmd\n" "$1" | sh >/dev/null 2>&1
}

say "0. what this directory needs before it can mean anything"
echo "  nodes: $NODES"
printf "  feeder switch controllable: "
if [ -n "$FEED_ON_CMD" ] && [ -n "$FEED_OFF_CMD" ]; then echo "yes"
else
    echo "NO"
    echo ""
    echo "  Phases 2 to 4 all turn the switch. Without it they would run"
    echo "  three times with the same configuration and report three"
    echo "  identical results as if they were a comparison - which is the"
    echo "  shape of a counted no-op rather than a weak test."
fi

say "1. which nodes are feeding, and the placement rule"
cat <<'TXT'
  Both facts are needed before any count is interpretable, and the second is
  the one a reader will skip:

    the feeder set       which nodes post to the store
    the placement rule   how many nodes hold each row

  A count at the store is (rows held by feeders), and both factors are
  configuration. Reading a count without both is reading one number of a
  product.
TXT
echo ""
echo "  feeder state per node, as far as it can be read:"
for h in $NODES; do
    printf "    %-14s %s\n" "$h" "$(qt "$h" "select 1")"
done
echo "  (the chapter calls this a node-level switch and prints no surface"
echo "   for reading it, so the state above is reachability, not the switch)"

say "2. a replicated table, every node feeding"
if [ -z "$TBL_REP" ] || [ -z "$CFG_REP" ]; then
    echo "  skipped - needs TBL_REP and CFG_REP."
else
    psql -X -q -h "$H0" <<SQL >/dev/null 2>&1
drop table if exists $TBL_REP;
create table $TBL_REP (id bigint primary key, n int);
SQL
    set_rule "$TBL_REP" "$CFG_REP"
    for h in $NODES; do feed "$h" "$FEED_ON_CMD"; done
    sleep "$SETTLE"
    psql -X -q -h "$H0" \
         -c "insert into $TBL_REP select g, g from generate_series(1, 100) g" \
         >/dev/null 2>&1
    sleep "$SETTLE"
    _n=$(echo "$NODES" | wc -w | tr -d ' ')
    echo "    100 rows written, $_n nodes holding each, all feeding"
    echo "    store rows: $(store_count "$TBL_REP")"
    echo ""
    echo "    Expect about 100 x $_n. That multiplication is the thing the"
    echo "    switch exists to prevent, and note that NOTHING IS WRONG with"
    echo "    any individual row - they are all correct and all duplicated."
fi

say "3. the same table, one feeder"
if [ -z "$TBL_REP" ] || [ -z "$FEED_OFF_CMD" ]; then
    echo "  skipped - needs TBL_REP and FEED_OFF_CMD."
else
    for h in $NODES; do
        [ "$h" = "$H0" ] || feed "$h" "$FEED_OFF_CMD"
    done
    sleep "$SETTLE"
    echo "    only $H0 feeding now."
    psql -X -q -h "$H0" \
         -c "insert into $TBL_REP select g, g from generate_series(201, 300) g" \
         >/dev/null 2>&1
    sleep "$SETTLE"
    echo "    100 more rows written"
    echo "    store rows: $(store_count "$TBL_REP")"
    echo ""
    echo "    The increase must be about 100, not 100 x nodes. The switch"
    echo "    works, and on a replicated table it is exactly right."
fi

say "4. a SHARDED table, one feeder - the finding"
if [ -z "$TBL_SHARD" ] || [ -z "$CFG_SHARD" ]; then
    echo "  skipped - needs TBL_SHARD and CFG_SHARD."
else
    psql -X -q -h "$H0" <<SQL >/dev/null 2>&1
drop table if exists $TBL_SHARD;
create table $TBL_SHARD (shard_id int, id bigint, n int,
                         primary key (shard_id, id));
SQL
    set_rule "$TBL_SHARD" "$CFG_SHARD"
    sleep "$SETTLE"
    echo "    one feeder ($H0), sharded placement, writing a spread of keys:"
    psql -X -q -h "$H0" \
         -c "insert into $TBL_SHARD
               select g % 64, g, g from generate_series(1, 640) g" \
         >/dev/null 2>&1
    sleep "$SETTLE"
    echo ""
    echo "    rows in the table, per node:"
    for h in $NODES; do
        printf "      %-14s %s\n" "$h" \
            "$(qt "$h" "select count(*) from $TBL_SHARD")"
    done
    echo "    distinct rows cluster-wide: $(qt "$H0" "select count(distinct (shard_id, id)) from $TBL_SHARD")"
    echo "    rows at $H0:                $(qt "$H0" "select count(*) from $TBL_SHARD")"
    echo "    rows in the store:          $(store_count "$TBL_SHARD")"
    echo ""
    cat <<'TXT'
    THE ASSERTION: the store count should equal the DISTINCT count and will
    instead equal the FEEDER'S OWN count. The difference is the part of the
    table that never reached the store.

    And every property of this loss makes it hard to notice:

      every row that arrived is correct
      no error, no warning, no log line - nothing failed
      the store has no way to know how many rows it should hold
      the shortfall is stable, so it does not look like a backlog
      turning more feeders on fixes it, which makes it look like a
        capacity problem rather than a configuration one

    Fix by feeding from every node. On a sharded table that produces no
    duplication, because each row is committed on its owners only - so the
    switch's whole purpose does not apply, and leaving it on every node is
    both correct and cheaper to reason about.
TXT
fi

say "5. the bounded queue: overrun it, measure, then look for the signal"
cat <<TXT
  "that queue is BOUNDED AT $QUEUE_MAX ROWS AND DROPS RATHER THAN GROWS."

  Writing more than $QUEUE_MAX rows as fast as possible, so the producer
  outruns the HTTP sender:
TXT
echo ""
if [ -z "$TBL_REP" ]; then
    echo "  skipped - needs a table."
else
    _before=$(store_count "$TBL_REP")
    _burst=$((QUEUE_MAX * 3))
    echo "  before: $_before    writing $_burst rows in one statement"
    psql -X -q -h "$H0" \
         -c "insert into $TBL_REP
               select g, g from generate_series(100000, $((100000 + _burst))) g" \
        2>&1 | sed 's/^/    /'
    echo "  waiting for the queue to drain..."
    sleep $((SETTLE * 6))
    _after=$(store_count "$TBL_REP")
    echo "  after:  $_after"
    echo ""
    echo "  written: $_burst    arrived: $((${_after:-0} - ${_before:-0}))"
    echo ""
    cat <<'TXT'
  A shortfall is the expected behaviour, not a defect. The bound is correct:
  a sink that grew would apply back-pressure to the transactional path,
  which is the thing it exists to stay out of.

  NOW THE PART THAT IS THE ACTUAL RESULT. Go and look for anything that
  says rows were dropped:

    the writing session         nothing. The insert succeeded.
    the node's log              look. The chapter does not say whether a
                                drop is logged, at what level, or once
                                versus per row - and this is exactly the
                                shape of once-per-operation result that
                                ex/p1/25-log-on-change/ is about.
    a counter anywhere          look. No surface is named in this book.
    the analytical store        nothing. It holds what it was sent and has
                                no notion of what it was not.

  IF NOTHING SAYS SO, THAT IS THE FINDING, and the chapter agrees with it in
  advance: "this chapter cannot tell you how a consumer learns that
  happened, WHICH IS A WORSE GAP THAN THE LOSS ITSELF."

  A run that reports the shortfall and stops has measured the loss and
  missed the finding.
TXT
fi

say "6. the store's definition, changed without a restart"
cat <<'TXT'
  "The analytical store's own cluster definition is a configuration row:
  edit it once, and every node's store picks up the change WITHOUT A
  RESTART, with the per-node outcome readable as WRITTEN, UNCHANGED,
  REFUSED, OR OFF."

  Four outcomes is an unusually good surface and makes a real assertion
  possible: after one edit, EVERY node must report one of the four, and the
  set of reports is the test rather than any single one.

    written     applied here
    unchanged   already had this value - correct and worth distinguishing
                from written, because a node that reports unchanged when
                the value did change is not reading the row
    refused     rejected it, and the reason matters
    off         not feeding, so the question does not apply - which ties
                this phase to phases 2 to 4

  A node that reports NOTHING is the failure, and it is the only one of the
  five states the chapter does not name.
TXT
echo ""
if [ -n "$STORE_CFG_CMD" ]; then
    # shellcheck disable=SC2059
    printf "$STORE_CFG_CMD\n" | sh 2>&1 | sed 's/^/    /'
    echo "    now read the per-node outcome and check all nodes reported."
else
    echo "  skipped - needs STORE_CFG_CMD. The secret that goes with the"
    echo "  definition lives in an encrypted configuration row, and Part 3"
    echo "  owns that subject - so this phase must not be extended into"
    echo "  reading or writing one."
fi

say "cleanup"
echo "  drop both tables, remove their configuration rows, turn the feeder"
echo "  switches back to whatever they were, and clear the store - which it"
echo "  will not do itself, because a delete does not travel."
echo ""
