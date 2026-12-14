#!/bin/sh
# 14-halt-recovery: a halt end to end, and the two ways out.
#
# It follows W4 of yt-cluster-lite/tests/topology/38_sge_worker.sh in that test's own
# order - stage the failure, roll, read the halt everywhere, take the failed
# node away, set back, finish - and then W15's abandon beside it, driven by psql
# instead of the repository's fixture helpers.
#
#   export NODES="n1 n2 n3 n4"   # every node
#   export ORIGIN=n1             # a FOLLOWER: the roll starts here
#   export LEADER=n2             # the leader, read but never written to
#   export FAIL=n3               # a FOLLOWER: the node the migration fails on
#   export YX_DB=app
#   export SRC=/tmp/sge_w        # module M's source_dir, on every node
#
#   sh halt.sh retry             # the halt, then the retry route
#   sh halt.sh abandon           # the halt, then the abandon route
#
# Before running it: `sw_t (id int primary key, v text)` on every node, module M
# configured with $SRC as its source, and V2_0__block.sql copied into $SRC on
# every node. This script does none of those.
#
# It APPLIES a schema version and deliberately halts a roll. Both routes leave
# the cluster recovered; an interrupted run leaves a halted roll, and retry.sql
# is how to get out of it by hand.
#
# `sh halt.sh stop-node` additionally stops and starts $FAIL, which needs
# whatever your lab uses to do that - this script will not guess.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL, no container
# runtime and no cluster.
set -u

ROUTE="${1:-retry}"
: "${NODES:?set NODES to every node's address}"
: "${ORIGIN:?set ORIGIN to a follower - the roll starts there}"
: "${LEADER:?set LEADER to the leader's address}"
: "${FAIL:?set FAIL to the follower the migration is to fail on}"
DB="${YX_DB:-app}"
VER="${VER:-2.0}"
NEXT="${NEXT:-3.0}"
LATER="${LATER:-2.1}"
WAIT="${WAIT:-180}"

q() { printf '%s\n' "$2" | psql -X -tAq -v ON_ERROR_STOP=1 -d "$DB" -h "$1" 2>&1; }
uuid_of() { q "$1" "select value from json_to_recordset(yt_info('E')::json) \
as x(name text, value text) where name = 'self'"; }
own_msg() { q "$1" "select msg from public.sge_history where target = '$(uuid_of "$1")' \
and version = '$2' order by id desc limit 1"; }
op_msg() { q "$1" "select msg from public.sge_history where coalesce(target,'') = '' \
and version = '$2' and msg like 'yt:%' limit 1"; }
say() { printf '\n== %s ==\n' "$1"; }

say "1. stage the failure on $FAIL - no fault injection, just a table"
q "$FAIL" "create table sw_block (x int)" >/dev/null
echo "  sw_block now exists on $FAIL and nowhere else."
echo "  V2_0__block.sql is 'create table sw_block (x int);' - it will fail there"
echo "  with PostgreSQL's own message and succeed everywhere else."

say "2. roll $VER from $ORIGIN"
q "$ORIGIN" "insert into public.sge_history (source, source_type, version, msg) \
values ('roll', 'Y', '$VER', 'yt:roll')" >/dev/null
i=0
while [ "$i" -lt "$WAIT" ]; do
	case "$(own_msg "$FAIL" "$VER")" in yt:failed*) break ;; esac
	i=$((i + 2)); sleep 2
done
echo "  $FAIL says: [$(own_msg "$FAIL" "$VER")]"

say "3. the halt, read on every node"
for n in $NODES; do
	printf '  %-20s own=[%s]  operator=[%s]\n' "$n" \
		"$(own_msg "$n" "$VER")" "$(op_msg "$n" "$VER")"
done
echo "  the leader's own row for $VER must be EMPTY: the roll halted before it."
echo "  $LEADER own row: [$(own_msg "$LEADER" "$VER")]"

say "4. a roll of another version is refused while this one is halted"
q "$ORIGIN" "insert into public.sge_history (source, source_type, version, msg) \
values ('roll', 'Y', '$NEXT', 'yt:roll')" >/dev/null
i=0
while [ "$i" -lt 40 ]; do
	case "$(op_msg "$ORIGIN" "$NEXT")" in yt:failed*) break ;; esac
	i=$((i + 2)); sleep 2
done
echo "  $NEXT: [$(op_msg "$ORIGIN" "$NEXT")]"
echo "  a second roll starting here would be the most serious finding available."
q "$ORIGIN" "delete from public.sge_history where coalesce(target,'') = '' \
and version = '$NEXT'" >/dev/null

if [ "$ROUTE" = "stop-node" ]; then
	say "5. the halt outlives the node that caused it"
	cat <<TXT
  Stop $FAIL now, with whatever your lab uses, wait about 45 s, then read:

    psql -h $LEADER -d $DB -c "select msg from public.sge_history
      where coalesce(target,'') = '' and version = '$VER' and msg like 'yt:%'"

  It must still say yt:failed halted, and $LEADER's own row for $VER must still
  be empty. Start $FAIL again, then run 'sh halt.sh retry' to finish.
TXT
	exit 0
fi

case "$ROUTE" in
retry)
	say "5. RETRY: fix the node, set its row back"
	q "$FAIL" "drop table sw_block" >/dev/null
	U="$(uuid_of "$FAIL")"
	echo "  $FAIL is $U"
	q "$FAIL" "update public.sge_history set msg = 'yt:pending', ok = false \
where target = '$U' and version = '$VER'" >/dev/null
	echo "  set back. A leader takes it up within 15 s."
	i=0
	while [ "$i" -lt "$WAIT" ]; do
		left=""
		for n in $NODES; do
			case "$(own_msg "$n" "$VER")" in yt:done*) : ;; *) left="$left $n" ;; esac
		done
		[ -z "$left" ] && break
		i=$((i + 3)); sleep 3
	done
	say "6. the roll finished, and the halted rows closed"
	for n in $NODES; do
		printf '  %-20s own=[%s]  operator=[%s]\n' "$n" \
			"$(own_msg "$n" "$VER")" "$(op_msg "$n" "$VER")"
	done
	echo "  every own row yt:done, every operator row yt:done. Report the count"
	echo "  explicitly: '4 of 4 nodes' is the honest form."
	;;
abandon)
	say "5. ABANDON: the migration was wrong, not the node"
	for n in $NODES; do
		q "$n" "update public.sge_history set msg = 'yt:abandoned', ok = false \
where msg like 'yt:%' and version = '$VER'" >/dev/null
	done
	q "$FAIL" "drop table sw_block" >/dev/null
	echo "  abandoned on every node. Waiting 35 s - two of a leader's looks."
	sleep 35
	say "6. no leader finished it"
	for n in $NODES; do
		v="$(q "$n" "select coalesce(string_agg(msg, ' | '), '(none)') \
from public.sge_history where version = '$VER' and msg <> 'yt:abandoned' \
and msg like 'yt:%'")"
		printf '  %-20s not-abandoned rows: %s\n' "$n" "$v"
	done
	echo "  every node must show (none). A yt:pending or yt:done here means a"
	echo "  leader picked the version up, and the abandon did not hold."
	say "7. a later version goes"
	echo "  fix the migration, put a $LATER script in \$SRC on every node, then:"
	echo "    insert into public.sge_history (source, source_type, version, msg)"
	echo "    values ('roll', 'Y', '$LATER', 'yt:roll');"
	echo "  not done here: this script has no corrected migration to offer."
	;;
*)
	echo "unknown route [$ROUTE]: use retry, abandon or stop-node" >&2
	exit 2
	;;
esac

cat <<'TXT'

What neither route does: reverse anything. Nothing in sge or in the worker
reverses an applied version - no down migration, no UNDO artifact, no source
describing one. A version that applied on every node and was wrong needs a new
forward script, and the README of this directory has the four reasons.
TXT
