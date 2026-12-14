#!/usr/bin/env sh
# The schema gate: one column on one follower, the report read there, the table
# beside it not named, then the column dropped and the gate clearing.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this file and its README show no output at all.
# The five things it checks are the five numbered assertions of
# yt-cluster-lite/tests/topology/86_schema_block.sh, which does run - in the
# nightly's third topology group (topology/run_a.sh, PART_3).
#
#   export NODE_LEADER=...     # the leader: it is the reference and never
#                              # reports its own table
#   export NODE_DRIFT=...      # a follower, the one that gets the column
#   export NODE_PEER=...       # another follower, the control
#   export YX_DB=app
#   sh drift.sh
#
# It adds one column to one node out of band, which puts that node's schema out
# of step with the cluster on purpose, and drops it again at the end. It
# changes no configuration row and restarts nothing.

set -u
: "${NODE_LEADER:?set NODE_LEADER NODE_DRIFT NODE_PEER}"
: "${NODE_DRIFT:?set NODE_DRIFT}"
: "${NODE_PEER:?set NODE_PEER}"
DB="${YX_DB:-app}"

say() { printf '%s\n' "$*"; }
q() { psql -X -tAq -v ON_ERROR_STOP=1 -h "$1" -d "$DB" -c "$2" 2>&1; }

# The gate's own report. `yt_info('W')` runs the gate over every synced table
# before answering, so it answers even though no round has run yet: the gate is
# otherwise lazy, and an operator asking before any round would have been told
# "no discrepancy" about a cluster nothing had looked at (ytserv state/stat.rs,
# the SchemaVersion arm).
W_SQL="select name || ' = ' || value
         from json_to_recordset(yt_info('W'))
           as x(name text, module text, value text)"
gate_all() { q "$1" "$W_SQL"; }
gate_of() { q "$1" "$W_SQL and name like '%$2%'"; }

has_col() {
	q "$1" "select count(*) from information_schema.columns
	          where table_name = '$2' and column_name = '$3'"
}

say "leader $NODE_LEADER  drift $NODE_DRIFT  control $NODE_PEER"
say ""
say "-- 0. the starting point: the gate names nothing"
gate_all "$NODE_DRIFT"
say "   a clear answer is one row, 'checked', saying how many tables it looked"
say "   at and that there is no discrepancy (ytserv locales/en.yml,"
say "   schema-no-discrepancy)."
say ""

# -- the drift ---------------------------------------------------------------
# DDL is not replicated by this cluster, so one ALTER on one node IS the drift.
# Nothing else has to be staged, which is the whole reason this example is two
# statements long while a row-level divergence needs trigger juggling.
say "-- 1. one column, on $NODE_DRIFT only"
q "$NODE_DRIFT" "alter table sb_t add column drift text" >/dev/null
say "   $NODE_DRIFT has it:          $(has_col "$NODE_DRIFT" sb_t drift)   (expect 1)"
say "   $NODE_LEADER does not:  $(has_col "$NODE_LEADER" sb_t drift)   (expect 0)"
say ""
sleep 5

say "-- 2. the report, read ON THE DRIFTED FOLLOWER"
say "   The leader is the reference document, not a party to the comparison:"
say "   its own check returns Clear without asking anyone, so a test that"
say "   ALTERed the leader and read the report there would see a clean bill of"
say "   health on a cluster it had just broken."
gate_of "$NODE_DRIFT" sb_t
say "   expect one row for sb_t whose value is the schema-differs string with"
say "   'drift' in the suggested ignore_col list."
say ""

say "-- 3. the control: the table beside it is NOT named"
gate_of "$NODE_DRIFT" sb_ok
say "   expect NO row. Without this the check passes against a gate that"
say "   blocks everything, which is assertion 5 of 86_schema_block.sh and the"
say "   one that keeps the other four honest."
say ""

say "-- 4. the leader reports no discrepancy at all"
gate_of "$NODE_LEADER" checked
say "   expect the 'checked' row: it is the reference and has nothing to"
say "   compare against."
say ""

say "-- 5. reconciliation stops before comparing"
say "   Make the table due and wait for a round:"
for i in 4 5 6; do
	q "$NODE_LEADER" "begin; insert into sb_t values ($i, 'base-$i');
	                  select yt_complete(true); commit;" >/dev/null
done
sleep 25
say "   Then on $NODE_DRIFT, in its log, expect the gate's own line:"
say "     [recon] <table> SCHEMA GATE: schemas differ, compare skipped."
say "     Converge through SchemaGuard, or set ignore_col to [drift]."
say "     yt_info('W') has the fragment."
say "   (ytserv state/recon.rs, the Differs arm.) A peer of the other shape"
say "   answers shape_differs rather than checksums, and is left out of the"
say "   round with 'has another shape ... - left out of the comparison'."
say "   The counters must also show the table was not checked: a gate that"
say "   logs and then compares anyway would satisfy the line and nothing else."
q "$NODE_DRIFT" "select name || ' = ' || value
                   from json_to_recordset(yt_info('E'))
                     as x(name text, module text, value text)
                  where name = 'recon'"
say ""

say "-- 6. writes are NOT refused while the table is held"
say "   The gate takes the table out of the comparison, not out of the write"
say "   path. A cluster write to sb_t must still commit:"
e="$(q "$NODE_PEER" "begin; insert into sb_t values (7, 'written-while-held');
                     select yt_complete(true); commit;" )"
printf '   %s\n' "$e"
say "   expect no ERROR. This is the narrow claim the chapter makes: what a"
say "   cluster loses while its nodes disagree about a column is the CHECK,"
say "   not the data path."
say ""

# -- converging --------------------------------------------------------------
say "-- 7. converging clears it, with no operator action beyond the DDL"
q "$NODE_DRIFT" "alter table sb_t drop column drift" >/dev/null
sleep 8
gate_of "$NODE_DRIFT" sb_t
say "   expect NO row. A verdict still there would mean it is cached and"
say "   nothing invalidated it; each entry is keyed on this node's own column"
say "   list, so a DDL here voids it at once (ytserv state/schema.rs, F4)."
say ""
say "   And a Differs verdict is re-asked after its own shorter interval, so a"
say "   block clears even when what changed was the LEADER's shape and nothing"
say "   here: that is the roll's last step, and the test for it is"
say "   a_block_is_asked_again_soon_a_clear_verdict_is_kept."
