#!/bin/sh
# 14-three-depths: five differences, and which instrument finds which.
#
# Each difference is staged on ONE node, then every check kind is run against
# it, so a reader sees not only that the right one finds it but that the others
# do not. Each block undoes itself before the next is staged.
#
#   export NODES="n1 n2 n3"     # every node
#   export ORIGIN=n1            # where the check rows are written
#   export DRIFT=n2             # the node the differences are staged on
#   export YX_DB=app
#   sh depths.sh
#
# Before running it: `sw_t (id int primary key, v text)` on every node, module
# M configured with a source every node can read, and V97_0__cnt.sql and
# V97_1__cn.sql copied into that source on every node. This script does none of
# those - it will not write files into your hosts.
#
# It stages schema differences between nodes on purpose. An interrupted run
# leaves one behind; unstage.sql clears every one.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL and no cluster.
set -u

: "${NODES:?set NODES to every node's address}"
: "${ORIGIN:?set ORIGIN to the node the check rows are written on}"
: "${DRIFT:?set DRIFT to the node the differences are staged on}"
DB="${YX_DB:-app}"
T="${T:-sw_t}"
WAIT="${WAIT:-200}"

q() { printf '%s\n' "$2" | psql -X -tAq -v ON_ERROR_STOP=1 -d "$DB" -h "$1" 2>&1; }

ask() { # ask <kind> <version> -> "<id>\t<verdict>"
	id="$(q "$ORIGIN" "insert into public.sge_history (source, source_type, version, msg) \
values ('check', 'Y', '$2', '$1') returning id")"
	case "$id" in ''|*[!0-9]*) printf '?\tthe insert returned [%s]\n' "$id"; return ;; esac
	i=0
	while [ "$i" -lt "$WAIT" ]; do
		m="$(q "$ORIGIN" "select msg from public.sge_history where id = $id")"
		case "$m" in yt:plan|yt:snapshot|yt:dump|'') : ;; *) break ;; esac
		i=$((i + 2)); sleep 2
	done
	printf '%s\t%s\n' "$id" "$m"
}

three() { # three <plan version>
	for k in yt:snapshot yt:dump; do
		r="$(ask "$k" 0)"
		printf '     %-12s id=%-6s %s\n' "$k" "$(printf '%s' "$r" | cut -f1)" \
			"$(printf '%s' "$r" | cut -f2)"
	done
	r="$(ask yt:plan "$1")"
	printf '     %-12s id=%-6s %s\n' "yt:plan" "$(printf '%s' "$r" | cut -f1)" \
		"$(printf '%s' "$r" | cut -f2)"
}

echo "== 0. nothing staged: every kind must say yt:same =="
three 97.1

echo
echo "== A. a table on $DRIFT alone =="
echo "   expect: the snapshot names it, the dump names it, the plan does not."
echo "   The snapshot is the SHALLOWEST instrument that sees a whole table."
q "$DRIFT" "create table sw_only_one (x int)" >/dev/null
three 97.1
q "$DRIFT" "drop table sw_only_one" >/dev/null

echo
echo "== B. an index on $DRIFT alone =="
echo "   expect: ONLY the dump names it. A snapshot holds no index at all, so"
echo "   the snapshot coming back yt:same here is the finding, not a pass."
q "$DRIFT" "create index sw_one_ix on $T (v)" >/dev/null
three 97.1
q "$DRIFT" "drop index sw_one_ix" >/dev/null

echo
echo "== C. one node's function body changed =="
echo "   expect: ONLY the dump names it. The body is text inside a quoted"
echo "   string, which the dump comparison deliberately keeps."
for n in $NODES; do
	q "$n" "create or replace function sw_fn() returns int language sql as 'select 1'" >/dev/null
done
q "$DRIFT" "create or replace function sw_fn() returns int language sql as 'select 2'" >/dev/null
three 97.1
q "$DRIFT" "create or replace function sw_fn() returns int language sql as 'select 1'" >/dev/null
for n in $NODES; do q "$n" "drop function sw_fn()" >/dev/null; done

echo
echo "== D. $DRIFT already has the column V97_1__cn.sql adds =="
echo "   expect: the plan names it, and so do the other two - for a DIFFERENT"
echo "   reason. The snapshot and the dump say the schemas differ by a column."
echo "   The plan says the migration would not DO the same thing there, which"
echo "   is the only one of the three statements about the roll you are about"
echo "   to start."
q "$DRIFT" "alter table $T add column cn int" >/dev/null
three 97.1
q "$DRIFT" "alter table $T drop column cn" >/dev/null

echo
echo "== E. the plan's own floor: every node counting differently =="
echo "   expect: yt:plan says yt:same, ONE group, and every node's text"
echo "   different. The digest's row counts are excluded on purpose."
i=0
for n in $NODES; do
	i=$((i + 1))
	q "$n" "drop table if exists sw_cnt; create table sw_cnt (id int primary key, v int); \
insert into sw_cnt select g, 0 from generate_series(1, $i) g" >/dev/null
done
r="$(ask yt:plan 97.0)"
ID="$(printf '%s' "$r" | cut -f1)"
printf '     %-12s id=%-6s %s\n' "yt:plan" "$ID" "$(printf '%s' "$r" | cut -f2)"
echo "   nodes, distinct texts:"
q "$ORIGIN" "select count(*) || ' rows, ' || count(distinct body) || ' distinct texts' \
from public.sge_history_check where history_id = $ID and body like '%sw_cnt%'" | sed 's/^/     /'
echo "   groups:"
q "$ORIGIN" "select count(*) || ' group(s), largest ' || max(count) || ' nodes, texts=' \
|| max(texts) from public.sge_history_check_groups where history_id = $ID" | sed 's/^/     /'
for n in $NODES; do q "$n" "drop table if exists sw_cnt" >/dev/null; done

echo
echo "== F. clean again: every kind must say yt:same =="
three 97.1

cat <<'TXT'

What the five blocks together say: none of the three instruments answers "the
nodes agree". A matching plan speaks about what a migration would do, a
matching snapshot about tables, columns, defaults, keys and owners, and only
the dump speaks about the schema - and even it has exclusions. Reading one and
concluding the other two would agree is the error this directory makes visible.
TXT
