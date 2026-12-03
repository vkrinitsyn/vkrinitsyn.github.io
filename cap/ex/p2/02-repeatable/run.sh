#!/bin/sh
# 02-repeatable: the stored-function round trip, the versioned variant, and
# the obligation neither of them enforces.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL and no
# container runtime, so no output from any part below is shown anywhere in
# this directory.
#
# Requires:
#   - parts 1 and 2: a checkout of the sge repository in SGE, and a container
#     runtime. sge/test.sh starts a PostgreSQL in Docker itself, builds the
#     binary if it is not there, and tears the container down after.
#   - part 3: the sge binary on PATH, psql, and a database nobody minds it
#     creating a schema called rr_demo in. It deploys for real: there is no
#     way to show a script running twice under --dry_run.
#
#   export SGE=/path/to/sge
#
# sge takes every setting from a config file, a flag, or an environment
# variable named after it in upper case - DB_HOST, DB_USER, DB_PASSWORD,
# DB_NAME, DB_PORT - as sge/examples/env/ shows. psql reads the PG* ones, so
# both sets are given below.
#
#   export DB_HOST=... DB_USER=... DB_PASSWORD=... DB_NAME=...
#   export PGHOST="$DB_HOST" PGUSER="$DB_USER"
#   export PGPASSWORD="$DB_PASSWORD" PGDATABASE="$DB_NAME"
#
# Then:  sh run.sh

set -eu
HERE=$(cd "$(dirname "$0")" && pwd)

say() { printf '\n== %s\n' "$*"; }
run() { printf '+ %s\n' "$*"; "$@"; }

say "1. the round trip: one R file, two sources, two answers"
# sge/examples/sp/ is the whole claim in one directory. Its test.sh copies
# sp_first.sql over R1__sp.sql, migrates, asks the function what it returns
# and diffs the answer against test1_result.txt; then copies sp_second.sql
# over the same file, migrates again, and diffs against test2_result.txt.
# Nothing else changed: the file's bytes did, so the script ran again.
#
# CI runs it as step E1 of sge/e2e/run.sh, which runs every
# examples/*/test.sh on a fresh PostgreSQL 14
# (sge/.github/workflows/e2e.yml, every push and daily).
if [ -n "${SGE:-}" ]; then
	run sh -c "cd '$SGE' && ./test.sh sp"
	printf '\n   to read the one history row and the function body:\n'
	printf '     cd %s && ./test.sh sp psql\n' "$SGE"
	printf '     psql -h localhost -p 5444 -U postgres -f %s/times.sql\n' "$HERE"
else
	echo "   skipped: set SGE to a checkout of the sge repository"
fi

say "2. the versioned variant: a repeatable that needs its own version's S"
# sge/examples/etl/R1__view_ddl.sql creates a view selecting columns that
# S1_0__schema.yaml declares at the same version. It could not be an
# unversioned repeatable: at 0.0.0 it would run against every database,
# including ones that have not reached 1.0, and break on all of them.
if [ -n "${SGE:-}" ]; then
	run sh -c "cd '$SGE' && ./test.sh etl"
else
	echo "   skipped: set SGE to a checkout of the sge repository"
fi

say "3. the obligation nothing enforces: an R file run twice"
# Two passes, twice over - once with a body that is not safe to run again,
# once with one that is. Same mechanism as sge/examples/sp/test.sh: the file
# is overwritten between the two migrations, which is what makes it re-run.
if command -v sge >/dev/null 2>&1 && [ -n "${DB_NAME:-}" ]; then
	cd "$HERE/idempotence"
	for kind in unsafe safe; do
		printf '\n   -- %s --\n' "$kind"
		run cp "body_${kind}_1.sql" R1__rr.sql
		run sge --source_dir=. --executed_by="${kind}-1" migrate
		run cp "body_${kind}_2.sql" R1__rr.sql
		# The unsafe pair is EXPECTED to fail here, on the primary key. The
		# exit code is swallowed so the check below still runs.
		printf '+ sge --source_dir=. --executed_by=%s-2 migrate\n' "$kind"
		sge --source_dir=. --executed_by="${kind}-2" migrate \
			|| echo "   the second pass failed - read the msg column below"
		run psql -f check.sql
	done
	rm -f R1__rr.sql
else
	echo "   skipped: needs the sge binary on PATH and DB_NAME set"
fi

printf '\n'
printf 'Part 3 deploys for real and leaves a schema called rr_demo behind.\n'
printf 'Nothing in part 3 was refused by the tool: no lint, no check, no\n'
printf 'warning. The word idempotence appears nowhere in its source, README,\n'
printf 'man page or documentation.\n'
