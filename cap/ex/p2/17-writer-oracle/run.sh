#!/usr/bin/env sh
# 17-writer-oracle: run the migration suite's own judge over this directory's
# fixtures. `verify.py` is a byte-for-byte copy of
# yt-cluster-lite/tests/migrate/verify.py; the fixtures are this directory's.
#
# No database, no cluster, no container runtime, no network. python3 and these
# files, and it is deterministic.
#
#   sh run.sh            # the faulted fixture: exits 4
#   sh run.sh clean      # the correct one:     exits 0
#
# The exit code is verify.py's own: the number of checks that failed.
set -u
PY="${PYTHON:-python3}"
HERE="$(cd "$(dirname "$0")" && pwd)"
case "${1:-faulted}" in
	clean) ROWS="$HERE/fixtures/rows-clean.txt" ;;
	faulted) ROWS="$HERE/fixtures/rows.txt" ;;
	*) echo "usage: sh run.sh [faulted|clean]" >&2; exit 2 ;;
esac

# the four node uuids, each paired with its writer's log - the shape
# migrate/50_compare.sh builds from `nuuid <n>` and the pulled writer.log
"$PY" "$HERE/verify.py" "$ROWS" \
	11111111-1111-4111-8111-111111111111="$HERE/fixtures/writer.n1.log" \
	22222222-2222-4222-8222-222222222222="$HERE/fixtures/writer.n2.log" \
	33333333-3333-4333-8333-333333333333="$HERE/fixtures/writer.n3.log" \
	44444444-4444-4444-8444-444444444444="$HERE/fixtures/writer.n4.log"
rc=$?
echo "verify.py exited $rc - the number of checks that failed"
exit $rc
