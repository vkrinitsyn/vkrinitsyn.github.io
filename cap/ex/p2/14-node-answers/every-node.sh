#!/bin/sh
# 14-node-answers: N per-node reads, set side by side.
#
# There is no cluster-wide status query for a roll, so "checking state" is this
# script or a check row (ex/p2/14-check-row/). This one does it the first way:
# it asks every node the same questions on that node's own connection and prints
# the answers next to each other, then names the differences.
#
# Run it from any host that can reach every node with psql. It writes nothing.
#
#   export NODES="n1 n2 n3 n4 n5 n6"      # addresses, as the N rows give them
#   export YX_DB=app                      # the database the roll is of
#   sh every-node.sh
#
# NOT RUN for the book: the authoring machine has no PostgreSQL and no cluster.
set -u

: "${NODES:?set NODES to the node addresses, space separated}"
DB="${YX_DB:-app}"
PSQL="psql -X -tAq -v ON_ERROR_STOP=1 -d $DB"

ask() { # ask <node> <sql>
	printf '%s\n' "$2" | $PSQL -h "$1" 2>&1
}

echo "== the worker, per node =="
for n in $NODES; do
	v="$(ask "$n" "select value from json_to_recordset(yt_info('E')::json) \
as x(name text, value text) where name = 'sge'")"
	printf '  %-24s %s\n' "$n" "${v:-<no answer>}"
done

echo
echo "== the revision each database is on =="
for n in $NODES; do
	v="$(ask "$n" "select coalesce(string_agg(distinct script_tag, ','), '') \
from public.sge_history where ok")"
	printf '  %-24s %s\n' "$n" "${v:-<no answer>}"
done

echo
echo "== anything blocking the next migration, per node =="
blocked=""
for n in $NODES; do
	v="$(ask "$n" "select coalesce(string_agg(coalesce(target,'(no target)') \
|| ' ' || msg, ' | '), '') from public.sge_history where msg like 'yt:failed%'")"
	printf '  %-24s %s\n' "$n" "${v:-(none)}"
	[ -z "$v" ] || blocked="$blocked $n"
done
[ -z "$blocked" ] || echo "  -> a roll of another version is refused while that stands:$blocked"

echo
echo "== this node's own part of each version =="
printf '  %-24s %s\n' "node" "version=msg ..."
for n in $NODES; do
	v="$(ask "$n" "select coalesce(string_agg(version || '=' || msg, ' ' \
order by id), '') from public.sge_history where coalesce(target,'') <> '' \
and msg like 'yt:%'")"
	printf '  %-24s %s\n' "$n" "${v:-(none)}"
done

echo
echo "== the columns of one table, compared across the nodes =="
# the same shape the repository's own test uses to say "the same schema on every
# node": one string per node, compared as text. T is the table to look at.
T="${T:-sw_t}"
first=""
differ=""
for n in $NODES; do
	v="$(ask "$n" "select coalesce(string_agg(column_name || ':' || data_type, \
',' order by ordinal_position), '') from information_schema.columns \
where table_name = '$T'")"
	[ -n "$first" ] || first="$v"
	printf '  %-24s %s\n' "$n" "${v:-<no answer>}"
	[ "$v" = "$first" ] || differ="$differ $n"
done
if [ -z "$differ" ]; then
	echo "  -> every node's $T has the same columns"
else
	echo "  -> $T differs on:$differ"
fi

echo
echo "== what none of these answers gives =="
cat <<'TXT'
  No node holds another node's rows, and no surface here returns a cluster-wide
  verdict. The columns compared above are this script's own comparison, made on
  the host that ran it, over one table and over column names and types alone.
  For a comparison the cluster makes, over every node's schema, write a check
  row: ex/p2/14-check-row/ and ex/p2/14-three-depths/.
TXT
