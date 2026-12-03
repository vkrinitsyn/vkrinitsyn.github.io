#!/bin/sh
# What the loader makes of the names in ./scripts, and of the three in
# ./refused. NOT RUN for the book: every sge command connects to the history
# database before it reads a file, so this needs a PostgreSQL and psql, and the
# authoring machine has neither.
#
# Connection comes from sge.cfg beside this script - fill its four lines in, or
# pass them here as --db_host=... and the rest. It prints every command before
# running it and changes nothing: plan is migrate's dry run, read only.
set -eu

SGE=${SGE:-sge}
CFG=${CFG:-sge.cfg}

say() { printf '\n== %s\n' "$1"; }
run() { printf '+ %s\n' "$*"; "$@" || true; }

say "the whole directory, nothing held back"
run "$SGE" -c "$CFG" --source_dir=./scripts plan

say "the same directory with a target of 1.0.0"
# V1_2__init.sql is 1.2 and is held back; V3__more.sql is 3.0.0 and is held
# back; nested/V2__more.sql is 2.0.0 and is held back. R__view.sql is 0.0.0,
# which is below the target, so the repeatable still goes.
run "$SGE" -c "$CFG" --source_dir=./scripts --target=1.0.0 plan

say "a name with no double underscore: SGE-E203"
run "$SGE" -c "$CFG" --source_dir=./refused/no-underscore plan

say "a version that is not one: SGE-E204"
run "$SGE" -c "$CFG" --source_dir=./refused/not-a-version plan

say "a four-part version: SGE-E204 as well"
run "$SGE" -c "$CFG" --source_dir=./refused/four-parts plan

say "the top level only, sub-directories left out"
run "$SGE" -c "$CFG" --source_dir=./scripts --source_recur=false plan
