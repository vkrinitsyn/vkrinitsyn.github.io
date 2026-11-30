#!/bin/sh
# 24-different-entities/entities.sh - the same workload shaped per entity, and
# the two phases are gone.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster to run it on.
#
# This is the chapter's second table row, and it is the one the book's whole
# argument rests on:
#
#   | writes to different entities | nothing between them | the party is
#   | derived per statement, so "two participants" is a computation, not a
#   | deployment - chapter 19 |
#
# The claim is NOT that a per-entity workload is faster because it skips a
# step. It is that there is no step to skip: the party is computed from the
# rows the statement touches, and when those rows live on one node the party
# is one node and a two-phase commit over one participant is not a
# distributed decision at all.
#
# So the experiment is a SHAPE comparison, not a rate comparison, and the
# same total number of writes has to go through both shapes:
#
#   CROSSING      every transaction touches two entities that fall in
#                 different boundaries. Two participants, derived.
#   PER ENTITY    every transaction touches ONE entity. One participant,
#                 derived from the same rule, by the same code.
#
# Same table. Same configuration. Same level. Same node. The ONLY difference
# is which rows each transaction names. If the chapter is right, the second
# shape pays nothing, and it pays nothing WITHOUT ANY CONFIGURATION CHANGE -
# which is the part worth seeing, because it is what distinguishes "the
# party is derived" from "you can turn the protocol off for this table".
#
# 24-transfer makes the opposite comparison: one shape, two configurations.
# This one is one configuration, two shapes. Together they are the chapter's
# argument - the price follows the write, not the deployment.
#
# Environment, because no lab host belongs in a file:
#
#   NODES    every node, space separated. The first is the origin.
#   TBL      the table (created and dropped)
#   ENTITIES how many entities to spread across the boundaries, default 8
#   N        transactions per shape, default 400
#   SETTLE   seconds after a write, default 3
#
# Required, because the rule encoding belongs to the operator tool:
#
#   CFG      place the table so that entities fall in DIFFERENT boundaries
#            by their entity key, at a level that defends a cross-boundary
#            constraint. One rule, used for both shapes - that is the point.
#
# Optional, and it is what turns this from a timing run into evidence:
#
#   TRACE_SQL  SQL returning the per-statement party size, or the count of
#              prepare and commit calls, for the last transactions. Chapter
#              24 says the party is derived per statement and chapter 19 is
#              where the derivation lives, but no surface for reading a
#              derived party is printed in this book. Without it, phase 4
#              can only infer the shape from the timings.
#
#   NODES="a b c" TBL=orders CFG=... TRACE_SQL="..." ./entities.sh
#
# WARNING. It creates and leaves its own table. Drop it afterwards.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name}"
: "${CFG:?set CFG - one rule placing entities in different boundaries}"
ENTITIES="${ENTITIES:-8}"
N="${N:-400}"
SETTLE="${SETTLE:-3}"
TRACE_SQL="${TRACE_SQL:-}"

HOME_NODE="$(echo "$NODES" | awk '{print $1}')"

say() { echo ""; echo "=== $*"; }

SET_RULE="insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;"

trace() {
    if [ -n "$TRACE_SQL" ]; then
        psql -X -q -h "$HOME_NODE" -c "$TRACE_SQL" 2>&1 | sed 's/^/      /'
    else
        echo "      (TRACE_SQL not set - the party size cannot be read, so"
        echo "       this phase has timings and no direct evidence)"
    fi
}

# One transaction touching TWO entities, chosen to fall either side of the
# boundary: entity 1 and entity ENTITIES.
crossing() {
    psql -X -q -h "$HOME_NODE" -v ON_ERROR_STOP=1 >/dev/null 2>&1 <<SQL
begin;
  update $TBL set n = n + 1 where entity = 1 and id = $1;
  update $TBL set n = n + 1 where entity = $ENTITIES and id = $1;
commit;
SQL
}

# One transaction touching ONE entity. Same table, same rule, same level.
per_entity() {
    _e=$(( ($1 % ENTITIES) + 1 ))
    psql -X -q -h "$HOME_NODE" -v ON_ERROR_STOP=1 >/dev/null 2>&1 <<SQL
begin;
  update $TBL set n = n + 1 where entity = $_e and id = $1;
  update $TBL set n = n + 1 where entity = $_e and id = $1;
commit;
SQL
}

say "0. one table, one rule, $ENTITIES entities across the boundaries"
echo "origin: $HOME_NODE / nodes: $NODES"
psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (entity int, id int, n int, primary key (entity, id));
SQL
sleep "$SETTLE"
psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
     -v tbl="$TBL" -v cfg="$CFG" -c "$SET_RULE" 2>&1 | sed 's/^/    /'
sleep "$SETTLE"
psql -X -q -h "$HOME_NODE" \
     -c "insert into $TBL (entity, id, n)
         select e, g, 0
           from generate_series(1, $ENTITIES) e,
                generate_series(1, $N) g"
sleep "$SETTLE"
echo "  rows: $(psql -X -q -A -t -h "$HOME_NODE" -c "select count(*) from $TBL")"
echo ""
echo "  This rule is written ONCE and never changed again. Everything below"
echo "  runs under it. That is what makes the comparison a comparison of"
echo "  write shapes rather than of configurations."

say "1. $N transactions CROSSING the boundary"
echo "Each one touches entity 1 and entity $ENTITIES - two participants,"
echo "derived from the rule."
_s=$(date +%s)
_i=1
while [ "$_i" -le "$N" ]; do
    crossing "$_i"
    _i=$((_i + 1))
done
_e=$(date +%s)
CROSS_T=$((_e - _s))
sleep "$SETTLE"
echo "  elapsed: ${CROSS_T}s"
echo "  trace:"
trace

say "2. $N transactions within ONE entity each"
echo "Same table, same rule, same level, same node. The only change is which"
echo "rows the statements name."
_s=$(date +%s)
_i=1
while [ "$_i" -le "$N" ]; do
    per_entity "$_i"
    _i=$((_i + 1))
done
_e=$(date +%s)
ENT_T=$((_e - _s))
sleep "$SETTLE"
echo "  elapsed: ${ENT_T}s"
echo "  trace:"
trace

say "3. the same two statements, written the crossing way and the entity way"
echo "Both transactions issue exactly two UPDATEs. Neither does more work in"
echo "the database. The difference is entirely in where the rows live:"
echo ""
echo "    crossing   : $N transactions in ${CROSS_T}s"
echo "    per entity : $N transactions in ${ENT_T}s"
echo ""
echo "  These numbers include a psql start-up per transaction, which is the"
echo "  same overhead in both columns and is large. Treat the RATIO as the"
echo "  reading and the absolute values as noise."

say "4. what to read from it"
cat <<'TXT'
  THE TRACE IS THE EVIDENCE AND THE TIMING IS NOT. If TRACE_SQL was set, the
  party size in phase 1 should be two and in phase 2 one, and the prepare and
  commit calls should be present in the first and absent in the second. That
  is the claim: "two participants" is a computation over the rows a statement
  names, so a workload that does not cross a boundary never produces a
  distributed decision to make.

  Without the trace, the timings are suggestive and nothing more. A faster
  per-entity run is consistent with the two phases being absent and also
  consistent with better locality, fewer locks, or a warmer cache. The
  chapter's claim is structural, and a structural claim wants the party size,
  not a stopwatch.

  AND THE THING THAT DID NOT HAPPEN IS THE FINDING. No configuration was
  changed between phase 1 and phase 2. The table is at the same level
  throughout, with the same rule written once in phase 0. If phase 2 pays
  nothing, it is not because the protocol was turned off for it - it is
  because there was nothing for the protocol to do. That distinction is the
  difference between a tuning knob and a derivation, and it is why chapter 19
  is cited here rather than chapter 16.

  READ IT BESIDE 24-transfer, which runs the OPPOSITE comparison: one write
  shape across two configurations. One directory varies the configuration and
  holds the shape; this one varies the shape and holds the configuration.
  Together they are the chapter's argument - the price follows the write.
TXT
echo ""
