#!/bin/sh
# 14-gate-vs-check: one drift, both instruments, three times.
#
# Phase 1 stages a column on one follower and reads BOTH signals: the gate's
# yt_info('W') and a yt:dump check row. Phase 2 stages a column the leader has
# wider instead, which the gate reads as Amendable - no drift to act on - while
# a check still names the node. Phase 3 converges and reads again, which is
# where the gate clears unaided.
#
#   export NODES="n1 n2 n3"     # every node
#   export LEADER=n1            # read as a control, never written to
#   export DRIFT=n2             # a FOLLOWER: the drift goes here
#   export PEER=n3              # a FOLLOWER: the control table's node
#   export YX_DB=app
#   sh drift.sh
#
# Before running it: sb_t and sb_ok registered for reconciliation with repair
# on, on every node, and module M configured so a yt:dump check can run. This
# script registers nothing - registration is a cluster-wide change and it will
# not make one silently.
#
# It puts one node out of step with the cluster on purpose and converges again
# at the end. An interrupted run leaves either `alter table sb_t drop column
# drift` on one node or `alter table sb_t alter column v type text` on every
# node to undo by hand.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this script's output appears nowhere.
set -u

: "${NODES:?set NODES to every node's address}"
: "${LEADER:?set LEADER to the leader's address}"
: "${DRIFT:?set DRIFT to a follower - the drift goes there}"
: "${PEER:?set PEER to another follower - the control}"
DB="${YX_DB:-app}"
WAIT="${WAIT:-200}"

q() { printf '%s\n' "$2" | psql -X -tAq -v ON_ERROR_STOP=1 -d "$DB" -h "$1" 2>&1; }

# the W report as TEXT, not parsed: see the README on the invalid-JSON defect
w_rows() { q "$1" "select yt_info('W')"; }
w_named() { # w_named <node> <name>
	q "$1" "select left(value, 240) from json_to_recordset(yt_info('W')::json) \
as x(name text, value text) where name = '$2'"
}

check() { # check <node> -> "<id>\t<verdict>"
	id="$(q "$1" "insert into public.sge_history (source, source_type, version, msg) \
values ('check', 'Y', '0', 'yt:dump') returning id")"
	case "$id" in ''|*[!0-9]*) printf '?\t[%s]\n' "$id"; return ;; esac
	i=0
	while [ "$i" -lt "$WAIT" ]; do
		m="$(q "$1" "select msg from public.sge_history where id = $id")"
		case "$m" in yt:dump|'') : ;; *) break ;; esac
		i=$((i + 2)); sleep 2
	done
	printf '%s\t%s\n' "$id" "$m"
}

both() { # both <label>
	echo "   -- signal 1: the gate, read on $DRIFT"
	echo "      sb_t:        [$(w_named "$DRIFT" public.sb_t)]"
	echo "      sb_ok:       [$(w_named "$DRIFT" public.sb_ok)]"
	echo "      checked:     [$(w_named "$DRIFT" checked)]"
	echo "      fragment:    [$(w_named "$DRIFT" public.sb_t.fragment)]"
	echo "   -- and on $LEADER, which is the reference and must see nothing"
	echo "      checked:     [$(w_named "$LEADER" checked)]"
	echo "   -- signal 2: a yt:dump check row, written on $DRIFT"
	r="$(check "$DRIFT")"
	ID="$(printf '%s' "$r" | cut -f1)"
	echo "      id=$ID  verdict=[$(printf '%s' "$r" | cut -f2)]"
	[ "$ID" = "?" ] || q "$DRIFT" "select '      ' || node || '  ' || state \
from public.sge_history_check where history_id = $ID order by node"
}

echo "== 0. nothing staged: the gate silent, the check yt:same =="
both baseline

echo
echo "== 1. a column on $DRIFT alone =="
echo "   DDL does not travel on the replication path, so one ALTER TABLE on one"
echo "   node IS the divergence. Nothing has to be staged."
q "$DRIFT" "alter table sb_t add column drift text" >/dev/null
sleep 6
both "one column"
cat <<'TXT'
   expect: the gate names sb_t with a suggested ignore_col holding `drift`, does
   NOT name sb_ok beside it, the leader reports no discrepancy at all, and the
   dump check names the same node. Both instruments agree here, which is the
   easy case and the reason the next phase exists.
TXT
q "$DRIFT" "alter table sb_t drop column drift" >/dev/null
sleep 8

echo
echo "== 2. a column SchemaGuard would widen - the two instruments disagree =="
echo "   First make v a varchar on every node, so the nodes agree again:"
for n in $NODES; do
	q "$n" "alter table sb_t alter column v type varchar(100)" >/dev/null
done
sleep 6
echo "   the gate with every node at varchar(100): [$(w_named "$DRIFT" checked)]"
echo
echo "   Now NARROW it on $DRIFT alone. The gate asks what SchemaGuard would do"
echo "   applying the LEADER's definition here: varchar(20) -> varchar(100) is a"
echo "   size extension, which it amends under the default sg_migration row, so"
echo "   the verdict is Amendable and the compare runs. The TEXT still differs."
q "$DRIFT" "alter table sb_t alter column v type varchar(20)" >/dev/null
sleep 6
both "a column the leader has wider"
cat <<'TXT'
   expect: the gate SILENT about sb_t - Amendable permits the compare - and the
   dump check NAMING the drifted node. That pair is the whole point of this
   directory: a clean gate is not a clean schema, and a node a check names is
   not always a drift to act on.

   The other direction is the opposite pair and is worth staging by hand after
   this: make v varchar(200) on the drifted node instead, so it is WIDER than
   the leader's. To SchemaGuard applying the leader's definition that is a size
   CUT, refused without with_size_cut, so the verdict is Differs and the gate
   blocks - and the check names the node too. Both instruments agree there.
TXT
for n in $NODES; do
	q "$n" "alter table sb_t alter column v type text" >/dev/null
done
sleep 8

echo
echo "== 3. converged: the gate clears unaided =="
both "after converging"
cat <<'TXT'
   expect: no row for sb_t, a `checked` row instead, and the dump check back to
   yt:same. A verdict still there means it is cached and nothing invalidated it:
   a Clear verdict lives up to 15 minutes, a Differs is asked again after 30
   seconds, and a DDL statement on THIS node voids it at once through the
   extension's ddl_command_end event trigger - so only another node's DDL waits
   for the time to pass.
TXT

cat <<'TXT'

What neither phase does: hold anything back. The gate holds the table out of
ROW comparison and nothing else - writes keep going - and a check row holds
back no roll at all. ex/p2/12-gate/ is the gate on its own, from the chapter
that argues for it.
TXT
