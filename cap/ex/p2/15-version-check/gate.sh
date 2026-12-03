#!/bin/sh
# 15-version-check: the four steps of the chapter, as one driver.
#
# What it does, in the chapter's order:
#   read    step 1 - a check row on $ORIGIN, then every node's own
#                    sge_history, printed side by side. Writes one check
#                    row and nothing else.
#   compare step 2 - the verdict only, printed: no UPDATE at all.
#   deploy  step 2 and 3 - the verdict, the gated UPDATE, the test's log
#                    row and the stamp. THIS WRITES rppd_function.
#   grants  step 4 - who may write the table at all.
#
# The assembly is DERIVED: no source states this procedure and nothing in
# either repository runs it. Each part is cited in README.md.
#
#   export NODES="n1 n2 n3"   # every node, addresses as the N rows give
#   export ORIGIN=n1          # the node the check row is written on, and
#                             # the node the deploy's UPDATE goes to
#   export YX_DB=app
#   export FN_ID=12 LEVEL=1 CODE=./body.py
#   sh gate.sh read
#   sh gate.sh compare
#   sh gate.sh deploy         # the only step that writes a function
#   sh gate.sh grants
#
# NOT RUN for the book: the authoring machine has no PostgreSQL, no
# container runtime and no cluster. Nothing below has a transcript.
set -u

: "${NODES:?set NODES to every node's address, space separated}"
: "${ORIGIN:?set ORIGIN to the node the check row is written on}"
DB="${YX_DB:-app}"
FN_ID="${FN_ID:-12}"
LEVEL="${LEVEL:-1}"
CODE="${CODE:-./body.py}"
WAIT="${WAIT:-180}"

q() { printf '%s\n' "$2" | psql -X -tAq -v ON_ERROR_STOP=1 -d "$DB" -h "$1" 2>&1; }

say() { printf '\n== %s ==\n' "$1"; }

# the expansion sge's semver_parse applies, in shell, so the lowest can be
# picked without a database. A string that is not a version is printed as
# "?" and the caller has to decide: order.py Part 1 is the same four cases.
expand() {
	case "$1" in
	"") echo "0.0.0" ;;
	*.*.*) echo "$1" ;;
	*.*) echo "$1.0" ;;
	*) echo "$1.0.0" ;;
	esac
}

sortkey() {
	g="$(expand "$1")"
	core="${g%%-*}"
	pre=0
	[ "$core" != "$g" ] && pre=1
	a="${core%%.*}"
	rest="${core#*.}"
	b="${rest%%.*}"
	c="${rest#*.}"
	# a string that is not a version sorts FIRST on purpose: a node with no
	# history, or with a version nothing can parse, is the node furthest
	# behind, and the caller must see "?" rather than a number
	case "$a$b$c" in
	*[!0-9]*) echo "000000 000000 000000 0 ?" ; return ;;
	esac
	printf '%06d %06d %06d %d %s\n' "$a" "$b" "$c" "$((1 - pre))" "$1"
}

case "${1:-read}" in

read)
	say "step 1a. is a check even allowed on $ORIGIN?"
	printf '  sge state : %s\n' \
		"$(q "$ORIGIN" "select value from json_to_recordset(yt_info('E')::json) \
as x(name text, value text) where name = 'sge'")"
	printf '  yt:failed rows : %s\n' \
		"$(q "$ORIGIN" "select count(*) from public.sge_history where msg like 'yt:failed%'")"
	echo "  a check written now is REFUSED while a roll runs, is halted or"
	echo "  has left a node pending: the nodes differ by design then."

	say "step 1b. the check row, on $ORIGIN"
	ID="$(q "$ORIGIN" "insert into public.sge_history (source, source_type, version, msg) \
values ('check', 'Y', '0', 'yt:snapshot') returning id")"
	printf '  check row id : %s\n' "${ID:-<none>}"
	i=0
	while [ "$i" -lt "$WAIT" ]; do
		M="$(q "$ORIGIN" "select msg from public.sge_history where id = ${ID:-0}")"
		case "$M" in yt:same|yt:differs*|yt:failed*) break ;; esac
		i=$((i + 5))
		sleep 5
	done
	printf '  outcome : %s\n' "${M:-<no answer in ${WAIT}s>}"

	say "step 1c. each node's own history: the two facts a function declares"
	echo "  node                 highest version (text order)  last R tag"
	for n in $NODES; do
		V="$(q "$n" "select coalesce(max(version), '<none>') from public.sge_history \
where version <> 'baseline' and coalesce(msg,'') not like 'yt:%' and ok")"
		T="$(q "$n" "select coalesce(script_tag, '<none>') from public.sge_history \
where source_type = 'R' and coalesce(msg,'') not like 'yt:%' and ok \
order by executed_on desc, id desc limit 1")"
		printf '  %-20s %-29s %s\n' "$n" "${V:-?}" "${T:-?}"
		sortkey "$V" >>"${TMPDIR:-/tmp}/15vc.$$"
		echo "$T" >>"${TMPDIR:-/tmp}/15vc.tag.$$"
	done
	echo
	echo "  the lowest version any node has deployed, by sge's rule:"
	LOW="$(sort "${TMPDIR:-/tmp}/15vc.$$" | head -1 | awk '{print $5}')"
	printf '    CLUSTER_LOWEST=%s\n' "${LOW:-?}"
	if [ "$(sort -u "${TMPDIR:-/tmp}/15vc.tag.$$" | wc -l)" = "1" ]; then
		printf '    CLUSTER_TAG=%s\n' "$(head -1 "${TMPDIR:-/tmp}/15vc.tag.$$")"
	else
		echo "    CLUSTER_TAG=            # the nodes do not share one revision"
	fi
	rm -f "${TMPDIR:-/tmp}/15vc.$$" "${TMPDIR:-/tmp}/15vc.tag.$$"
	echo
	echo "  Nothing in either repository computes that number. It is the"
	echo "  quantity rppd.yaml's contract names and no code gathers."
	;;

compare)
	: "${CLUSTER_LOWEST:?run 'gate.sh read' first and export CLUSTER_LOWEST}"
	say "step 2. the verdict only, on $ORIGIN - no UPDATE"
	psql -X -v ON_ERROR_STOP=1 -d "$DB" -h "$ORIGIN" \
		-v fn_id="$FN_ID" \
		-v cluster_lowest="$CLUSTER_LOWEST" \
		-v cluster_tag="${CLUSTER_TAG:-}" \
		-v level="$LEVEL" \
		-c "$(sed -n '/step 2: the comparison/,/^-- .. step 3/p' 2-compare-and-deploy.sql)"
	;;

deploy)
	: "${CLUSTER_LOWEST:?run 'gate.sh read' first and export CLUSTER_LOWEST}"
	[ -f "$CODE" ] || { echo "no body at $CODE (set CODE)"; exit 2; }
	say "steps 2 and 3. the verdict, the gated UPDATE, the test's row"
	psql -X -v ON_ERROR_STOP=1 -d "$DB" -h "$ORIGIN" \
		-v fn_id="$FN_ID" \
		-v cluster_lowest="$CLUSTER_LOWEST" \
		-v cluster_tag="${CLUSTER_TAG:-}" \
		-v level="$LEVEL" \
		-v code="$(cat "$CODE")" \
		-f 2-compare-and-deploy.sql
	echo
	echo "  ZERO ROWS UPDATED IS THE REFUSAL. There is no other one: rppd"
	echo "  reads none of the three columns and writes no reason for them."
	;;

grants)
	say "step 4. who may write rppd_function on each node"
	for n in $NODES; do
		printf '  %s\n' "$n"
		q "$n" "select '    ' || grantee || ' : ' || string_agg(privilege_type, ', ' order by privilege_type) \
from information_schema.role_table_grants where table_name = 'rppd_function' group by grantee order by grantee"
	done
	echo
	echo "  Whoever may write this table decides which code runs and which"
	echo "  secrets it may open. Everything above is one role's SQL."
	;;

*)
	echo "usage: sh gate.sh [read|compare|deploy|grants]"
	exit 2
	;;
esac
