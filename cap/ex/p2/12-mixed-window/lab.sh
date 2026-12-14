#!/usr/bin/env sh
# The same window on a real party. NOT RUN for the book: the authoring machine
# has no PostgreSQL, no container runtime and no cluster, so this file shows no
# output anywhere and neither does its README.
#
# Run it on a node that has psql and can reach the others. It takes the three
# addresses from the environment and refuses to guess:
#
#   export NODE1=... NODE2=... NODE3=...   # NODE1 is the leader
#   export YX_DB=app                       # the database the table lives in
#   sh lab.sh
#
# It derives its method from yt-cluster-lite/tests/topology/32_schema_change.sh:
# the cluster write is `begin; <stmt>; select yt_complete(true); commit;`, a
# plain `psql` DDL is this node's own and is never replicated, and a failed
# write is judged by whether any node holds its row. It asserts the two
# invariants that script asserts (its S2), on three nodes instead of a fixture.
#
# It creates ONE table, mw_t, and drops it again at the end. It changes no
# configuration row and restarts nothing.

set -u
: "${NODE1:?set NODE1 NODE2 NODE3 to the three node addresses}"
: "${NODE2:?set NODE2}"
: "${NODE3:?set NODE3}"
DB="${YX_DB:-app}"
T=mw_t
LEADER="$NODE1"
# the origin first, then the followers, the leader last - the order the worker
# uses, and the order this script imitates by hand
ROLL="$NODE2 $NODE3 $NODE1"
ALL="$NODE1 $NODE2 $NODE3"

say() { printf '%s\n' "$*"; }
q() { # q <node> <sql> -> psql's output WITH its errors
	psql -X -tAq -v ON_ERROR_STOP=1 -h "$1" -d "$DB" -c "$2" 2>&1
}
err_of() { printf '%s\n' "$1" | grep -m1 -E 'ERROR:|FATAL:|psql: error' || true; }
cw() { # cw <node> <statements> -> "" when the cluster write committed, else the error
	err_of "$(q "$1" "begin; $2; select yt_complete(true); commit;")"
}
ddl() { # ddl <node> <statement>: this node's own DDL. It does not replicate.
	e="$(err_of "$(q "$1" "$2")")"
	[ -z "$e" ] || { say "DDL on $1 failed: $e"; exit 1; }
}
shape() { q "$1" "select string_agg(column_name, '+' order by ordinal_position)
	from information_schema.columns where table_schema='public' and table_name='$T'"; }
rows_of() { q "$1" "select count(*) from $T where id = $2"; }

# ---- setup: the same table on every node, registered for the cluster -------
# `register_table` is the repository's helper; on a hand-built lab use the
# operator tool, and see yt-cluster-lite/tests/it_init.sql for what a fresh node
# needs. This script assumes mw_t is already a synced table.
for n in $ALL; do
	ddl "$n" "drop table if exists $T;
	          create table $T (id bigint primary key, v text, code varchar(20))"
done
say "mw_t created on all three. Register it for the cluster before going on,"
say "then re-run with REGISTERED=1 set."
[ "${REGISTERED:-0}" = 1 ] || exit 0

FAILED=""
COMMITTED=""
ID=0

offer() { # offer <label>: one write from every origin in turn
	say "-- $1"
	for n in $ALL; do
		ID=$((ID + 1))
		e="$(cw "$n" "insert into $T (id, v) values ($ID, 'w$ID@$n')")"
		if [ -z "$e" ]; then
			COMMITTED="$COMMITTED $ID"
			say "   $n: id $ID committed"
		else
			FAILED="$FAILED $ID"
			say "   $n: id $ID failed - $e"
		fi
	done
}

offer "before the roll"
for n in $ROLL; do
	say "-- alter table $T add column note text   on $n only"
	ddl "$n" "alter table $T add column note text"
	for m in $ALL; do say "   $m: $(shape "$m")"; done
	offer "the window, $n migrated"
	sleep 3
done
offer "after the roll"

# ---- the two invariants ----------------------------------------------------
say "== I1 a failed write left no row on any node"
bad=0
for id in $FAILED; do
	for n in $ALL; do
		c="$(rows_of "$n" "$id")"
		[ "$c" = 0 ] || { say "   FAIL $n holds id $id"; bad=1; }
	done
done
[ "$bad" = 0 ] && say "   PASS for ids:${FAILED:- none}"

say "== I2 nothing fails once every node has the column"
# the last `offer` is after the roll: any failure printed under it is I2 failing
say "   read the 'after the roll' block above: every line must say committed"

say "== I3 every committed write is on every node"
bad=0
for id in $COMMITTED; do
	for n in $ALL; do
		c="$(rows_of "$n" "$id")"
		[ "$c" = 1 ] || { say "   FAIL $n is missing id $id"; bad=1; }
	done
done
[ "$bad" = 0 ] && say "   PASS for $(echo "$COMMITTED" | wc -w) row(s)"

say "== the gate, read on a node that migrated ahead of the leader"
say "   yt_info('W') on $NODE2 while the window is open names mw_t;"
say "   see ex/p2/12-gate/ for that half, which has its own script."
say "   (the leader $LEADER is the reference and never reports itself)"

for n in $ALL; do ddl "$n" "drop table if exists $T"; done
say "mw_t dropped on all three."
