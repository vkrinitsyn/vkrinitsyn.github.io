#!/bin/sh
# 02-history: one history table, two --db_target labels, and a mislabelled run.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL and no
# container runtime, so this script shows no output anywhere in this
# directory, and none is quoted from it. Nothing in sge/examples/ or
# sge/tests/ demonstrates two labels in one table either - that part of the
# chapter is mechanism plus a stated intention, and this script is what would
# turn it into a worked pair of rows.
#
# It prints every command before running it and writes nothing outside the
# two databases it is given.
#
# Requires:
#   - psql and the sge binary on PATH
#   - two databases nobody minds it migrating. They must be separate
#     databases: the point of the script is that one history table describes
#     both and names neither.
#   - two scripts directories, so that the second label can be moved to the
#     wrong database without re-running what the first one already applied
#
# sge takes every setting from a config file, a flag, or an environment
# variable named after it in upper case - DB_HOST, DB_USER, DB_PASSWORD,
# DB_NAME, DB_PORT - as sge/examples/env/ shows. psql reads the PG* ones, so
# both sets are given below.
#
#   export DB_HOST=... DB_USER=... DB_PASSWORD=...
#   export PGHOST="$DB_HOST" PGUSER="$DB_USER" PGPASSWORD="$DB_PASSWORD"
#   export DB_A=sge_demo_a     # holds the history table for both
#   export DB_B=sge_demo_b     # the database the dev label is created for
#   export SRC=./v1            # the scripts of version 1.0
#   export SRC2=./v11          # one script, at version 1.1, and nothing else
#
# Then:  sh second_label.sh

set -eu

: "${DB_A:?set DB_A}" "${DB_B:?set DB_B}"
: "${SRC:?set SRC to the 1.0 scripts}" "${SRC2:?set SRC2 to the 1.1 script}"
HIST_SCHEMA=${HIST_SCHEMA:-public}
HIST_TABLE=${HIST_TABLE:-sge_history}
H="$HIST_SCHEMA.$HIST_TABLE"

say() { printf '\n== %s\n' "$*"; }
run() { printf '+ %s\n' "$*"; "$@"; }

say "1. the history table in DB_A, and its baseline row"
run sge --db_name="$DB_A" --schema="$HIST_SCHEMA" --table="$HIST_TABLE" prepare
run psql -d "$DB_A" -c \
  "select target, source_type, version, source, checksum
     from $H where source = 'baseline'"

say "2. DB_A migrated with no label at all: target is the empty string"
run sge --db_name="$DB_A" --schema="$HIST_SCHEMA" --table="$HIST_TABLE" \
        --source_dir="$SRC" --executed_by=run-1 migrate

say "3. DB_B migrated under the dev label, history still in DB_A"
# --logdb_* carries the history's connection; anything unset inherits its
# --db_* value, so only the name has to be given. --logdb=primary keeps one
# copy, in DB_A, and creates no log table in DB_B.
run sge --db_name="$DB_B" --logdb_name="$DB_A" --logdb=primary \
        --schema="$HIST_SCHEMA" --table="$HIST_TABLE" \
        --source_dir="$SRC" --db_target=dev --db_catalog=orders \
        --executed_by=run-2 migrate

say "4. the two sets of rows, side by side"
run psql -d "$DB_A" -c \
  "select target, source_type, version, source, ok, times, catalog, executed_by
     from $H order by target, source_type, version"

say "5. the baseline rows: one per target, and the lock is taken per target"
# Two runs under different labels against this one table serialise on nothing.
run psql -d "$DB_A" -c \
  "select target, source, created_on from $H
    where source = 'baseline' order by target"

say "6. version 1.1 deployed under the dev label - at the wrong database"
# The label is not checked against the connection, so this succeeds. It
# applies 1.1 to DB_A and records it as the dev label's.
run sge --db_name="$DB_A" --logdb_name="$DB_A" --logdb=primary \
        --schema="$HIST_SCHEMA" --table="$HIST_TABLE" \
        --source_dir="$SRC2" --db_target=dev --db_catalog=orders \
        --executed_by=run-3 migrate

say "7. what the dev label says it is at"
run psql -d "$DB_A" --csv -c \
  "select target, catalog, source_type, version, source, ok, executed_by
     from $H where target = 'dev' order by source_type, version"

say "8. and what DB_B, which the dev label is about, actually has"
run psql -d "$DB_B" -c '\dt+ *.*'

printf '\n'
printf 'The dev rows claim 1.1. DB_B never received it: 1.1 went to DB_A,\n'
printf 'under a label that is free text and is verified against nothing.\n'
printf 'Read the dev rows and try to say which database each is about.\n'
printf 'There is no column that answers it - see read_back.sql, query 1.\n'
