#!/usr/bin/env sh
# A failure halts the roll, and the halt is written on every node. Two cases:
# a script that fails on one node, and a node that cannot even write its row.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this file and its README show NO OUTPUT at all.
# What it does is W4 and W16 of yt-cluster-lite/tests/topology/38_sge_worker.sh,
# which do run, unattended, in the nightly's second topology group
# (topology/run_a.sh, PART_2). Here the same sequence is driven by psql, and
# the failed node is stopped by a command you supply rather than by the test's
# container fixture.
#
#   export NODE_ORIGIN=...   # a follower: the roll's origin
#   export NODE_FAIL=...     # another follower: the one the script fails on
#   export NODE_LEADER=...   # the leader: it must never be reached
#   export NODES="n1 n2 n3"  # every node, for reading the rows back
#   export YX_DB=app
#   export SRC=/tmp/sge_w    # module M's source_dir
#   export STOP_CMD="..."    # how to stop NODE_FAIL, e.g. 'ssh n3 systemctl stop ytserv'
#   export START_CMD="..."   # how to start it again
#   sh halt.sh
#
# It needs module M to hold a row already (ex/p2/13-one-row/module_m.sql) and
# it HALTS A ROLL on purpose, twice. A halted roll refuses every later roll
# until an operator clears it, so do not run this on a cluster anyone else is
# deploying to. The last block clears both halts.

set -u
: "${NODE_ORIGIN:?set NODE_ORIGIN NODE_FAIL NODE_LEADER NODES STOP_CMD START_CMD}"
: "${NODE_FAIL:?set NODE_FAIL}"
: "${NODE_LEADER:?set NODE_LEADER}"
: "${NODES:?set NODES to every node address, space separated}"
: "${STOP_CMD:?set STOP_CMD to the command that stops NODE_FAIL}"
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
op_id() { # op_id <node> <version>
	q "$1" "select id from $HIST
	          where coalesce(target, '') = '' and version = '$2'
	            and msg like 'yt:%' order by id limit 1"
}
sge_state() {
	q "$1" "select value from json_to_recordset(yt_info('E'))
	          as x(name text, module text, value text) where name = 'sge'"
}
failed_rows() { # failed_rows: what every node holds that blocks a migration
	for n in $NODES; do
		say "   $n: $(q "$n" "select coalesce(string_agg(coalesce(target,'(no target)') || ' ' || msg, ' | '), '(none)')
		                        from $HIST where msg like 'yt:failed%'")"
	done
}
wait_msg() { # wait_msg <node> <version> <prefix> <seconds>
	i=0
	while [ "$i" -lt "$4" ]; do
		case "$(msg_of "$1" "$2")" in "$3"*) return 0;; esac
		sleep 2
		i=$((i + 2))
	done
	return 1
}
wait_op() { # wait_op <node> <version> <prefix> <seconds>
	i=0
	while [ "$i" -lt "$4" ]; do
		case "$(op_msg "$1" "$2")" in "$3"*) return 0;; esac
		sleep 2
		i=$((i + 2))
	done
	return 1
}

say "== case 1: a script that fails on one node =="
say "   origin $NODE_ORIGIN, failing node $NODE_FAIL, leader $NODE_LEADER"
say "   V2_0__block.sql must already be in $SRC on every node."
say
say "-- 1a. stage the failure, with no fault injection"
q "$NODE_FAIL" "create table sw_block (x int)" >/dev/null
say "   sw_block created by hand on $NODE_FAIL alone, so the script's own"
say "   create table fails there and nowhere else."
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '2.0', 'yt:roll')" >/dev/null
say "   roll 2.0 written on $NODE_ORIGIN."
say
say "-- 1b. the failed node says why, in the database's words"
wait_msg "$NODE_FAIL" 2.0 yt:failed 120 || say "   W4 would fail here."
say "   $NODE_FAIL: $(msg_of "$NODE_FAIL" 2.0)"
sleep 6
say
say "-- 1c. the leader was never reached"
say "   $NODE_LEADER row for 2.0: [$(msg_of "$NODE_LEADER" 2.0)]"
say "   W4b asserts this is EMPTY. An empty result here is the serial roll's"
say "   whole value: the node whose stall costs most is untouched, and the"
say "   number of nodes carrying the new schema is known."
say
say "-- 1d. the halt on every node, not only on the one that failed"
failed_rows
say "   W4e asserts the operator's row begins 'yt:failed halted'."
say "   operator's row: $(op_msg "$NODE_ORIGIN" 2.0)"
say
say "-- 1e. a second roll, of another version, while this one is halted"
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '3.0', 'yt:roll')" >/dev/null
wait_op "$NODE_ORIGIN" 3.0 yt:failed 40 || say "   W4c would fail here: 3.0 was not refused."
say "   3.0's row: $(op_msg "$NODE_ORIGIN" 3.0)"
say "   W4c: refused, with the reason on the row - not left waiting, and not"
say "   marked done. A CI polling that row learns now rather than timing out."
q "$NODE_ORIGIN" "delete from $HIST where coalesce(target,'') = '' and version = '3.0'" >/dev/null
say
say "-- 1f. the failed node goes down, taking its own evidence with it"
say "   running: $STOP_CMD"
sh -c "$STOP_CMD"
sleep 45
say "   $NODE_LEADER row for 2.0: [$(msg_of "$NODE_LEADER" 2.0)]   -- W4f: still empty"
say "   $NODE_LEADER operator's row: $(op_msg "$NODE_LEADER" 2.0)"
say "   W4g asserts the leader still says halted. This is the duplication"
say "   earning its keep: the only node that knew the reason first-hand is"
say "   switched off, and nothing has moved on."
say "   running: $START_CMD"
sh -c "$START_CMD"
say

say "== case 2: a node that cannot even write its row =="
say "   V80_0__cw.sql must already be in $SRC on every node."
say "-- 2a. clear case 1 first, by retry"
q "$NODE_FAIL" "drop table if exists sw_block" >/dev/null
q "$NODE_FAIL" "update $HIST set msg = 'yt:pending', ok = false
                 where target = (select value from json_to_recordset(yt_info('E'))
                                   as x(name text, module text, value text)
                                  where name = 'self')
                   and version = '2.0'" >/dev/null
say "   set back on $NODE_FAIL. A leader takes it up within 15 s (LEAD_CHECK)."
i=0
while [ "$i" -lt 180 ]; do
	[ "$(op_msg "$NODE_ORIGIN" 2.0)" = "yt:done" ] && break
	sleep 5
	i=$((i + 5))
done
say "   operator's row for 2.0: $(op_msg "$NODE_ORIGIN" 2.0)   -- W4d, W4h"
say "   and the halted rows on the other nodes turned done with it:"
failed_rows
say
say "-- 2b. roll 80.0, then take the history table away from one node"
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '80.0', 'yt:roll')" >/dev/null
q "$NODE_FAIL" "alter table $HIST rename to sw_hist_away" >/dev/null
say "   $NODE_FAIL now has no history table to write its row in."
wait_op "$NODE_ORIGIN" 80.0 "yt:failed halted" 150 || say "   W16 would fail here."
say "   operator's row: $(op_msg "$NODE_ORIGIN" 80.0)"
say "   W16 asserts it is halted; W16a asserts it contains 'does not exist' -"
say "   PostgreSQL's own words, carried from a node that had nowhere to"
say "   record them. The node answers with that failure for 60 s"
say "   (UNRUN_SHOWN), which is what halts the roll."
say "   $NODE_LEADER row for 80.0: [$(msg_of "$NODE_LEADER" 80.0)]   -- W16b: empty"
say
say "-- 2c. fix it, then set the OPERATOR's row back, not a node's"
q "$NODE_FAIL" "alter table public.sw_hist_away rename to sge_history" >/dev/null
say "   waiting 62 s: what the node said has to go by first."
sleep 62
ID="$(op_id "$NODE_ORIGIN" 80.0)"
q "$NODE_ORIGIN" "update $HIST set msg = 'yt:roll', ok = false where id = $ID" >/dev/null
say "   operator's row $ID set back to yt:roll."
i=0
while [ "$i" -lt 240 ]; do
	left=""
	for n in $NODES; do
		case "$(msg_of "$n" 80.0)" in yt:done*) ;; *) left="$left $n";; esac
	done
	[ -z "$left" ] && break
	sleep 5
	i=$((i + 5))
done
for n in $NODES; do say "   $n: $(msg_of "$n" 80.0)"; done
say "   W16c: it finishes on every node."
say

say "== clearing up =="
say "   Both halts above are cleared by the script itself, by retry. If it"
say "   was interrupted, clear them by hand with halt_rows.sql, section 7,"
say "   and check that NOTHING is left here on any node:"
failed_rows
say
say "   Nothing undoes an applied version: sw_t carries columns from 2.0 and"
say "   80.0 from here on, and sw_block exists everywhere. Drop sw_block if"
say "   you want to run case 1 again."
say "   If $NODE_FAIL is still stopped, run \$START_CMD. If its history table"
say "   is still named sw_hist_away, rename it back - a node in that state"
say "   halts every roll."
