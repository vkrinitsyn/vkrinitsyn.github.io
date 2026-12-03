#!/bin/sh
# 15-declare: the declaration and the fact, printed side by side, per node.
#
# The left half is one function row's three columns, written by whoever
# deploys the function. The right half is what each node's own
# sge_history says that node actually is, written by whoever rolls the
# schema. Nothing in the product joins the two, and this script is what
# "nothing joins them" looks like: two reads and a printf.
#
#   export NODES="n1 n2 n3"   # every node, addresses as the N rows give
#   export YX_DB=app
#   export FN_ID=1501
#   sh both-sides.sh install  # declare.sql on every node, body.py as code
#   sh both-sides.sh          # the pair, per node
#
# NOT RUN for the book: the authoring machine has no PostgreSQL, no
# container runtime and no cluster. There is no transcript below.
set -u

: "${NODES:?set NODES to every node's address, space separated}"
DB="${YX_DB:-app}"
FN_ID="${FN_ID:-1501}"
TBL="${TBL:-public.dec_t}"

q() { printf '%s\n' "$2" | psql -X -tAq -v ON_ERROR_STOP=1 -d "$DB" -h "$1" 2>&1; }

if [ "${1:-show}" = install ]; then
	# rppd_function is a plain local table on the cluster, as both public
	# checks say, so the row goes on every node, one connection at a time -
	# and in whatever order these are issued, which is the chapter's point
	# about an UPDATE being ordered against nothing.
	for n in $NODES; do
		printf '== %s ==\n' "$n"
		psql -X -v ON_ERROR_STOP=1 -d "$DB" -h "$n" \
			-v fn_id="$FN_ID" -v tbl="$TBL" \
			-c "\\set code \`cat body.py\`" -f declare.sql
	done
	exit 0
fi

printf '%-14s %-4s %-10s %-12s %-10s %-12s %s\n' \
	node req wants-ver node-ver wants-tag node-tag columns
for n in $NODES; do
	RV="$(q "$n" "select coalesce(required_version, 'NULL') from rppd_function where id = $FN_ID")"
	WV="$(q "$n" "select coalesce(min_schema_version, '<none>') from rppd_function where id = $FN_ID")"
	WT="$(q "$n" "select coalesce(schema_git_tag, '<none>') from rppd_function where id = $FN_ID")"
	NV="$(q "$n" "select coalesce(max(version), '<none>') from public.sge_history \
where version <> 'baseline' and coalesce(msg,'') not like 'yt:%' and ok")"
	NT="$(q "$n" "select coalesce(script_tag, '<none>') from public.sge_history \
where source_type = 'R' and coalesce(msg,'') not like 'yt:%' and ok \
order by executed_on desc, id desc limit 1")"
	CO="$(q "$n" "select count(*) from information_schema.columns \
where table_name = 'dec_t' and column_name in ('ref_code', 'settled_at')")"
	printf '%-14s %-4s %-10s %-12s %-10s %-12s %s of 2\n' \
		"$n" "${RV:-?}" "${WV:-?}" "${NV:-?}" "${WT:-?}" "${NT:-?}" "${CO:-?}"
done

cat <<'EOF'

  Read the two version columns against each other, and then read that
  nothing acted on the difference. required_version says which half a
  deploy must meet; rppd keeps the column and reads it never, so a row
  whose wants-ver is above its node-ver is loaded and run exactly like
  any other row.

  The last column is the body's actual dependency, counted by looking in
  information_schema rather than in anything the deploy recorded: the
  columns are named inside a Python string inside the code column, and no
  comparison the cluster performs can see them.
EOF
