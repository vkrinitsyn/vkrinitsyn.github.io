#!/usr/bin/env sh
# 17-nemeses: the correctness case at its smallest. One roll, one node killed
# while it runs, writes going on beside it, and the assertions at the end.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this file shows no output anywhere and neither does
# its README.
#
# It is the smallest honest reduction of W10 of
# yt-cluster-lite/tests/topology/38_sge_worker.sh, which does the same thing with
# four nemeses on a seven-node fixture. One nemesis is kept, because the
# argument does not need four and a three-node lab cannot afford four.
#
#   export NODE1=... NODE2=... NODE3=...     # NODE1 is the leader
#   export YX_DB=app
#   export NEM_KILL='...' NEM_REVIVE='...'   # see below - it refuses to guess
#   sh nemesis.sh                            # stage 1: create the tables, stop
#   REGISTERED=1 sh nemesis.sh               # stage 2: the roll and the nemesis
#
# NEM_KILL and NEM_REVIVE are run with the victim's address as $1. The script
# will not guess them, because stopping a node is systemd on one lab, `docker
# kill` on another and `lxc stop` on a third, and a wrong guess here is a
# half-killed node rather than an error. Examples:
#
#   NEM_KILL='ssh "$1" sudo systemctl stop postgresql ytserv'
#   NEM_REVIVE='ssh "$1" sudo systemctl start postgresql ytserv'
#   NEM_KILL='docker kill "$1"'      NEM_REVIVE='docker start "$1"'
#
# What it touches: two tables of its own, nem_t (the one the roll changes) and
# nem_load (the one the writer writes), both dropped at the end. It changes no
# configuration row, restarts nothing but the victim, and writes its log under
# ${NEM_WORK:-/tmp/nemesis}.
set -u
: "${NODE1:?set NODE1 NODE2 NODE3 to the three node addresses; NODE1 is the leader}"
: "${NODE2:?set NODE2}"
: "${NODE3:?set NODE3}"
DB="${YX_DB:-app}"
T=nem_t
LOAD="${NEM_TABLE:-nem_load}"
WORK="${NEM_WORK:-/tmp/nemesis}"
LEADER="$NODE1"
VICTIM="${NEM_VICTIM:-$NODE3}"
# the origin first, then the other follower, the leader last - the worker's own
# order (sge_worker.md section 5), imitated here by hand
ORIGIN="$NODE2"
ROLL="$NODE2 $NODE3 $NODE1"
ALL="$NODE1 $NODE2 $NODE3"
export NODE1 NODE2 NODE3 YX_DB NEM_TABLE="$LOAD"

say() { printf '%s\n' "$*"; }
q() { psql -X -tAq -v ON_ERROR_STOP=1 -h "$1" -d "$DB" -c "$2" 2>&1; }
err_of() { printf '%s\n' "$1" | grep -m1 -E 'ERROR:|FATAL:|psql: error' || true; }
ddl() {
	e="$(err_of "$(q "$1" "$2")")"
	[ -z "$e" ] || { say "DDL on $1 failed: $e"; exit 1; }
}
shape() { q "$1" "select string_agg(column_name || ':' || data_type || ':' || is_nullable,
	',' order by ordinal_position) from information_schema.columns
	where table_schema='public' and table_name='$T'"; }
digest() { q "$1" "select count(*) || ':' || coalesce(md5(string_agg(id::text, ',' order by id)), '')
	from $LOAD"; }

# ---- stage 1: the tables on every node -------------------------------------
if [ "${REGISTERED:-0}" != 1 ]; then
	for n in $ALL; do
		ddl "$n" "drop table if exists $T; drop table if exists $LOAD;
		          create table $T (id bigint primary key, v text);
		          create table $LOAD (id bigint primary key, v text)"
	done
	say "nem_t and nem_load created on all three."
	say "Register public.$LOAD as a synced table with the operator tool, then"
	say "re-run with REGISTERED=1. yt-cluster-lite/tests/it_init.sql is the reference"
	say "for what a fresh node needs; registering a table is not this script's"
	say "job to guess."
	exit 0
fi
: "${NEM_KILL:?set NEM_KILL and NEM_REVIVE - see this file's header}"
: "${NEM_REVIVE:?set NEM_REVIVE}"
mkdir -p "$WORK"
LOG="$WORK/writer.log"
STOP="$WORK/stop"
rm -f "$STOP"

# ---- the writer, going for the whole run -----------------------------------
sh "$(dirname "$0")/writer.sh" "$LOG" "$STOP" &
WRITER=$!
say "writer started (pid $WRITER), log $LOG"
sleep 3

# ---- the roll, by hand, with one node killed in the middle of it ------------
# Each node's own DDL: it does not replicate (sge_worker.md section 1). The real
# worker applies it through a row and moves node by node; this script does the
# same by hand, so that a three-node lab needs no worker to show the case.
say "-- the roll: add a nullable column to $T, one node at a time, $ROLL"
first=1
for n in $ROLL; do
	say "   alter table $T add column note text   on $n"
	if [ "$n" = "$VICTIM" ]; then
		say "   nemesis: killing $VICTIM before its own step"
		sh -c "$NEM_KILL" _ "$VICTIM" || say "   (NEM_KILL returned non-zero)"
		sleep 12
		say "   nemesis: reviving $VICTIM"
		sh -c "$NEM_REVIVE" _ "$VICTIM" || say "   (NEM_REVIVE returned non-zero)"
		# the node has to answer again before it can take its own DDL
		for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
			[ "$(q "$n" "select 1")" = 1 ] && break
			sleep 3
		done
	fi
	ddl "$n" "alter table $T add column note text"
	for m in $ALL; do say "      $m: $(shape "$m")"; done
	[ "$first" = 1 ] && { first=0; sleep 4; }
	sleep 4
done
say "-- the roll is done on all three"
sleep 8
touch "$STOP"
wait "$WRITER" 2>/dev/null || true

# ---- the assertions --------------------------------------------------------
# N1 and N3 are about state at the end; N2 is the precondition that makes them
# worth anything, and N4 is the one that needs the writer's log as an oracle.
rc=0
say ""
say "== N1 every node ends on the same schema"
ref="$(shape "$LEADER")"
for n in $ALL; do
	s="$(shape "$n")"
	if [ "$s" = "$ref" ]; then say "   ok   $n"; else say "   FAIL $n: [$s] not [$ref]"; rc=1; fi
done

say "== N2 writes went on while the roll ran"
acked="$(grep -c ' ack$' "$LOG" || true)"
refused="$(grep -c ' refused ' "$LOG" || true)"
unknown="$(grep -c ' unknown ' "$LOG" || true)"
say "   $acked acknowledged, $refused refused, $unknown outcome unknown"
if [ "${acked:-0}" -gt 10 ]; then say "   ok   more than ten acknowledged"
else say "   FAIL only ${acked:-0} acknowledged - the window was missed, not the rule broken"; rc=1; fi

say "== N3 every node holds the same rows"
# a node that was away catches up on its own; give it up to four minutes
d=""
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 \
         21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 \
         41 42 43 44 45 46 47 48; do
	ref="$(digest "$LEADER")"; d=""
	for n in $ALL; do
		s="$(digest "$n")"
		[ "$s" = "$ref" ] || d="$d $n=[$s]"
	done
	[ -z "$d" ] && break
	sleep 5
done
if [ -z "$d" ]; then say "   ok   every node at $(digest "$LEADER")"
else say "   FAIL the rows differ:$d (reference $(digest "$LEADER"))"; rc=1; fi

say "== N4 no acknowledged write is missing, and no refused write is there"
have="$(q "$LEADER" "select id from $LOAD")"
lost=0; phantom=0
while read -r _t id _n outcome _rest; do
	case "$outcome" in
		ack)
			printf '%s\n' "$have" | grep -qx "$id" || {
				say "   LOST    id $id, told committed on $_n"; lost=$((lost + 1)); }
			;;
		refused)
			printf '%s\n' "$have" | grep -qx "$id" && {
				say "   PHANTOM id $id, told refused on $_n"; phantom=$((phantom + 1)); }
			;;
	esac
done < "$LOG"
say "   lost $lost, phantom $phantom, of $acked acknowledged and $refused refused"
say "   ($unknown outcome unknown, not judged: either outcome is correct for them)"
[ "$lost" = 0 ] && [ "$phantom" = 0 ] && say "   ok   both zero" || { say "   FAIL"; rc=1; }

# ---- clean up --------------------------------------------------------------
for n in $ALL; do q "$n" "drop table if exists $T" >/dev/null 2>&1; done
for n in $ALL; do q "$n" "drop table if exists $LOAD" >/dev/null 2>&1; done
say ""
say "nem_t and nem_load dropped. The writer's log is kept at $LOG."
say "Unregister public.$LOAD with the operator tool: this script will not."
exit $rc
