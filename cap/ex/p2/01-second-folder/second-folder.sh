#!/bin/sh
# Taking over a database another tool already migrates. NOT RUN for the book:
# this needs the sge binary, psql and a PostgreSQL to connect to, and the
# authoring machine has none of the three.
#
# sge takes its connection from sge.cfg beside this script - fill its four
# lines in; the psql of step 0 takes libpq's own environment, so export PGHOST,
# PGDATABASE, PGUSER and PGPASSWORD to the same database.
#
# The inherited folder stands in for the other tool's: step 0 applies it with
# psql, by hand, as that tool would have, and sge never sees it.
set -eu

SGE=${SGE:-sge}
CFG=${CFG:-sge.cfg}

say() { printf '\n== %s\n' "$1"; }
run() { printf '+ %s\n' "$*"; "$@"; }

say "0. the state we are taking over: the other tool's two scripts, by hand"
# Stand-in for a Flyway project already in production. Its own history table,
# whatever it is, is left exactly where it stands: nothing here reads it.
for f in inherited/V1__init.sql inherited/V2__add_email.sql; do
	run psql -v ON_ERROR_STOP=1 -f "$f"
done

say "1. prepare: the history table the configuration names, and nothing else"
# sge.sql_history, not public.sge_history. prepare creates that table, its
# sequence and its primary key - no application object is touched - and writes
# the baseline row. new/after.sql reads the table back at the end.
run "$SGE" -c "$CFG" --source_dir=./new prepare

say "2. the first migrate from the second folder"
# V3__add_phone.sql runs; the inherited folder is not in source_dir, so its two
# scripts cannot be run a second time by construction rather than by a check.
run "$SGE" -c "$CFG" --source_dir=./new migrate

say "3. a file inserted below a version already applied"
run cp later/V2_5__add_index.sql new/
run "$SGE" -c "$CFG" --source_dir=./new migrate

say "4. the history, read back"
run "$SGE" -c "$CFG" --source_dir=./new info

printf '\nTo start over: drop the sge schema, drop the users table, and remove\n'
printf 'new/V2_5__add_index.sql.\n'
