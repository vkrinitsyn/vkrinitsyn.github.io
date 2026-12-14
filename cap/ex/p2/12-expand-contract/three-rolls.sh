#!/usr/bin/env sh
# Expand and contract on one column, end to end: three rolls, the schema
# compared across every node after each, and the three statement shapes checked
# after the drop.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this file and its README show no output at all.
# The method is yt-cluster-lite/tests/topology/32_schema_change.sh - its schema
# digest, its cluster-write form, and its S8, which rolls an index and a NOT
# NULL column with a default and then the contract step, and asserts the three
# statement shapes afterwards. That script is held out of the nightly group run
# on the owner's call since 2026-10-12 and is run by hand meanwhile
# (topology/run_a.sh, lines 145 to 147).
#
#   export NODES="n1 n2 n3"    # every node; the FIRST is treated as the leader
#   export YX_DB=app
#   sh three-rolls.sh
#
# It rolls the three steps BY HAND, one psql DDL per node, in the order a roll
# uses: the followers first, the leader last. Doing it by hand is deliberate -
# it keeps the script to psql, and it is how 32_schema_change.sh stages the
# same thing. ex/p2/12-roll/ is the worker driving a roll from a row.
#
# It creates ec_orders and drops it at the end. It changes no configuration row
# and restarts nothing.

set -u
: "${NODES:?set NODES to every node address, space separated, leader first}"
DB="${YX_DB:-app}"
T=ec_orders

say() { printf '%s\n' "$*"; }
q() { psql -X -tAq -v ON_ERROR_STOP=1 -h "$1" -d "$DB" -c "$2" 2>&1; }
err_of() { printf '%s\n' "$1" | grep -m1 -E 'ERROR:|FATAL:|psql: error' || true; }
cw() { err_of "$(q "$1" "begin; $2; select yt_complete(true); commit;")"; }
ddl() {
	e="$(err_of "$(q "$1" "$2")")"
	[ -z "$e" ] || { say "   DDL on $1 failed: $e"; exit 1; }
}

LEADER="$(printf '%s\n' $NODES | head -1)"
# the roll order: the followers first, the leader last
ROLL="$(printf '%s\n' $NODES | tail -n +2 | tr '\n' ' ')$LEADER"
say "nodes: $NODES"
say "leader: $LEADER"
say "roll order: $ROLL"
say ""

DIGEST="select md5((select coalesce((select string_agg(format('%s:%s %s null=%s default=%s',
  ordinal_position, column_name, data_type, is_nullable, coalesce(column_default, '-')),
  ', ' order by ordinal_position) from information_schema.columns
  where table_schema='public' and table_name='$T'), '')
  || ' | ' || coalesce((select string_agg(pg_get_constraintdef(oid), '; '
  order by pg_get_constraintdef(oid)) from pg_constraint
  where conrelid='public.$T'::regclass), '')
  || ' | ' || coalesce((select string_agg(indexdef, '; ' order by indexdef)
  from pg_indexes where schemaname='public' and tablename='$T'), '')))"

same_schema() { # same_schema <label>: every node's digest against the leader's
	ref="$(q "$LEADER" "$DIGEST")"
	out=""
	for n in $NODES; do
		v="$(q "$n" "$DIGEST")"
		[ "$v" = "$ref" ] || out="$out $n"
	done
	if [ -z "$out" ]; then
		say "   $1: every node has the same schema ($ref)"
	else
		say "   $1: the schema differs from the leader's on:$out"
		for n in $NODES; do say "     $n: $(q "$n" "$DIGEST")"; done
	fi
}

cols_of() {
	q "$1" "select string_agg(column_name, '+' order by ordinal_position)
	          from information_schema.columns
	         where table_schema = 'public' and table_name = '$T'"
}

# ---- setup -----------------------------------------------------------------
say "-- the starting shape, on every node"
for n in $NODES; do
	ddl "$n" "drop table if exists $T;
	          create table $T (id bigint primary key, v text,
	                           courier varchar(20))"
done
say "   Register public.$T as a synced table before going on, then re-run with"
say "   REGISTERED=1 set. The encoded configuration value comes from the"
say "   operator tool, never by hand; yt-cluster-lite/tests/it_init.sql is the"
say "   reference for what a fresh node needs."
[ "${REGISTERED:-0}" = 1 ] || exit 0

for i in 1 2 3 4 5 6; do
	e="$(cw "$LEADER" "insert into $T (id, v, courier)
	                   values ($i, 'order-$i', 'acme')")"
	[ -z "$e" ] || say "   seed $i: $e"
done
same_schema "before roll 1"
say ""

# ---- roll 1: expand --------------------------------------------------------
say "-- roll 1 of 3: EXPAND. V1_0__expand.sql, one node at a time."
say "   While this rolls, writes from the nodes that have the new column FAIL"
say "   and writes from the nodes that do not COMMIT. Either pause writes to"
say "   $T for the length of the roll, or let the application retry. There is"
say "   no cluster-side quiesce of a single table."
for n in $ROLL; do
	ddl "$n" "alter table $T add column courier_ref bigint"
	say "   $n: $(cols_of "$n")"
	sleep 3
done
same_schema "after roll 1"
say ""
say "   And the gate: while the shapes differed, a node that had migrated"
say "   ahead of the leader reported $T through yt_info('W'). It clears once"
say "   the leader has the column. ex/p2/12-gate/ reads that half."
say ""

# ---- roll 2: the code deploy, which is not a migration ---------------------
say "-- roll 2 of 3: DEPLOY CODE. There is no SQL file for this step."
say "   The application now writes BOTH columns and reads courier_ref with a"
say "   fallback to courier, and it backfills. That is three separate things"
say "   and the order matters: schema-adaptive code is deployed BEFORE the"
say "   migration it adapts to, never with it."
say ""
say "   The backfill is the application's here, done through the cluster write"
say "   path a batch at a time, because this book cannot say what a bulk data"
say "   UPDATE inside a per-node migration script does on a cluster: a write"
say "   to a synced table replicates, and a migration runs once per node. No"
say "   source consulted for this chapter answers that, so no V script here"
say "   writes a row. Treat it as an open question, not as a settled pattern."
say ""
say "   What this step must leave true before roll 3 is allowed to start:"
say "     1. every row has courier_ref set"
say "     2. no deployed code path reads courier"
say "   The first is a query. The second is not - sge cannot make that"
say "   classification, because whether a column is still read is a fact about"
say "   application code and not about the database. Record it yourself."
say "   Count of rows still missing the new value, on the leader:"
q "$LEADER" "select count(*) from $T where courier_ref is null"
say ""

# ---- roll 3: contract ------------------------------------------------------
say "-- roll 3 of 3: CONTRACT. V2_0__contract.sql, one node at a time."
for n in $ROLL; do
	ddl "$n" "alter table $T drop column courier"
	say "   $n: $(cols_of "$n")"
	sleep 3
done
same_schema "after the contract step"
say ""

say "-- the descriptor entry the drop leaves behind, on the leader"
q "$LEADER" "select attnum, attname, attisdropped from pg_attribute
              where attrelid = 'public.$T'::regclass and attnum > 0
              order by attnum"
say "   Expect a row whose attname is the rewritten dropped-column name and"
say "   whose attisdropped is t. The replication trigger used to send that"
say "   name, every member's INSERT named it, and the statement failed with a"
say "   syntax error - on every node, for good. Fixed in yt_cluster.c, deb"
say "   1.18.84. The three checks below are the regression."
say ""

say "-- the three statement shapes after the drop, each from another origin"
say "   INSERT names every column; UPDATE and DELETE send only the changed"
say "   and key columns, so all three have to be checked separately."
set -- $NODES
A="$1"; B="${2:-$1}"; C="${3:-$1}"
e="$(cw "$A" "insert into $T (id, v, courier_ref)
              values (4000, 'after-contract', 7)")"
say "   INSERT from $A: ${e:-committed}"
e="$(cw "$B" "update $T set v = 'updated-after-contract' where id = 1")"
say "   UPDATE from $B: ${e:-committed}"
e="$(cw "$C" "delete from $T where id = 2")"
say "   DELETE from $C: ${e:-committed}"
say ""
say "   And all three landed on every node:"
for n in $NODES; do
	say "   $n: $(q "$n" "select (select count(*) from $T where id = 4000)
	                      || '|' || (select v from $T where id = 1)
	                      || '|' || (select count(*) from $T where id = 2)")"
done
say "   Expect 1|updated-after-contract|0 from every node."
say ""

for n in $NODES; do ddl "$n" "drop table if exists $T"; done
say "$T dropped on every node."
