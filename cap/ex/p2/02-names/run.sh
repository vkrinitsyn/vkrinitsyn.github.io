#!/bin/sh
# 02-names: what the scan makes of each file name.
#
# Two halves, and only the first needs nothing but a Rust toolchain.
#
#   1. the assertions, in the product tree. These run in CI on every push
#      (sge/.github/workflows/coverage.yml), so this half re-runs what is
#      already green rather than discovering anything.
#
#   2. the names directory beside this script, pointed at by the tool itself.
#      This half needs a PostgreSQL: the scan happens after the connection is
#      made, so even `--dry_run` connects first. It was NOT RUN for the book -
#      the authoring machine has no PostgreSQL - and no output from it is
#      shown anywhere in this directory.
#
# Requires:
#   half 1: cargo, and a checkout of the sge repository in SGE
#   half 2: the sge binary on PATH, and a database nobody minds it reading.
#           Nothing here deploys: every command is --dry_run.
#
#   export SGE=/path/to/sge            # the repository, for half 1
#
# sge takes every setting from a config file, a flag, or an environment
# variable named after it in upper case - DB_HOST, DB_USER, DB_PASSWORD,
# DB_NAME, DB_PORT - as sge/examples/env/ shows. psql reads the PG* ones, so
# both sets are given below.
#
#   export DB_HOST=... DB_USER=... DB_PASSWORD=... DB_NAME=...
#
# Then:  sh run.sh            both halves, skipping either if it cannot run

set -eu
HERE=$(cd "$(dirname "$0")" && pwd)

say() { printf '\n== %s\n' "$*"; }
run() { printf '+ %s\n' "$*"; "$@"; }

say "1. the grammar's own assertions"
if [ -n "${SGE:-}" ] && [ -f "$SGE/Cargo.toml" ]; then
	# the four functions scan_cases.rs copies, and nothing else
	run sh -c "cd '$SGE' && cargo test --lib dbm_files"
else
	echo "   skipped: set SGE to a checkout of the sge repository"
fi

say "2. the names directory, read by the tool"
if command -v sge >/dev/null 2>&1 && [ -n "${DB_NAME:-}" ]; then
	# Six files read, two invisible, and the invisible two are in a
	# sub-directory, so the recursive scan meets them and still loads six.
	run sge --source_dir="$HERE/names/scan" --dry_run=true migrate

	# The same directory with recursion off. The top level of names/scan
	# holds no script at all, so this loads nothing.
	run sge --source_dir="$HERE/names/scan" --source_recur=no --dry_run=true migrate

	# A target of 1 drops V1_2__orders.sql and keeps R__view.sql, which has
	# no version in its name and is therefore 0.0.0, below every target.
	run sge --source_dir="$HERE/names/scan" --target=1 --dry_run=true migrate

	# And the one that stops the run: SGE-E203, before a statement is
	# issued. Expected to fail, so the exit code is swallowed here.
	printf '+ sge --source_dir=%s/names/stops --dry_run=true migrate\n' "$HERE"
	sge --source_dir="$HERE/names/stops" --dry_run=true migrate \
		&& echo "   UNEXPECTED: the scan did not stop" \
		|| echo "   expected: the scan stopped, nothing was deployed"
else
	echo "   skipped: needs the sge binary on PATH and DB_NAME set"
fi

printf '\n'
printf 'Half 2 prints the plan, not a deployment: --dry_run everywhere.\n'
printf 'Compare what it lists against the table in README.md.\n'
