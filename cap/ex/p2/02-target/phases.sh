#!/bin/sh
# 02-target: four phase filters, each defaulting to --target.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, so this
# script shows no output anywhere in this directory. Every command below is
# --dry_run, so nothing is deployed even where it can run: the point is what
# the scan loaded, which is what a dry run prints.
#
# Requires:
#   - the sge binary on PATH
#   - a database nobody minds it reading. The scan happens after the
#     connection is made, so even a dry run connects first.
#   - a scripts directory with versions above and below the targets used
#     here. sge/examples/versions/ (V at 1.0 and 2.0) and
#     sge/tests/test_scen/ (P, S, V, R at 1.1 and 1.2) both work.
#
# sge takes every setting from a config file, a flag, or an environment
# variable named after it in upper case - DB_HOST, DB_USER, DB_PASSWORD,
# DB_NAME, DB_PORT - as sge/examples/env/ shows. psql reads the PG* ones, so
# both sets are given below.
#
#   export DB_HOST=... DB_USER=... DB_PASSWORD=... DB_NAME=...
#   export SRC=/path/to/sge/tests/test_scen
#
# Then:  sh phases.sh

set -eu
: "${SRC:?set SRC to a scripts directory}"

say() { printf '\n== %s\n' "$*"; }
run() { printf '+ %s\n' "$*"; "$@"; }

say "1. no target at all: the default is *, so everything found is loaded"
run sge --source_dir="$SRC" --dry_run=true migrate

say "2. one target for all four phases"
# --target is the default value of --pre_deploy, --schema_deploy,
# --version_deploy and --rr_deploy. A file past it is not loaded: not skipped
# at execution time, absent from the map the run walks.
run sge --source_dir="$SRC" --target=1.1 --dry_run=true migrate

say "3. a repeatable with no version in its name is 0.0.0, below every target"
# So a target that holds the schema back does not hold the mutable
# repeatables back. There is no setting for this: it falls out of the version
# grammar.
run sge --source_dir="$SRC" --target=0.1 --dry_run=true migrate

say "4. the schema taken to 2.0 with versioned scripts held at 1.4 - one command"
# Because the filter is per phase, this is not two runs and not a sequence.
run sge --source_dir="$SRC" \
        --schema_deploy=2.0 --pre_deploy=2.0 \
        --version_deploy=1.4 --rr_deploy=1.4 \
        --dry_run=true migrate

say "5. and the other way round, which is also one command"
run sge --source_dir="$SRC" \
        --schema_deploy=1.0 --pre_deploy=1.0 \
        --version_deploy=2.0 --rr_deploy=2.0 \
        --dry_run=true migrate

printf '\n'
printf 'Read what each run LOADED, not what it would have executed. A file\n'
printf 'past its phase filter is absent from the plan, not listed as skipped.\n'
