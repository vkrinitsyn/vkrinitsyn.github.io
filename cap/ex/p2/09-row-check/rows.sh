#!/bin/sh
# 09-row-check - row_check.sql in a loop, and the one sentence it answers.
#
# This is the fixture's `row_note` and `each_row_says` as an operator's tool.
# Theirs, verbatim, from yt-cluster-lite/tests/topology/38_sge_worker.sh:
#
#   row_note() { q "$1" "select coalesce(script_tag,'') || ' ' ||
#       coalesce(checksum,'') || ' ' || size from $HIST
#       where target = '$(node_uuid "$1")' and version = '$2'
#       order by id desc limit 1"; }
#
#   each_row_says() {   # <version> <text> -> the nodes whose row says otherwise
#       local n out=""
#       for n in "${NODES[@]}"; do
#           [ "$(row_note "$n" "$1")" = "$2" ] || out="$out $n=[$(row_note "$n" "$1")]"
#       done
#       echo "$out"
#   }
#
# The fixture knows the expected value because it built the archive. An
# operator does not, so this version compares the nodes with each other
# instead: one distinct line is the answer, and anything else names who is
# elsewhere.
#
# Run on: any machine that can reach every node with psql. It reads only.
#
# Needs: psql, and the node addresses in the environment - it refuses to
# guess:
#
#   export NODES="host1 host2 host3 host4 host5 host6"
#   export PGUSER=... PGDATABASE=...
#   sh rows.sh 20.0
#
# It was NOT run for the book. No output of it is shown.
set -eu

ver=${1:?usage: sh rows.sh <version>}
: "${NODES:?set NODES to the node addresses, space separated}"
hist=${HIST:-public.sge_history}

q() { # q <node> <sql>
	psql -X -tAq -h "$1" -v ON_ERROR_STOP=1 -c "$2" 2>&1 || echo "(no answer)"
}

# row_note, with the uuid left out: a node has only its own targeted rows
note() {
	q "$1" "select coalesce(script_tag,'') || ' ' || coalesce(checksum,'')
		|| ' ' || size from $hist where version = '$ver'
		and coalesce(target,'') <> '' order by id desc limit 1"
}

printf '%-24s %s\n' "node" "script_tag checksum size"
printf '%s\n' "----------------------------------------------------------------"
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
for n in $NODES; do
	v=$(note "$n")
	[ -n "$v" ] || v="(no row for $ver)"
	printf '%-24s %s\n' "$n" "$v"
	printf '%s\n' "$v" >> "$tmp"
done
printf '%s\n' "----------------------------------------------------------------"

distinct=$(sort -u "$tmp" | grep -c .)
case "$distinct" in
1)
	printf '\nOne value on every node: the same scripts.\n'
	printf 'That is the sentence this whole chapter exists to make true.\n'
	;;
*)
	printf '\n%s different values. The nodes are NOT on the same scripts:\n\n' \
		"$distinct"
	sort -u "$tmp" | sed 's/^/    /'
	printf '\nWhat to do next is chapter 14'"'"'s: read the state back, find the\n'
	printf 'node whose row is elsewhere, and set the operator'"'"'s row back to\n'
	printf 'yt:roll. What NOT to do is assume the schema differs too - it may\n'
	printf 'not, and the snapshot check (W19 to W21) is the question that\n'
	printf 'answers that one.\n'
	;;
esac

printf '\nthe operator'"'"'s row, from the first node:\n'
for n in $NODES; do
	q "$n" "select id || ' ' || source || ' ' || msg || ' ok=' || ok
		from $hist where version = '$ver' and coalesce(target,'') = ''
		order by id" | sed 's/^/    /'
	break
done
