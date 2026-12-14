#!/usr/bin/env sh
# One row starts a roll across the cluster: module M set, the table and the
# trigger appearing, the worker moving off -> idle, the insert on a follower,
# the per-node rows appearing one at a time, and the executed_on order read
# back twice - from a follower, then from the leader.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this file and its README show NO OUTPUT at all.
# What it does is W1, W2c, W3 and W7 of
# yt-cluster-lite/tests/topology/38_sge_worker.sh, which do run, unattended, in the
# nightly's second topology group (topology/run_a.sh, PART_2). Here the same
# sequence is driven by psql instead of the repository's fixture helpers.
#
#   export NODE_ORIGIN=...   # a follower: the roll's origin, and it applies first
#   export NODE_LEADER=...   # the leader: it applies LAST
#   export NODES="n1 n2 n3"  # every node, for reading the rows back
#   export YX_DB=app
#   export SRC=/tmp/sge_w    # the script source directory, module M's source_dir
#   sh one_row.sh
#
# It writes module M's source_dir, which is a cluster-wide configuration row,
# and leaves the cluster on version 6.0 with two columns added to sw_t. The
# last block of this file is the undo.

set -u
: "${NODE_ORIGIN:?set NODE_ORIGIN NODE_LEADER NODES}"
: "${NODE_LEADER:?set NODE_LEADER}"
: "${NODES:?set NODES to every node address, space separated}"
DB="${YX_DB:-app}"
SRC="${SRC:-/tmp/sge_w}"
HIST=public.sge_history

say() { printf '%s\n' "$*"; }
q() { psql -X -tAq -v ON_ERROR_STOP=1 -h "$1" -d "$DB" -c "$2" 2>&1; }

# A node is named by its own uuid and the service refuses any other name. The
# uuid is deterministic - uuid5 of the cluster namespace and the host, so none
# is ever written into a config file (yt-cluster-lite/tests/topology/env.sh, lines
# 169 to 172) - and it is reported back as the `self` row of yt_info('E')
# (ytserv state/stat.rs, the DetailInfo arm). These statements read it from
# the node rather than taking it as an argument, which is also why a node
# cannot be asked about another node's rows by accident.
self_uuid() {
	q "$1" "select value from json_to_recordset(yt_info('E'))
	          as x(name text, module text, value text) where name = 'self'"
}
msg_of() { # msg_of <node> <version>: that node's own row
	q "$1" "select msg from $HIST
	          where target = (select value from json_to_recordset(yt_info('E'))
	                            as x(name text, module text, value text)
	                           where name = 'self')
	            and version = '$2' order by id desc limit 1"
}
when_of() { # when_of <node> <version>: when that node marked its own row
	q "$1" "select extract(epoch from executed_on) from $HIST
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
every_row() { # every_row <version>: what each node says about it, now
	for n in $NODES; do say "   $n: $(msg_of "$n" "$1")"; done
}
wait_all() { # wait_all <version> <message> <seconds>
	v="$1"; m="$2"; t="$3"; i=0
	while [ "$i" -lt "$t" ]; do
		left=""
		for n in $NODES; do
			case "$(msg_of "$n" "$v")" in "$m"*) ;; *) left="$left $n";; esac
		done
		[ -z "$left" ] && return 0
		sleep 2
		i=$((i + 2))
	done
	say "   still not $m on:$left"
	return 1
}

say "== 0. the worker before module M holds anything =="
for n in $NODES; do say "   $n sge: $(sge_state "$n")"; done
say "   W2c asserts this is 'off'."
say

say "== 1. module M, through the sync path, on one node =="
say "   Not written by this script: turning the worker on is a cluster-wide"
say "   change and belongs to an operator, not to an example. Run this once,"
say "   on any node, then re-run this script:"
say
say "     begin;"
say "     insert into yt_config (name, module, value)"
say "     values ('source_dir', 'M', '$SRC');"
say "     select yt_complete(true);"
say "     commit;"
say
left=""
for n in $NODES; do
	[ "$(q "$n" "select count(*) from pg_trigger where tgname = 'yt_sge_roll'
	               and tgrelid = to_regclass('$HIST')")" = "1" ] || left="$left $n"
done
if [ -n "$left" ]; then
	say "   the history table and its trigger are not yet on:$left"
	say "   W1 waits up to 90 s for them. Stopping here."
	exit 1
fi
say "   the history table and its trigger are on every node (W1)."
for n in $NODES; do say "   $n sge: $(sge_state "$n")   -- W1b expects idle"; done
say

say "== 2. the scripts, on every node =="
say "   This script will not copy files into your hosts. Put V1_0__a.sql and"
say "   V6_0__f.sql from this directory into $SRC on EVERY node, readable by"
say "   the login ytserv connects as, then re-run. sge executes scripts"
say "   through psql, and for a git source through git, so both binaries must"
say "   be on every node (sge_worker.md section 1)."
for n in $NODES; do
	say "   $n: $SRC listed from the node is the operator's to check"
done
say

say "== 3. the insert, on a follower. The leader is not required. =="
say "   the origin is $NODE_ORIGIN, uuid $(self_uuid "$NODE_ORIGIN")"
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '1.0', 'yt:roll')" >/dev/null
say "   row written. The trigger wakes this node's ytserv on the commit; it"
say "   would also be found within 5 s without the trigger."
say

say "== 4. the rows as they are grown, not as they were planned =="
say "   Each node's local worker creates its OWN yt:pending row when it is"
say "   told, and marks the same row when its run ends. Nothing writes them"
say "   up front, so in a serial roll they appear one at a time."
i=0
while [ "$i" -lt 40 ]; do
	say "   t+${i}s  operator's row: $(op_msg "$NODE_ORIGIN" 1.0)"
	every_row 1.0
	say "          $NODE_ORIGIN sge: $(sge_state "$NODE_ORIGIN")"
	[ "$(op_msg "$NODE_ORIGIN" 1.0)" = "yt:done" ] && break
	sleep 5
	i=$((i + 5))
done
wait_all 1.0 yt:done 120 || say "   W3 would fail here."
say "   W3e expects the operator's row at yt:done, W3f the worker idle again."
say

say "== 5. the order, by timestamp. Two assertions, not one. =="
say "   origin $NODE_ORIGIN at $(when_of "$NODE_ORIGIN" 1.0)"
say "   leader $NODE_LEADER at $(when_of "$NODE_LEADER" 1.0)"
for n in $NODES; do say "   $n at $(when_of "$n" 1.0)"; done
say "   W3c: the origin's is <= every other node's."
say "   W3d: every node's is <= the leader's."
say "   Report both. A roll that reached the leader first has lost the whole"
say "   point of the ordering, and one number cannot say so."
say

say "== 6. the same roll from the leader =="
q "$NODE_LEADER" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '6.0', 'yt:roll')" >/dev/null
wait_all 6.0 yt:done 180 || say "   W7 would fail here."
say "   leader $NODE_LEADER at $(when_of "$NODE_LEADER" 6.0)"
for n in $NODES; do say "   $n at $(when_of "$n" 6.0)"; done
say "   W7b: the leader's is <= every other node's. If the origin is the"
say "   leader, the roll starts on the leader."
say

say "== 7. the rows that start nothing =="
say "   starts_nothing.sql in this directory is the three of them, with what"
say "   W3g asserts after the first. Run it on one node."
say

say "== undo =="
say "   Nothing undoes an applied version: there is no down migration, and"
say "   sge's rollback is inside a script (sge_worker.md section 8). sw_t"
say "   carries columns a and f from here on. What CAN be undone is the"
say "   switch, which stops rolls cluster-wide:"
say
say "     begin;"
say "     delete from yt_config where module = 'M';"
say "     select yt_complete(true);"
say "     commit;"
say
say "   and the scripts: rm $SRC/V1_0__a.sql $SRC/V6_0__f.sql on every node."
say "   To take sw_t back to where it started, write a NEW forward version"
say "   that drops the columns, and roll that. Chapter 12 is why."
