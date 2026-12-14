#!/bin/sh
# 15-test-level: deploy with the test armed, read the failure, then watch
# the body run anyway.
#
# It follows yt-cluster-lite/tests/topology/92e_rppd_test.sh - the public check
# of test(level) - in the order that script makes its assertions, with two
# differences, and both are this directory's point:
#
#   * the test fails because the DATABASE is one column short, not
#     because the code returns 5. 92e's failing function returns 5 (its
#     T4); nothing in either repository fails a test on a schema
#     mismatch.
#   * the stamp is read AFTER a failing test. 92e asserts the stamp (T3)
#     after a passing one and the failure (T4) on a function it never
#     stamps. The join - failed, and stamped anyway - is asserted
#     nowhere, which is why this directory is Illustrative.
#
#   export NODES="n1 n2 n3"   # every node, addresses as the N rows give
#   export YX_DB=app
#   export FN_ID=1521 LEVEL=1
#   sh test-level.sh master   # which node is the rppd master
#   sh test-level.sh deploy   # steps 0 to 4: the deploy and the failure
#   sh test-level.sh event    # step 5: the body, on the same database
#   sh test-level.sh expand   # add the column, re-arm, and read it pass
#
# NOT RUN for the book: the authoring machine has no PostgreSQL, no
# container runtime and no cluster. There is no transcript below.
set -u

: "${NODES:?set NODES to every node's address, space separated}"
DB="${YX_DB:-app}"
FN_ID="${FN_ID:-1521}"
LEVEL="${LEVEL:-1}"
TBL="${TBL:-public.tl_t}"
WAIT="${WAIT:-150}"

q() { printf '%s\n' "$2" | psql -X -tAq -v ON_ERROR_STOP=1 -d "$DB" -h "$1" 2>&1; }
say() { printf '\n== %s ==\n' "$1"; }

# the rppd master: the only node that runs a deploy's test
master_now() {
	for n in $NODES; do
		case "$(q "$n" "select coalesce(max(master::text), 'f') from rppd_config")" in
		t) echo "$n"; return ;;
		esac
	done
}

case "${1:-master}" in

master)
	say "which node runs a deploy's test"
	for n in $NODES; do
		printf '  %-16s master=%-6s runtimes=%s\n' "$n" \
			"$(q "$n" "select coalesce(max(master::text),'-') from rppd_config")" \
			"$(q "$n" "select coalesce(string_agg(distinct runtimes, ' '), '-') from rppd_config")"
	done
	cat <<'EOF'

  A deploy's test(level) runs on the master and nowhere else. Where
  rppd_function is a plain local table - as both public cluster checks
  say it is - each node has its own copy of the row and its own
  test_timestamp, so a node that was never the master has never tested,
  and will test on deploy the moment it becomes one. 92e_rppd_test.sh
  T6's own branch covers that case from the other side.
EOF
	;;

deploy)
	M="$(master_now)"
	[ -n "$M" ] || { echo "no rppd master in rppd_config; set one or start the service"; exit 2; }
	say "steps 0 to 1: the table one column short, and the deploy, on $M"
	psql -X -v ON_ERROR_STOP=1 -d "$DB" -h "$M" \
		-v fn_id="$FN_ID" -v tbl="$TBL" -v level="$LEVEL" \
		-c "\\set code \`cat fn_missing_column.py\`" \
		-c "\\i deploy.sql" 2>&1 | sed -n '1,/wait for the load/p'

	say "waiting for the load: a start, or the next whole-table reload"
	i=0
	while [ "$i" -lt "$WAIT" ]; do
		S="$(q "$M" "select count(*) from rppd_function_log \
where fn_id = $FN_ID and test_level is not null and took_ms >= 0")"
		[ "${S:-0}" -ge 1 ] && break
		i=$((i + 5))
		sleep 5
	done

	say "steps 2 to 4: the failing log row, the stamp, and nothing written"
	printf '  log row   : %s\n' \
		"$(q "$M" "select coalesce(error_msg, '<none>') from rppd_function_log \
where fn_id = $FN_ID and test_level is not null order by id desc limit 1")"
	printf '  output    : %s\n' \
		"$(q "$M" "select coalesce(replace(output, chr(10), ' | '), '<none>') \
from rppd_function_log where fn_id = $FN_ID and test_level is not null order by id desc limit 1")"
	printf '  stamped   : %s\n' \
		"$(q "$M" "select test_timestamp is not null from rppd_function where id = $FN_ID")"
	printf '  error col : %s\n' \
		"$(q "$M" "select coalesce(error, '<null>') from rppd_function where id = $FN_ID")"
	printf '  test wrote: %s rows (expect 0: rolled back)\n' \
		"$(q "$M" "select count(*) from tl_sink where data like '%test wrote%'")"
	echo "  the declaration nothing read:"
	q "$M" "select '    required_version=' || coalesce(required_version,'NULL') \
|| ' min=' || coalesce(min_schema_version,'NULL') \
|| ' tag=' || coalesce(schema_git_tag,'NULL') from rppd_function where id = $FN_ID"
	;;

event)
	M="$(master_now)"
	say "step 5: a commit to the table, with the test already failed"
	q "$M" "begin; insert into tl_t (id, ref_code) values (1, 'abc'); \
select yt_complete(true); commit;" >/dev/null
	sleep 10
	echo "  the sink:"
	q "$M" "select '    ' || data from tl_sink order by id"
	echo "  the log, tests and calls together:"
	q "$M" "select '    id=' || id || ' level=' || coalesce(test_level::text,'-') \
|| ' took=' || coalesce(took_ms::text,'-') || ' err=' || coalesce(left(error_msg, 60),'-') \
from rppd_function_log where fn_id = $FN_ID order by id"
	cat <<'EOF'

  The body ran. The test said the column is missing, the row was
  stamped, the function stayed loaded, and the event ran it anyway. No
  refusal exists to show here, and that is the finding - not a defect of
  the lab.
EOF
	;;

expand)
	M="$(master_now)"
	say "the expand step, and the test re-armed"
	q "$M" "alter table tl_t add column if not exists settled_at timestamptz" >/dev/null
	q "$M" "update rppd_function set test_timestamp = null where id = $FN_ID" >/dev/null
	echo "  waiting for the next load"
	i=0
	while [ "$i" -lt "$WAIT" ]; do
		T="$(q "$M" "select test_timestamp is not null from rppd_function where id = $FN_ID")"
		[ "$T" = t ] && break
		i=$((i + 5))
		sleep 5
	done
	printf '  stamped again : %s\n' "${T:-<not within ${WAIT}s>}"
	printf '  last test row : %s\n' \
		"$(q "$M" "select 'err=' || coalesce(error_msg,'<none>') || ' out=' \
|| coalesce(replace(output, chr(10), ' | '), '<none>') from rppd_function_log \
where fn_id = $FN_ID and test_level is not null order by id desc limit 1")"
	echo "  Setting test_timestamp NULL alone re-runs the test: with new"
	echo "  code, or on its own. It is the only lever a deploy has here."
	;;

*)
	echo "usage: sh test-level.sh [master|deploy|event|expand]"
	exit 2
	;;
esac
