#!/bin/sh
# 02-checksum: the decision table, one row at a time, against a database.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, so this
# script shows no output anywhere in this directory, and none is quoted from
# it. Three of the table's cells are additionally asserted by a unit test that
# needs no database at all - see checksum_cases.rs and the README - and that
# test is the only thing in this directory that anybody has run.
#
# It deploys for real. A dry run would show a refusal - the comparison runs
# before the dry-run branch in StatementLog::deploy - but it writes no history
# row, so the recorded checksums the later rows depend on would never appear,
# and nothing would say which bodies ran.
#
# Requires:
#   - the sge binary on PATH, and psql
#   - a database nobody minds it creating a schema called cs_demo in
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
# Then:  sh decision.sh
#
# Reset between runs:  psql -c 'drop schema if exists cs_demo cascade'
#                      psql -c "delete from public.sge_history where version = '1.0'"

set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"

say()  { printf '\n======== %s\n' "$*"; }
step() { printf '\n-- %s\n' "$*"; }
run()  { printf '+ %s\n' "$*"; "$@"; }
# a command expected to fail: report that it did, and carry on
fails() {
	printf '+ %s\n' "$*"
	if "$@"; then
		echo "   UNEXPECTED: that succeeded"
	else
		echo "   expected: the migration failed"
	fi
}
state() {
	run psql -f state.sql
}

say "row 1 of the table: no row - it runs"
step "the scripts directory, as it ships: bodies 1 of P, V and R"
run cp bodies/p_1.sql scripts/P1_0__prepare.sql
run cp bodies/v_1.sql scripts/V1_0__orders.sql
run cp bodies/r_1.sql scripts/R1_0__view.sql
run sge --source_dir=scripts --executed_by=row-1 migrate
state

say "row 2: checksum equal - it is skipped"
step "nothing edited, migrate again"
# Every times stays at 1, and no marker row is added. The schema file is
# still parsed and compared on this run; it just has nothing to write.
run sge --source_dir=scripts --executed_by=row-2 migrate
state

say "row 3, the R column: checksum differs, --checksum on - it runs"
step "edit the R file only, and leave the default --checksum alone"
run cp bodies/r_2.sql scripts/R1_0__view.sql
run sge --source_dir=scripts --executed_by=row-3-r migrate
state

say "row 3, the P and V column: checksum differs, --checksum on - it fails"
step "edit the V file only"
run cp bodies/v_2.sql scripts/V1_0__orders.sql
fails sge --source_dir=scripts --executed_by=row-3-v --checksum=yes migrate
state

step "and the P file, which is refused earlier in the order than the V"
# P runs before the schema file, so this stops the run sooner. Same error.
run cp bodies/p_2.sql scripts/P1_0__prepare.sql
fails sge --source_dir=scripts --executed_by=row-3-p --checksum=yes migrate
state

say "row 4: checksum differs, --checksum=no - it is skipped"
step "the same two changed files, with the check turned off"
# The migration succeeds and neither changed script runs. No marker row for
# 'V body 2' appears, and the recorded checksums are still the first bodies'.
# This is the trap: --checksum=no does not mean apply my changed script.
run sge --source_dir=scripts --executed_by=row-4 --checksum=no migrate
state

say "row 5, the R column: recorded checksum cleared - it runs"
step "put body 1 back in the R file, clear its row, deploy"
# The rollback-like move: the earlier text, a cleared checksum, a deploy.
run cp bodies/r_1.sql scripts/R1_0__view.sql
run psql -v type=R -v version=1.0 -f clear.sql
run sge --source_dir=scripts --executed_by=row-5-r --checksum=no migrate
state

say "row 5, the P and V column: cleared - it fails, or is skipped"
step "clear the V row, then deploy with the check on"
run psql -v type=V -v version=1.0 -f clear.sql
fails sge --source_dir=scripts --executed_by=row-5-v --checksum=yes migrate
state

step "the same cleared row, with the check off: skipped, not re-run"
# An empty recorded value differs from any computed one, so this is the same
# branch as row 4. The lever does nothing for a P or a V except stop the run.
run sge --source_dir=scripts --executed_by=row-5-v-off --checksum=no migrate
state

say "put the scripts directory back the way it ships"
run cp bodies/p_1.sql scripts/P1_0__prepare.sql
run cp bodies/v_1.sql scripts/V1_0__orders.sql
run cp bodies/r_1.sql scripts/R1_0__view.sql

printf '\n'
printf 'Read the marker table across the whole run: it gains exactly one row,\n'
printf 'from V body 1 at the start. Nothing after that ever applied a changed\n'
printf 'versioned script, with the check on or off.\n'
printf 'Read the view body: it follows the R file every time.\n'
