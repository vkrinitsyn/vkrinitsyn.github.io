#!/bin/sh
# 03-twice - one file, three applies: an empty database, the database it just
# made, and once more.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here
# guesses a host - and put the sge binary on PATH. Use a database nobody minds
# it creating a table in.
#
# Every command is printed before it runs. Nothing is written outside the
# database named in sge.cfg.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "== $1"; echo "\$ $2"; }

run() { say "$1" "$2"; shift 2; "$@"; }

run "pass 1, the plan: what an empty database is missing" \
    "$SGE -c sge.cfg plan" \
    "$SGE" -c sge.cfg plan
run "pass 1, the apply" \
    "$SGE -c sge.cfg migrate" \
    "$SGE" -c sge.cfg migrate
psql -f history.sql

run "pass 2, the plan: the same file against the database it just made" \
    "$SGE -c sge.cfg plan" \
    "$SGE" -c sge.cfg plan
run "pass 2, the apply" \
    "$SGE -c sge.cfg migrate" \
    "$SGE" -c sge.cfg migrate
psql -f history.sql

run "pass 3, the plan again" \
    "$SGE -c sge.cfg plan" \
    "$SGE" -c sge.cfg plan
run "pass 3, the apply again" \
    "$SGE -c sge.cfg migrate" \
    "$SGE" -c sge.cfg migrate
psql -f history.sql

# The library's own path, for the same three applies without the tool, the
# versions or the history. It is one call: connect, one transaction, default
# options, commit, and the count of tables changed comes back - 1, then 0,
# then 0. schema_guard/tests/e2e_evolve.rs asserts the first two of those
# three; the third is here because nothing asserts it anywhere.
echo
echo "== the same three applies through the library, if you would rather:"
echo "   migrate1(load_schema_from_file(\"scripts/S1__items.yaml\")?, &url)"
echo "   - see schema_guard/agent.md, API"
