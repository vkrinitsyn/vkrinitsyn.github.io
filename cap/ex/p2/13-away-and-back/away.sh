#!/usr/bin/env sh
# A node away for a whole roll: the others finish, the request row stays open,
# and the roll closes only when the absent node comes back and applies its
# part.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this file and its README show NO OUTPUT at all.
# What it does is W6 of yt-cluster-lite/tests/topology/38_sge_worker.sh, which does
# run, unattended, in the nightly's second topology group
# (topology/run_a.sh, PART_2). Here the same sequence is driven by psql, and
# the node is stopped by a command you supply rather than by the test's
# container fixture.
#
#   export NODE_ORIGIN=...   # a follower: the roll's origin
#   export NODE_AWAY=...     # another follower: the one that will be down
#   export NODES="n1 n2 n3"  # every node, for reading the rows back
#   export YX_DB=app
#   export SRC=/tmp/sge_w    # module M's source_dir, V5_0__e.sql in it
#   export STOP_CMD="..."    # how to stop NODE_AWAY, e.g. 'ssh n2 systemctl stop ytserv'
#   export START_CMD="..."   # how to start it again
#   sh away.sh
#
# Never run this against the leader as NODE_AWAY. Stopping the leader starts
# an election and the roll's order changes under it, which is W5's subject,
# not this one.
#
# It needs module M to hold a row already (see ex/p2/13-one-row/module_m.sql)
# and leaves the cluster on version 5.0. There is no undo for an applied
# version; the last block says what there is.

set -u
: "${NODE_ORIGIN:?set NODE_ORIGIN NODE_AWAY NODES STOP_CMD START_CMD}"
: "${NODE_AWAY:?set NODE_AWAY}"
: "${NODES:?set NODES to every node address, space separated}"
: "${STOP_CMD:?set STOP_CMD to the command that stops NODE_AWAY}"
: "${START_CMD:?set START_CMD to the command that starts it again}"
DB="${YX_DB:-app}"
SRC="${SRC:-/tmp/sge_w}"
HIST=public.sge_history

say() { printf '%s\n' "$*"; }
q() { psql -X -tAq -v ON_ERROR_STOP=1 -h "$1" -d "$DB" -c "$2" 2>&1; }

msg_of() { # msg_of <node> <version>: that node's own row
	q "$1" "select msg from $HIST
	          where target = (select value from json_to_recordset(yt_info('E'))
	                            as x(name text, module text, value text)
	                           where name = 'self')
	            and version = '$2' order by id desc limit 1"
}
op_msg() { # op_msg <node> <version>: the operator's row, which has no target
	q "$1" "select msg from $HIST
	          where coalesce(target, '') = '' and version = '$2'
	            and msg like 'yt:%' limit 1"
}
sge_state() {
	q "$1" "select value from json_to_recordset(yt_info('E'))
	          as x(name text, module text, value text) where name = 'sge'"
}
others() { for n in $NODES; do [ "$n" = "$NODE_AWAY" ] || printf '%s ' "$n"; done; }
wait_these() { # wait_these <version> <message> <seconds> <node...>
	v="$1"; m="$2"; t="$3"; shift 3; i=0
	while [ "$i" -lt "$t" ]; do
		left=""
		for n in "$@"; do
			case "$(msg_of "$n" "$v")" in "$m"*) ;; *) left="$left $n";; esac
		done
		[ -z "$left" ] && return 0
		sleep 2
		i=$((i + 2))
	done
	say "   still not $m on:$left"
	return 1
}

say "== 0. before =="
say "   away node: $NODE_AWAY    origin: $NODE_ORIGIN"
for n in $NODES; do say "   $n sge: $(sge_state "$n")"; done
say "   V5_0__e.sql must already be in $SRC on EVERY node, the away one"
say "   included - put it there before stopping it, or put it there when it"
say "   is back. This script does not copy files into your hosts."
say

say "== 1. stop the node, then write the row =="
say "   running: $STOP_CMD"
sh -c "$STOP_CMD"
say "   stopped. The roll has not started yet: nothing is racing here."
sleep 5
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '5.0', 'yt:roll')" >/dev/null
say "   row written on $NODE_ORIGIN."
say

say "== 2. the others go on. The 30 s wait is the thing to watch. =="
say "   The cluster worker waits 30 s for a quick restart when a node does"
say "   not answer, then takes another node and returns to this one later."
say "   AWAY_WAIT in ytserv/src/state/sge_worker.rs."
i=0
while [ "$i" -lt 180 ]; do
	say "   t+${i}s  operator's row: $(op_msg "$NODE_ORIGIN" 5.0)"
	for n in $NODES; do say "          $n: $(msg_of "$n" 5.0)"; done
	say "          $NODE_ORIGIN sge: $(sge_state "$NODE_ORIGIN")"
	# shellcheck disable=SC2046
	wait_these 5.0 yt:done 1 $(others) && break
	sleep 10
	i=$((i + 10))
done
# shellcheck disable=SC2046
wait_these 5.0 yt:done 240 $(others) || say "   W6 would fail here."
say "   W6: every node but $NODE_AWAY says yt:done."
say

say "== 3. the assertion this directory exists for =="
say "   operator's row: $(op_msg "$NODE_ORIGIN" 5.0)"
say "   W6b asserts it is yt:roll at this exact moment - every node you can"
say "   reach has applied the version, and the ROLL IS NOT FINISHED. The row"
say "   is not stuck; it is open, which is the designed difference."
say "   On the node holding the roll, yt_info('E')'s sge row reads"
say "   'rolling <db> version 5.0: <n> of <m> nodes' with n < m and nothing"
say "   failed. $NODE_ORIGIN sge: $(sge_state "$NODE_ORIGIN")"
say

say "== 4. bring it back =="
say "   running: $START_CMD"
sh -c "$START_CMD"
say "   waiting for $NODE_AWAY to apply its part. It is found either by its"
say "   own 5 s look at its rows or by a leader's 15 s look at a roll no"
say "   worker holds (TICK and LEAD_CHECK)."
wait_these 5.0 yt:done 300 "$NODE_AWAY" || say "   W6c would fail here."
say "   W6c: $NODE_AWAY: $(msg_of "$NODE_AWAY" 5.0)"
i=0
while [ "$i" -lt 60 ]; do
	[ "$(op_msg "$NODE_ORIGIN" 5.0)" = "yt:done" ] && break
	sleep 3
	i=$((i + 3))
done
say "   W6d: operator's row: $(op_msg "$NODE_ORIGIN" 5.0)"
say

say "== 5. every node on one schema =="
for n in $NODES; do
	say "   $n columns of sw_t: $(q "$n" "select string_agg(column_name, ',' order by ordinal_position)
	                                       from information_schema.columns where table_name = 'sw_t'")"
done
say "   The test's same_schema W6 compares exactly this string between nodes"
say "   and names the ones that differ."
say

say "== undo =="
say "   Nothing undoes an applied version (sge_worker.md section 8). sw_t"
say "   carries column e from here on; to take it back out, write a NEW"
say "   forward version that drops it and roll that."
say "   This script changed no configuration row and restarted nothing but"
say "   the node you named. If it was interrupted between step 1 and step 4,"
say "   $NODE_AWAY is still stopped: run \$START_CMD."
