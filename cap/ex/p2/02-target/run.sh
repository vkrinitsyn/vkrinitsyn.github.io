#!/bin/sh
# 02-target: the same directory at one target and then the next.
#
# All three halves run in the product's own tree. NOT RUN for the book: the
# authoring machine has no PostgreSQL and no container runtime, so no output
# from any of them is shown anywhere in this directory.
#
# Requires:
#   - a checkout of the sge repository in SGE
#   - half 1: a container runtime. sge/test.sh starts a PostgreSQL in Docker
#     itself and tears it down after.
#   - half 2: the PostgreSQL server binaries (initdb, postgres); each
#     integration test starts a throwaway server of its own.
#   - half 3: cargo only.
#
#   export SGE=/path/to/sge
#
# Then:  sh run.sh

set -eu
: "${SGE:?set SGE to a checkout of the sge repository}"

say() { printf '\n== %s\n' "$*"; }
run() { printf '+ %s\n' "$*"; "$@"; }

say "1. one directory, deployed at --target=1 and then at --target=2"
# sge/examples/versions/ holds V1_0__table.sql and V2_0__table.sql. Its
# test.sh migrates to 1, dumps the schema in YAML and in SQL and diffs both
# against test1_result.*, then migrates to 2 and diffs against test2_result.*.
# The first pair is the proof that 2.0 was not loaded: the schema after
# --target=1 has no test_ref_table and no foreign key, both of which
# V2_0__table.sql adds.
#
# CI runs this as step E1 of sge/e2e/run.sh, which runs every
# examples/*/test.sh on a fresh PostgreSQL 14
# (sge/.github/workflows/e2e.yml, every push and daily).
run sh -c "cd '$SGE' && ./test.sh versions"

printf '\n   to read the history between the two targets:\n'
printf '     cd %s && ./test.sh versions psql\n' "$SGE"

say "2. one directory of five types, at 1.1 and then at 1.2"
# sge/tests/integration-test1.rs runs tests/test_scen twice over - once with
# target=1.1, once with target=1.2 - comparing the schema against
# case1/test.result and case2/test.result, then asserting the deployment
# read-out's version, script_tag and executed_by for each. Same directory,
# two targets, two expected results.
#
# `cargo test` runs it on every push (sge/.github/workflows/coverage.yml).
run sh -c "cd '$SGE' && cargo test --test integration-test1"

say "3. the filter itself, with no database at all"
# a_target_and_no_recursion_narrow_what_is_loaded asserts that the files past
# the target are absent from the map, and flyway_file_names_parse that
# R__view.sql survives a target of 1.0.0 because its version is 0.0.0.
# target_cases.rs beside this script is a verbatim copy of both.
run sh -c "cd '$SGE' && cargo test --lib dbm_files"

say "4. the four phase filters, one command each"
printf '   not run from here: see phases.sh, which needs a database\n'

printf '\n'
printf 'Halves 1 and 2 are the same claim twice: a target cuts the scan, so\n'
printf 'the schema after it is the schema of a directory that never held the\n'
printf 'later files. Half 3 is why.\n'
