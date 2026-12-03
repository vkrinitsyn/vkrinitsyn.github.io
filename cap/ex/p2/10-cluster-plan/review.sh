#!/usr/bin/env bash
# 10-cluster-plan - plan one commit on every node, show each distinct plan with
# the nodes that make it, and diff the groups against the reference.
#
# NOT RUN for the book: the authoring machine has no cluster, no container
# runtime and no PostgreSQL. No output of this script appears in the README.
#
# This is the review half of the sample workflow in yt-cluster/sge_worker.md
# section 5, reduced to one shell script so that it can be run at a prompt. The
# workflow there is a self-hosted GitHub runner that reaches one node, with
# `psql` as its only tool; nothing else is needed here either.
#
# Requires: bash (for the process substitution the diff uses, as the sample
# workflow's own shell does), psql, diff, and a YT Cluster whose module M names
# a git source, with the C row sge_role naming the role below. One node's host,
# never the DNS alias: the checks stay on the node that compared.
#
#   PGHOST=node1.db.example.com PGUSER=ci PGDATABASE=app \
#     COMMIT=$(git rev-parse HEAD) VERSION=1.4 bash review.sh
#
# It writes nothing anywhere and reads only.
set -eu

: "${PGHOST:?one node's host, not the cluster's DNS alias}"
: "${PGDATABASE:?the database on that node}"
: "${VERSION:?the version a roll would go to}"
COMMIT="${COMMIT:-}"          # empty: the worker resolves the configured ref
HIST="${HIST:-public.sge_history}"
S="${HIST%%.*}"               # the schema the two functions live in

q() { psql -XtAq -v ON_ERROR_STOP=1 -c "$1"; }

echo "== 0. is this version already done on every node?"
done=$(q "select count(*) from $S.yt_sge_rows() where version = '$VERSION' and target <> '' and msg = 'yt:done'")
if [ "$done" != 0 ]; then
	echo "   version $VERSION is done: a roll must name a later one."
	echo "   (a roll of it at its own commit is marked done, which is the one"
	echo "    case where a request succeeds by doing nothing)"
fi

echo
echo "== 1. the request"
id=$(q "select $S.yt_sge_request('yt:plan', '$VERSION', '$COMMIT')")
echo "   row $id: yt:plan of ${COMMIT:-the configured ref} to $VERSION"

echo
echo "== 2. poll the row. A check ends within ten minutes by its own limit."
m=yt:plan
i=0
while [ "$i" -lt 130 ]; do
	m=$(q "select msg from $S.yt_sge_rows() where id = $id") || m=yt:plan
	[ "$m" = yt:plan ] || break
	i=$((i + 1))
	sleep 5
done
echo "   row $id ends: $m"
case "$m" in
	yt:same)    echo "   every node makes the same plan";;
	yt:differs*) echo "   the nodes named differ from most of them";;
	*)          echo "   not a check's answer: stop here and read the row"; exit 1;;
esac

echo
echo "== 3. what it planned, on its own row"
q "select 'script_tag: ' || coalesce(script_tag, '(none)') from $S.yt_sge_rows() where id = $id"
echo "   (a plan given no commit records the one it resolved - the branch's"
echo "    head at that moment, and not a promise)"

echo
echo "== 4. each distinct plan once, with its nodes, and a diff against the"
echo "   reference - the one most nodes make"
ref=$(q "select body from ${HIST}_check_groups where history_id = $id and reference limit 1")
for md in $(q "select md5 from ${HIST}_check_groups where history_id = $id order by reference desc"); do
	nodes=$(q "select array_to_string(nodes, ', ') from ${HIST}_check_groups where history_id = $id and md5 = '$md'")
	body=$(q "select body from ${HIST}_check_groups where history_id = $id and md5 = '$md'")
	texts=$(q "select texts from ${HIST}_check_groups where history_id = $id and md5 = '$md'")
	echo
	echo "--- $nodes"
	if [ "$body" = "$ref" ]; then
		printf '%s\n' "$body"
	else
		diff -u <(printf '%s\n' "$ref") <(printf '%s\n' "$body") || true
	fi
	# One plan whose nodes counted different numbers of rows is one group with
	# several texts: the row counts are not in the md5. Print each node's own.
	if [ "$texts" != 1 ]; then
		echo "    ($texts texts in this one group: the row counts differ)"
		q "select '-- ' || node || E'\n' || body from ${HIST}_check where history_id = $id and md5 = '$md' order by node"
	fi
done

echo
echo "== 5. is there anything to approve?"
n=$(q "select count(*) from ${HIST}_check where history_id = $id and body like '%-- the statements%'")
if [ "$n" = 0 ]; then
	echo "   no node has statements to run: nothing to approve, nothing to roll."
else
	echo "   $n of the nodes have statements to run."
	echo
	echo "   A plan that differs is approved AS IT IS: each node applies its own"
	echo "   plan, which is what it was shown to do. That is the normal case for"
	echo "   a declarative schema file on nodes that have drifted - each node's"
	echo "   plan is what it lacks."
	echo
	echo "   Then, on THIS host and naming the SAME commit:"
	echo "     select $S.yt_sge_request('yt:roll', '$VERSION', '$COMMIT');"
	echo "   and poll that row as step 2 polls this one. There is no double"
	echo "   check: a database changed in between is not detected."
fi
