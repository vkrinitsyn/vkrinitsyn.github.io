#!/bin/sh
# 17-estates: re-derive every cell of gates.csv from the configuration it was
# read from. Run it on the authoring machine, on a CI box, or on any checkout -
# it reads text files, starts nothing, writes nothing and needs no database, no
# container runtime and no cluster.
#
#   GIT_ROOT=/path/to/the/checkouts sh gates.sh
#
# GIT_ROOT holds yt-cluster-lite/tests/ and sge/ side by side. Each line printed is
# <file>:<line>  <the text that was read>. A cell that cannot be found prints
# MISSING and the script exits 1: that is the signal that gates.csv and the tree
# have parted company, which is the only thing this script is for.
#
# It deliberately does NOT compare against gates.csv. A table checked against
# itself proves nothing; the point is to put the configuration's own lines in
# front of a reader who will then look at the table.
set -u
GIT_ROOT="${GIT_ROOT:-$(cd "$(dirname "$0")/../../../../.." && pwd)}"
T="$GIT_ROOT/yt-cluster-lite/tests"
S="$GIT_ROOT/sge"
rc=0

say() { printf '\n== %s\n' "$1"; }

# show <file> <extended regex> <what it is>: every matching line with its number
show() {
	f="$1"; re="$2"; what="$3"
	if [ ! -f "$f" ]; then
		printf '  MISSING  %s - no such file (%s)\n' "$f" "$what"; rc=1; return
	fi
	out="$(grep -nE "$re" "$f" 2>/dev/null)"
	if [ -z "$out" ]; then
		printf '  MISSING  %s - no line matching /%s/ (%s)\n' "$f" "$re" "$what"; rc=1; return
	fi
	printf '%s\n' "$out" | sed "s|^|  $(basename "$f"):|"
}

printf 'gates.sh - the four estates, from their own configuration\n'
printf 'GIT_ROOT=%s\n' "$GIT_ROOT"

say "the suite list, and the suites the coverage measurement does not count"
show "$T/nightly/nightly.sh" '^ALL_SUITES=|^COV_EXEMPT=|^SHORT_SUITES=|^TOPOLOGY_PARTS=|^JEPSEN_PARTS=' \
	'which suites exist, and which are exempt'

say "the topology parts: which script is in which nightly suite"
show "$T/topology/run_a.sh" '^TOPOLOGY_PARTS=|^PART_[1-9]=|^PY_SCRIPTS=' \
	'the roll (38_sge_worker.sh) and what shares its suite'

say "the hold of 2026-10-12: a tested script that is not nightly"
show "$T/topology/run_a.sh" '32_schema_change.sh' \
	'held out of the group run, run by hand meanwhile'

say "the package suites"
show "$T/nightly/nightly.sh" '^s_lxc\(\)|^s_migrate\(\)' 'how each is invoked'

say "the deps suite: the watch list, and unit tests only"
show "$T/nightly/nightly.sh" '^DEPS_FIXED=|^DEPS_REPOS=|^s_deps\(\)|cargo test --workspace \$which' \
	'the owner projects, and --lib --bins'

say "the coverage measurement: what it covers and what it leaves out"
show "$T/nightly/coverage.md" '^Not counted:|Written from|^\| ytserv ' \
	'the policy, the run it was taken on, and the workspace figure'

say "sge's own CI: every workflow in the repository"
if [ -d "$S/.github/workflows" ]; then
	ls -1 "$S/.github/workflows" | sed 's|^|  workflow: |'
	printf '  count: %s\n' "$(ls -1 "$S/.github/workflows" | wc -l | tr -d ' ')"
else
	printf '  MISSING  %s/.github/workflows\n' "$S"; rc=1
fi

say "coverage.yml: measured, and whether it gates"
show "$S/.github/workflows/coverage.yml" 'fail-under|llvm-cov' 'the gate, or the stated absence of one'

say "e2e.yml: what it runs, and whether it gates"
show "$S/.github/workflows/e2e.yml" 'cron|e2e/run.sh|fail-under|cargo test' 'the triggers, the run and the gate'

say "e2e/run.sh: whether the examples are gated"
show "$S/e2e/run.sh" 'examples/\*/test.sh|E1 ' 'the assertion over examples/'

say "the by-hand route over the sixteen example directories"
show "$S/test.sh" 'postgres:\$pg_ver|pg_ver=' 'the Docker PostgreSQL each example gets'
if [ -d "$S/examples" ]; then
	printf '  examples: %s directories, %s with a test.sh\n' \
		"$(find "$S/examples" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')" \
		"$(find "$S/examples" -mindepth 2 -maxdepth 2 -name test.sh | wc -l | tr -d ' ')"
else
	printf '  MISSING  %s/examples\n' "$S"; rc=1
fi

say "the roll's own suite total is the suite's, not the script's"
show "$T/nightly/results.yaml" '"topology-2", passed' 'what the suite reports'

printf '\n'
[ "$rc" = 0 ] && printf 'every cell found\n' || printf 'some cells were not found: gates.csv needs re-reading against the tree\n'
exit $rc
