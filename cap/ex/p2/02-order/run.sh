#!/bin/sh
# 02-order: the P, S, V, R, after sequence at one version.
#
# Everything this example asserts is already asserted in the product's own
# tree, and both halves below run there rather than here. NOT RUN for the
# book: the authoring machine has no PostgreSQL and no container runtime, so
# no output from either half is shown anywhere in this directory.
#
# Requires:
#   - a checkout of the sge repository in SGE
#   - half 1: a container runtime. sge/test.sh starts a PostgreSQL in Docker
#     itself, builds the binary if it is not there, and tears the container
#     down after.
#   - half 2: the PostgreSQL server binaries (initdb, postgres). Each
#     integration test starts a throwaway server of its own on a port of its
#     own, under /tmp/tests (sge/tests/README.md).
#
#   export SGE=/path/to/sge
#
# Then:  sh run.sh

set -eu
: "${SGE:?set SGE to a checkout of the sge repository}"

say() { printf '\n== %s\n' "$*"; }
run() { printf '+ %s\n' "$*"; "$@"; }

say "1. the shipped example whose four types all sit at version 1.0"
# P creates a trigger function and an extension; S declares a table whose
# trigger and column default need both; V alters that table using the
# extension's function and inserts a row; R updates the row V inserted. No
# other order runs at all, so a green run is the proof.
#
# This is step E1 of sge/e2e/run.sh in CI, which runs every examples/*/test.sh
# on a fresh PostgreSQL 14 (sge/.github/workflows/e2e.yml, every push and
# daily).
run sh -c "cd '$SGE' && ./test.sh sql-and-yaml"

# ...and with `psql` as a second argument it leaves the container up, so the
# history can be read with order.sql:
printf '\n   to read the history afterwards:\n'
printf '     cd %s && ./test.sh sql-and-yaml psql\n' "$SGE"
printf '     psql -h localhost -p 5444 -U postgres -f %s/order.sql\n' \
	"$(cd "$(dirname "$0")" && pwd)"

say "2. the test scenarios, which check the arrangement rather than run it"
# tests/test_scen/case1 and case2 hold P, S, V, R and an after script at two
# versions. At 1.2 the V script inserts into a table its own version's S file
# declares - so the order is checked by dependency, not asserted - and the
# resulting schema is diffed against case2/test.result while the deployment
# read-out is asserted with its version, tag and executor.
#
# `cargo test` runs these on every push (sge/.github/workflows/coverage.yml).
run sh -c "cd '$SGE' && cargo test --test integration-test --test integration-test1"

say "3. after_each, which runs twice in a version that has a P file"
# No test covers this and no history row records it, so it has to be read out
# of the log. Copy after_each.sql beside this script into a scripts directory
# with a P file at its first version and count the markers.
printf '   not scripted here: see the header of after_each.sql\n'

printf '\n'
printf 'Half 1 is the order proved by dependency. Half 2 is the same order\n'
printf 'with the result asserted. Neither was run for the book.\n'
