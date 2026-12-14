#!/usr/bin/env sh
# A roll from a row: the insert, each node's history rows as it goes, then a
# deliberate failure and the operator's set-back.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this file and its README show no output at all.
# What it does is W3 and W4 of yt-cluster-lite/tests/topology/38_sge_worker.sh,
# which do run - in the nightly's second topology group (topology/run_a.sh,
# PART_2) - driven by psql instead of the repository's fixture helpers.
#
#   export NODE_ORIGIN=...   # a follower: the roll's origin, and it applies first
#   export NODE_LEADER=...   # the leader: it applies LAST
#   export NODE_FAIL=...     # another follower: the one version 2.0 fails on
#   export NODES="n1 n2 n3"  # every node, for reading the rows back
#   export YX_DB=app
#   export SRC=/tmp/sge_w    # the script source directory, module M's source_dir
#   sh roll.sh
#
# It writes two scripts into $SRC on every node, rolls 1.0 and 2.0, and leaves
# the cluster on 2.0 with sw_block created everywhere. It changes module M's
# source_dir, which is a configuration row, so read the end of this file before
# running it on anything you care about.

set -u
: "${NODE_ORIGIN:?set NODE_ORIGIN NODE_LEADER NODE_FAIL NODES}"
: "${NODE_LEADER:?set NODE_LEADER}"
: "${NODE_FAIL:?set NODE_FAIL}"
: "${NODES:?set NODES to every node address, space separated}"
DB="${YX_DB:-app}"
SRC="${SRC:-/tmp/sge_w}"
HIST=public.sge_history

say() { printf '%s\n' "$*"; }
q() { psql -X -tAq -v ON_ERROR_STOP=1 -h "$1" -d "$DB" -c "$2" 2>&1; }

# This node's own row for a version. A node reads only rows naming itself, so
# the rows a physical copy brings from the node it was cloned from are not its
# own (sge_worker.md section 5).
#
# `target` is the node's uuid. A node is named by its own uuid and the service
# refuses any other name; the uuid is deterministic - uuid5 of the cluster's
# namespace and the host, so none is ever written into a config file
# (yt-cluster-lite/tests/topology/env.sh). It is also reported: the `self` row of
# yt_info('E') is this node's uuid (ytserv state/stat.rs, the DetailInfo arm),
# which is why these statements read it back rather than taking it as an
# argument.
msg_of() {
	q "$1" "select msg from $HIST
	          where target = (select value from json_to_recordset(yt_info('E'))
	                            as x(name text, module text, value text)
	                           where name = 'self')
	            and version = '$2' order by id desc limit 1"
}
# The operator's row has no target.
op_msg() {
	q "$1" "select msg from $HIST
	          where coalesce(target, '') = '' and version = '$2'
	            and msg like 'yt:%' limit 1"
}
sge_state() {
	q "$1" "select value from json_to_recordset(yt_info('E'))
	          as x(name text, module text, value text) where name = 'sge'"
}
every_row() { # every_row <version>: what each node says about it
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

say "origin $NODE_ORIGIN, leader $NODE_LEADER (applies last), failing node $NODE_FAIL"
say ""

# -- the scripts, on every node ----------------------------------------------
# A folder or a zip on the origin alone is carried to the others over gRPC
# (sge_worker.md section 3, and 38_sge_worker.sh W11 and W12). This script puts
# the files on every node itself, which keeps it to psql and one copy command,
# and leaves the carrying to the tests that assert it.
say "-- the scripts into $SRC on every node"
for n in $NODES; do
	say "   scp V1_0__a.sql V2_0__block.sql $n:$SRC/"
done
say "   (do that yourself: this script will not reach into your hosts)"
say ""

say "-- module M, which is what turns the worker on at all"
say "   On the leader, through the cluster write path:"
say ""
say "     begin;"
say "     insert into yt_config (name, module, value)"
say "       values ('source_dir', 'M', '$SRC');"
say "     select yt_complete(true);"
say "     commit;"
say ""
say "   Once module M holds a row, each node creates the history table and its"
say "   trigger in each of its databases, a node that joins later too."
say "   Then every node must answer 'idle':"
for n in $NODES; do say "   $n: sge = $(sge_state "$n")"; done
say ""

# -- W3: a roll from a follower ----------------------------------------------
say "-- W3 a roll of 1.0, started on a FOLLOWER. The leader is not required."
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '1.0', 'yt:roll')" >/dev/null
say "   the row is in. A trigger wakes that node's ytserv once it is committed,"
say "   and its worker starts there: that node is the origin, and the roll is"
say "   of the database the row was written in. The trigger only saves time -"
say "   each node also looks at its rows every 5 s."
say ""
say "   while it rolls, on the origin:"
say "   $NODE_ORIGIN: sge = $(sge_state "$NODE_ORIGIN")"
say "   (expect 'rolling <db> version 1.0: <n> of <m> nodes')"
wait_all 1.0 yt:done 120
say "   each node's own row for 1.0:"
every_row 1.0
say "   the operator's row:  $(op_msg "$NODE_ORIGIN" 1.0)   (expect yt:done)"
say "   the worker again:    $(sge_state "$NODE_ORIGIN")   (expect idle)"
say ""
say "   and the order. Each node's executed_on for its own 1.0 row:"
for n in $NODES; do
	say "   $n: $(q "$n" "select extract(epoch from executed_on) from $HIST
	                        where version = '1.0' and coalesce(target,'') <> ''
	                        order by id desc limit 1")"
done
say "   The origin's must be the earliest and the leader's the latest. That is"
say "   W3c and W3d, and the reason is in the chapter: a leader taking DDL"
say "   locks is the node whose stall costs most, and by the time it is reached"
say "   the change has been proven on every follower."
say ""

say "-- W3g a row for no node of the cluster starts nothing"
q "$NODE_ORIGIN" "insert into $HIST (source, target, source_type, version, msg)
                  values ('roll', 'nobody', 'Y', '0.1', 'yt:pending')" >/dev/null
sleep 8
say "   rows naming this node for 0.1: $(q "$NODE_ORIGIN" "select count(*) from $HIST
     where version = '0.1' and target = (select value from json_to_recordset(yt_info('E'))
       as x(name text, module text, value text) where name = 'self')")   (expect 0)"
q "$NODE_ORIGIN" "delete from $HIST where target = 'nobody'" >/dev/null
say "   Only a yt:roll row starts one, and the rows sge writes for its own"
say "   scripts never say yt:roll, so a roll cannot fan out."
say ""

# -- W4: a failure halts it --------------------------------------------------
say "-- W4 the deliberate failure: sw_block already exists on $NODE_FAIL"
q "$NODE_FAIL" "create table sw_block (x int)" >/dev/null
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '2.0', 'yt:roll')" >/dev/null
sleep 30
say "   $NODE_FAIL says:        $(msg_of "$NODE_FAIL" 2.0)"
say "   (expect yt:failed with PostgreSQL's own 'relation already exists')"
say "   the leader says:        [$(msg_of "$NODE_LEADER" 2.0)]"
say "   (expect EMPTY: the roll halted before reaching it - W4b)"
say "   the operator's row:     $(op_msg "$NODE_ORIGIN" 2.0)"
say "   (expect 'yt:failed halted <node>: <reason>' - W4e)"
say ""
say "   every node sees the halt, so nothing moves on if the failed node then"
say "   goes down. On each:"
for n in $NODES; do say "   $n: $(op_msg "$n" 2.0)"; done
say ""

say "-- W4c a second roll is refused while one is halted"
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '3.0', 'yt:roll')" >/dev/null
sleep 20
say "   3.0's operator row: $(op_msg "$NODE_ORIGIN" 3.0)"
say "   (expect yt:failed: refused. A yt:failed row blocks the next migration"
say "   by design - divergence should not compound quietly.)"
q "$NODE_ORIGIN" "delete from $HIST
                  where coalesce(target,'') = '' and version = '3.0'" >/dev/null
say ""

say "-- W4d the operator's set-back, which is the whole recovery"
say "   1. read the reason (above). 2. fix the node. 3. retry:"
q "$NODE_FAIL" "drop table sw_block" >/dev/null
q "$NODE_FAIL" "update $HIST set msg = 'yt:pending', ok = false
                  where version = '2.0'
                    and target = (select value from json_to_recordset(yt_info('E'))
                                    as x(name text, module text, value text)
                                   where name = 'self')" >/dev/null
say "   set back on $NODE_FAIL. A leader takes it up within 15 s, and at its"
say "   end the halted rows say yt:done."
wait_all 2.0 yt:done 180
every_row 2.0
say "   the operator's row: $(op_msg "$NODE_ORIGIN" 2.0)   (expect yt:done)"
say ""
say "   The alternative is to abandon it: on every node holding rows of that"
say "   version, set msg = 'yt:abandoned', ok = false, then fix the migration"
say "   and start a new roll at a LATER version. Deleting the rows is no"
say "   abandon: nodes that have it would disagree with those that do not, and"
say "   a leader would finish it. And nothing undoes an applied version - there"
say "   is no down migration, so after a roll that succeeded and was wrong the"
say "   only move is a new forward version."
say ""
say "   Never mark a row yt:done that did not actually apply. The history is"
say "   the only record of which nodes carry which schema, and a false entry"
say "   is worse than the failure it hides (sge_worker.md section 9, item 1)."
say ""

say "-- afterwards"
say "   The cluster is on 2.0 and sw_block exists on every node. To undo:"
say "   drop sw_block and sw_t on each node, delete their sge_history rows, and"
say "   remove the module M source_dir row through the cluster write path."
