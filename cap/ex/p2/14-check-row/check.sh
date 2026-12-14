#!/bin/sh
# 14-check-row: a check row end to end - ask, wait, read, prove nothing moved,
# then roll the version that was planned.
#
# It follows W18 of yt-cluster-lite/tests/topology/38_sge_worker.sh, in the order
# that test makes its assertions, but drives everything by psql instead of the
# repository's fixture helpers.
#
#   export NODES="n1 n2 n3"        # every node, addresses as the N rows give
#   export ORIGIN=n1               # the node the row is written on
#   export YX_DB=app
#   export VER=90.0 COL=pc TBL=sw_t
#   sh check.sh                    # steps 1 to 5
#   sh check.sh roll               # step 6, which DOES apply the version
#
# Steps 1 to 5 write one check row and nothing else. Step 6 is a roll and is
# held behind a second invocation on purpose.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL and no cluster.
set -u

: "${NODES:?set NODES to every node's address, space separated}"
: "${ORIGIN:?set ORIGIN to the node the check row is written on}"
DB="${YX_DB:-app}"
VER="${VER:-90.0}"
COL="${COL:-pc}"
TBL="${TBL:-sw_t}"
WAIT="${WAIT:-180}"

q() { printf '%s\n' "$2" | psql -X -tAq -v ON_ERROR_STOP=1 -d "$DB" -h "$1" 2>&1; }

say() { printf '\n== %s ==\n' "$1"; }

say "0. is a check even allowed right now?"
# A check is refused outright while a roll runs, is halted or is left pending,
# because the nodes differ by design then. Ask before writing the row.
for n in $NODES; do
	s="$(q "$n" "select value from json_to_recordset(yt_info('E')::json) \
as x(name text, value text) where name = 'sge'")"
	f="$(q "$n" "select count(*) from public.sge_history where msg like 'yt:failed%'")"
	printf '  %-20s sge=%-46s yt:failed rows=%s\n' "$n" "${s:-<no answer>}" "${f:-?}"
done
echo "  a check written now would be refused if any node says rolling or halted."

say "1. ask: one row on the origin"
ID="$(q "$ORIGIN" "insert into public.sge_history (source, source_type, version, msg) \
values ('check', 'Y', '$VER', 'yt:plan') returning id")"
case "$ID" in
	''|*[!0-9]*) echo "  the insert did not return an id: [$ID]"; exit 1 ;;
esac
echo "  history_id = $ID"

say "2. wait for the verdict"
# The row still says yt:plan until the origin's worker has every answer. A node
# that does not answer within 30 s is recorded as `no answer`; a check that
# hangs ends as failed after 10 minutes. WAIT below is this script's patience,
# not the cluster's.
i=0
while [ "$i" -lt "$WAIT" ]; do
	M="$(q "$ORIGIN" "select msg from public.sge_history where id = $ID")"
	case "$M" in
		yt:plan|yt:snapshot|yt:dump|'') : ;;
		*) break ;;
	esac
	i=$((i + 2))
	sleep 2
done
echo "  msg = [$M] after ${i}s"

say "3. one row per node"
q "$ORIGIN" "select node || '  ' || state || '  ' || coalesce(md5,'(null)') \
|| '  ' || size from public.sge_history_check where history_id = $ID order by node" \
	| sed 's/^/  /'

say "4. the groups a reviewer reads"
q "$ORIGIN" "select md5 || '  nodes=' || array_length(nodes,1) || '  reference=' \
|| reference || '  texts=' || texts || '  bytes=' || length(body) \
from public.sge_history_check_groups where history_id = $ID \
order by reference desc, count desc" | sed 's/^/  /'

say "5. nothing was applied - on every node"
for n in $NODES; do
	c="$(q "$n" "select count(*) from information_schema.columns \
where table_name = '$TBL' and column_name = '$COL'")"
	r="$(q "$n" "select count(*) from public.sge_history where version = '$VER' \
and coalesce(target,'') <> '' and msg like 'yt:%'")"
	printf '  %-20s column %s present=%s   own rows for %s=%s\n' \
		"$n" "$COL" "${c:-?}" "$VER" "${r:-?}"
done
echo "  and the check row itself:"
q "$ORIGIN" "select 'ok=' || ok from public.sge_history where id = $ID" | sed 's/^/    /'
echo "  all three must read zero, zero and ok=f. A check that applied anything"
echo "  is the most serious finding available in this directory."

[ "${1:-}" = "roll" ] || {
	say "6. the version it planned still rolls"
	echo "  not done here. Run 'sh check.sh roll' to do it - that APPLIES $VER."
	exit 0
}

say "6. the version it planned still rolls"
q "$ORIGIN" "insert into public.sge_history (source, source_type, version, msg) \
values ('roll', 'Y', '$VER', 'yt:roll') returning id" | sed 's/^/  row /'
echo "  watch it with ex/p2/14-node-answers/every-node.sh"
