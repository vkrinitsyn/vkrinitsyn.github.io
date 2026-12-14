#!/usr/bin/env sh
# All at once against in turn, told apart by the spread between the nodes'
# executed_on timestamps - and then a failure in the mode, which stops
# nothing.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this file and its README show NO OUTPUT at all.
# What it does is W8 and W9 of yt-cluster-lite/tests/topology/38_sge_worker.sh,
# which do run, unattended, in the nightly's second topology group
# (topology/run_a.sh, PART_2). Here the same sequence is driven by psql, and
# the spread is computed by awk rather than by the test's python one-liner.
#
#   export NODE_ORIGIN=...   # a follower: the roll's origin
#   export NODE_FAIL=...     # another follower: the one version 8.0 fails on
#   export NODES="n1 n2 n3"  # every node, for reading the rows back
#   export YX_DB=app
#   export SRC=/tmp/sge_w    # module M's source_dir, the four scripts in it
#   sh all_at_once.sh
#
# It WRITES AND REMOVES the C row sge_all_at_once, which changes how every
# roll in the cluster behaves while it is set, and it halts a roll on purpose
# in step 3. It needs module M to hold a row already
# (ex/p2/13-one-row/module_m.sql). The last block clears up.
#
# Read the README's "what it cannot show" before reporting any number this
# script prints. The spreads are tolerances that tell one mode from the other;
# they are not the cost of a roll, and no source publishes that.

set -u
: "${NODE_ORIGIN:?set NODE_ORIGIN NODE_FAIL NODES}"
: "${NODE_FAIL:?set NODE_FAIL}"
: "${NODES:?set NODES to every node address, space separated}"
DB="${YX_DB:-app}"
SRC="${SRC:-/tmp/sge_w}"
HIST=public.sge_history

say() { printf '%s\n' "$*"; }
q() { psql -X -tAq -v ON_ERROR_STOP=1 -h "$1" -d "$DB" -c "$2" 2>&1; }

msg_of() { # msg_of <node> <version>
	q "$1" "select msg from $HIST
	          where target = (select value from json_to_recordset(yt_info('E'))
	                            as x(name text, module text, value text)
	                           where name = 'self')
	            and version = '$2' order by id desc limit 1"
}
when_of() { # when_of <node> <version>: epoch seconds, as the test reads them
	q "$1" "select extract(epoch from executed_on) from $HIST
	          where target = (select value from json_to_recordset(yt_info('E'))
	                            as x(name text, module text, value text)
	                           where name = 'self')
	            and version = '$2' order by id desc limit 1"
}
op_msg() { # op_msg <node> <version>
	q "$1" "select msg from $HIST
	          where coalesce(target, '') = '' and version = '$2'
	            and msg like 'yt:%' limit 1"
}
sge_state() {
	q "$1" "select value from json_to_recordset(yt_info('E'))
	          as x(name text, module text, value text) where name = 'sge'"
}
setting_now() { # setting_now <node>: the C row as that node has it
	q "$1" "select value from json_to_recordset(yt_info('E'))
	          as x(name text, module text, value text) where name = 'cfg.sge_all_at_once'"
}
spread() { # spread <version>: max - min of every node's executed_on, seconds
	for n in $NODES; do when_of "$n" "$1"; done |
		awk 'NF { if (mn == "" || $1 < mn) mn = $1; if ($1 > mx) mx = $1 }
		     END { if (mn == "") print "no rows"; else printf "%d\n", mx - mn }'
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
await_setting() { # await_setting <value>: every node has it
	i=0
	while [ "$i" -lt 60 ]; do
		left=""
		for n in $NODES; do
			[ "$(setting_now "$n")" = "$1" ] || left="$left $n"
		done
		[ -z "$left" ] && return 0
		sleep 2
		i=$((i + 2))
	done
	say "   the setting has not reached:$left - stopping, a comparison now"
	say "   would measure the sync path rather than the mode."
	return 1
}
set_mode() { # set_mode <value>: through the sync path, on the origin
	q "$NODE_ORIGIN" "begin;
	  delete from yt_config where module = 'C' and name = 'sge_all_at_once';
	  insert into yt_config (name, module, value) values ('sge_all_at_once', 'C', '$1');
	  select yt_complete(true);
	  commit;" >/dev/null
}

say "== 0. how many nodes, and what they are =="
N=0; for n in $NODES; do N=$((N + 1)); done
say "   $N nodes: $NODES"
say "   The test's container fixture defaults to six (topology/env.sh line 60)."
say "   Every tolerance below was chosen against that count. On three nodes a"
say "   serial roll's spread is smaller, so REPORT YOUR NODE COUNT with any"
say "   number this script prints."
say "   The four scripts must already be in $SRC on every node."
say

say "== 1. every roll all at once: setting '*' =="
set_mode '*'
await_setting '*' || exit 1
for n in $NODES; do say "   $n cfg.sge_all_at_once: $(setting_now "$n")"; done
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '7.0', 'yt:roll')" >/dev/null
say "   roll 7.0 written. Each node's script is a 6 s pg_sleep."
i=0
while [ "$i" -lt 60 ]; do
	say "   t+${i}s  operator's row: $(op_msg "$NODE_ORIGIN" 7.0)"
	for n in $NODES; do say "          $n: $(msg_of "$n" 7.0)"; done
	[ "$(op_msg "$NODE_ORIGIN" 7.0)" = "yt:done" ] && break
	sleep 5
	i=$((i + 5))
done
wait_all 7.0 yt:done 120 || say "   W8 would fail here."
say "   every node's executed_on:"
for n in $NODES; do say "     $n $(when_of "$n" 7.0)"; done
say "   spread: $(spread 7.0) s"
say "   W8b asserts under 12 s, each node sleeping 6 s. Note what the rows"
say "   looked like while it ran: in this mode every node is told together,"
say "   so the per-node yt:pending rows appear together instead of one at a"
say "   time."
say

say "== 2. the same mode, a failure on one node =="
q "$NODE_FAIL" "create table sw_block (x int)" >/dev/null
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '8.0', 'yt:roll')" >/dev/null
i=0
while [ "$i" -lt 120 ]; do
	case "$(msg_of "$NODE_FAIL" 8.0)" in yt:failed*) break;; esac
	sleep 2
	i=$((i + 2))
done
say "   $NODE_FAIL: $(msg_of "$NODE_FAIL" 8.0)   -- W8c"
for n in $NODES; do
	[ "$n" = "$NODE_FAIL" ] && continue
	say "   $n: $(msg_of "$n" 8.0)"
done
say "   W8d asserts every OTHER node finishes. In turn, this failure would"
say "   have halted the roll with the leader untouched; here it stops"
say "   nothing, and a bad migration has reached every node that could take"
say "   it. That is the concession, in one screen."
say "   $NODE_ORIGIN sge: $(sge_state "$NODE_ORIGIN")"
say
say "-- clearing it, by retry"
q "$NODE_FAIL" "drop table if exists sw_block" >/dev/null
q "$NODE_FAIL" "update $HIST set msg = 'yt:pending', ok = false
                 where target = (select value from json_to_recordset(yt_info('E'))
                                   as x(name text, module text, value text)
                                  where name = 'self')
                   and version = '8.0'" >/dev/null
wait_all 8.0 yt:done 180 || say "   W8e would fail here."
say "   operator's row: $(op_msg "$NODE_ORIGIN" 8.0)   -- W8f"
say "   $NODE_ORIGIN sge: $(sge_state "$NODE_ORIGIN")   -- W8g: no longer halted"
say

say "== 3. by table: the named roll and its control =="
set_mode 'public.sw_named'
await_setting 'public.sw_named' || exit 1
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('public.sw_named', 'Y', '9.0', 'yt:roll')" >/dev/null
wait_all 9.0 yt:done 180 || say "   W9 would fail here."
say "   9.0, source 'public.sw_named', 4 s each: spread $(spread 9.0) s"
say "   W9b asserts under 8 s."
q "$NODE_ORIGIN" "insert into $HIST (source, source_type, version, msg)
                  values ('roll', 'Y', '10.0', 'yt:roll')" >/dev/null
wait_all 10.0 yt:done 240 || say "   W9c would fail here."
say "   10.0, source 'roll', 3 s each: spread $(spread 10.0) s"
say "   W9d asserts AT LEAST 9 s. The two numbers answer each other: one"
say "   setting, two rolls, and the only difference is what the row's source"
say "   says."
say

say "== clearing up =="
q "$NODE_ORIGIN" "begin;
  delete from yt_config where module = 'C' and name = 'sge_all_at_once';
  select yt_complete(true);
  commit;" >/dev/null
say "   sge_all_at_once removed; the mode is off, which is the default."
for n in $NODES; do say "   $n cfg.sge_all_at_once: [$(setting_now "$n")]"; done
say "   Check this is empty on every node before leaving the cluster: a roll"
say "   someone else starts while it is set goes all at once without them"
say "   choosing that."
say
say "   Nothing undoes an applied version. sw_t carries column g from 7.0,"
say "   sw_block exists everywhere from 8.0, and 9.0 and 10.0 changed no"
say "   schema. Versions 7.0 to 10.0 stay in every node's history."
say "   Anything left blocking a migration:"
for n in $NODES; do
	say "   $n: $(q "$n" "select coalesce(string_agg(coalesce(target,'(no target)') || ' ' || msg, ' | '), '(none)')
	                        from $HIST where msg like 'yt:failed%'")"
done
