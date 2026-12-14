#!/bin/sh
# 14-groups: the diff between a check's groups, which is the reader's own.
#
# The product writes the groups and stops there. Nothing in ytserv or sge diffs
# one group against another: the view is inert by design, replaced in place and
# never a reason a roll or a check stops. So the last step is `diff -u`, and
# this is it.
#
# It is the same helper the repository's test uses to show a difference -
# `group_diff()` in yt-cluster-lite/tests/topology/38_sge_worker.sh, whose assertion
# W25h is that the diff carries `+CREATE INDEX sw_one_ix`.
#
#   export ORIGIN=n1 YX_DB=app
#   sh diff-groups.sh 42
#
# Read only. NOT RUN for the book: the authoring machine has no PostgreSQL and
# no cluster.
set -u

ID="${1:?usage: sh diff-groups.sh <history_id>}"
: "${ORIGIN:?set ORIGIN to the node the check row was written on}"
DB="${YX_DB:-app}"

q() { printf '%s\n' "$1" | psql -X -tAq -v ON_ERROR_STOP=1 -d "$DB" -h "$ORIGIN" 2>&1; }

VERDICT="$(q "select msg from public.sge_history where id = $ID")"
echo "check $ID: $VERDICT"

GROUPS="$(q "select count(*) from public.sge_history_check_groups where history_id = $ID")"
echo "groups: $GROUPS"
case "$GROUPS" in
	1) echo "one group: every node that answered holds the same md5. Nothing to diff."
	   echo "That is not the same as 'the nodes agree' - see ex/p2/14-three-depths/."
	   exit 0 ;;
	0) echo "no group at all: no node produced a text. Read the states instead:"
	   q "select node || '  ' || state from public.sge_history_check \
where history_id = $ID order by node" | sed 's/^/  /'
	   exit 0 ;;
esac

echo
echo "== the reference group: the text most nodes hold =="
q "select 'nodes=' || array_length(nodes,1) || '  texts=' || texts || '  md5=' || md5 \
from public.sge_history_check_groups where history_id = $ID and reference" | sed 's/^/  /'

REF="$(mktemp)"
OTH="$(mktemp)"
trap 'rm -f "$REF" "$OTH"' EXIT

q "select body from public.sge_history_check_groups \
where history_id = $ID and reference limit 1" > "$REF"

q "select md5 from public.sge_history_check_groups \
where history_id = $ID and not reference" | while read -r md; do
	[ -n "$md" ] || continue
	echo
	echo "== group $md =="
	q "select 'nodes: ' || array_to_string(nodes, ' ') || '  texts=' || texts \
from public.sge_history_check_groups where history_id = $ID and md5 = '$md'" | sed 's/^/  /'
	q "select body from public.sge_history_check_groups \
where history_id = $ID and md5 = '$md' limit 1" > "$OTH"
	echo "  diff -u reference group:"
	diff -u "$REF" "$OTH" | sed -n '3,200p' | sed 's/^/  /'
done

echo
echo "== the nodes in no group =="
q "select node || '  ' || state from public.sge_history_check \
where history_id = $ID and md5 is null order by node" | sed 's/^/  /'
echo "  (empty means every node produced a text)"

cat <<'TXT'

A difference found here stops nothing. A row saying yt:differs does not hold
back a later yt:roll, and no option, setting or documented practice makes it do
so. What the diff hands you is a question - why does this object exist on that
node - and no column or practice records an accepted per-node difference.
TXT
