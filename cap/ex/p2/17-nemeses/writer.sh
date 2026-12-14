#!/usr/bin/env sh
# The writer for 17-nemeses: one cluster write a third of a second, round robin
# over the three nodes, and a log of what the client was TOLD.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so nothing in this directory shows any output.
#
#   sh writer.sh <log file> <stop file>
#
# It ends when the stop file appears. NODE1 NODE2 NODE3 and YX_DB come from the
# environment, as nemesis.sh exports them.
#
# ## Why the outcome has three values and not two
#
# Taken from yt-cluster-lite/tests/topology/38_sge_worker.sh, its `cw_ack`. A write
# counts as ACKNOWLEDGED only when psql printed no error AND the command ended
# with status 0. The second half is not belt and braces: on the nightly of
# 2026-11-18 a `docker exec` killed along with its container ended 137 having
# printed nothing, was counted as acknowledged, and became W10d's one lost
# write - a fault in the harness's accounting, not in the cluster. A client that
# is never told anything has not been told its write committed.
#
#   ack      psql said nothing and ended 0: the client was told it committed
#   unknown  psql said nothing and did not end 0: nobody was told anything
#   <error>  psql said something: the client was told it did not commit
#
# Only `ack` lines are the oracle. `unknown` lines are logged and counted and
# never judged, because either outcome is correct for them.
set -u
LOG="${1:?usage: writer.sh <log file> <stop file>}"
STOP="${2:?usage: writer.sh <log file> <stop file>}"
: "${NODE1:?set NODE1 NODE2 NODE3}"
: "${NODE2:?set NODE2}"
: "${NODE3:?set NODE3}"
DB="${YX_DB:-app}"
T="${NEM_TABLE:-nem_load}"
ALL="$NODE1 $NODE2 $NODE3"

id=0
: > "$LOG"
while [ ! -e "$STOP" ]; do
	id=$((id + 1))
	# round robin: i = id mod 3, the node it is sent to
	i=$((id % 3)); n=1
	for x in $ALL; do [ "$n" = "$((i + 1))" ] && node="$x"; n=$((n + 1)); done
	out="$(psql -X -tAq -v ON_ERROR_STOP=1 -h "$node" -d "$DB" \
		-c "begin; insert into $T (id, v) values ($id, 'w$id'); select yt_complete(true); commit;" 2>&1)"
	rc=$?
	err="$(printf '%s\n' "$out" | grep -m1 -E 'ERROR:|FATAL:|PANIC:|psql: error|server closed the connection' || true)"
	if [ -n "$err" ]; then
		printf '%s %s %s refused %s\n' "$(date +%s)" "$id" "$node" "$err" >> "$LOG"
	elif [ "$rc" = 0 ]; then
		printf '%s %s %s ack\n' "$(date +%s)" "$id" "$node" >> "$LOG"
	else
		printf '%s %s %s unknown rc=%s\n' "$(date +%s)" "$id" "$node" "$rc" >> "$LOG"
	fi
	sleep 0.3
done
