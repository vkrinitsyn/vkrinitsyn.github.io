#!/bin/sh
# 11-versioned-r/run.sh - a trigger function bound to its schema change in one
# version, run in two steps so that the binding is visible.
#
# NOT RUN. The authoring machine has no PostgreSQL, so no output of this script
# is shown anywhere in this directory. The claims the directory rests on are
# read off named tests in sge's own tree instead, and the README cites them.
#
# Four steps:
#
#   1  deploy with a TARGET of 1.0. The 1.0 body lands, the 1.1 column and the
#      1.1 body do not. A database stopped here is a 1.0 database and the 1.0
#      body is the right body for it.
#   2  read the deployed body out of the database. The version comment is in
#      it, so the database says which code version it runs.
#   3  deploy with no target. Version 1.1's pass adds the column and then
#      replaces the body, in that order, in one run.
#   4  read it again, and write a row from the OLD release's point of view -
#      an insert that knows nothing about email_domain - to check obligation 1:
#      the 1.1 body still works for a writer that does not supply the column.
#
# Requires: the `sge` binary, `psql`, a PostgreSQL reachable by the four lines
# of sge.cfg, a password in PGPASSWORD, and a user who may create the schema
# `app`, a function in it and a function in `public`. No cluster, no container
# runtime, and no migration options: the defaults are in force throughout.
#
# Environment:
#   SGE    the sge binary, default `sge` on the path
#   SRC    the directory holding the scripts, default this one

set -u

SGE="${SGE:-sge}"
SRC="${SRC:-.}"
CFG="${CFG:-sge.cfg}"

say() { echo ""; echo "=== $*"; }
body() {
    psql -X -q -A -t -c \
      "select pg_get_functiondef('app.orders_email()'::regprocedure)" \
      2>&1 | sed 's/^/    /'
}

say "0. what would run, before anything runs"
"$SGE" -c "$CFG" --source_dir="$SRC" plan
echo "  Read the order in it: P, then S, then V, then R, version by version."
echo "  Version 0 comes first, and R__orders_audit.sql is in it."

say "1. deploy with a target of 1.0"
"$SGE" -c "$CFG" --source_dir="$SRC" --target=1.0 migrate
echo "  P1_0, S1_0 and R1_0 ran, and R__orders_audit.sql too - a target never"
echo "  filters an unversioned repeatable out. S1_1 and R1_1 did not run."

say "2. the body the database now holds"
body
psql -X -q -A -t -c \
  "select column_name from information_schema.columns
    where table_schema = 'app' and table_name = 'orders'
    order by ordinal_position" | sed 's/^/    /'
echo "  The body should carry 1.0#PROJ-1234 and nothing else, and there should"
echo "  be no email_domain column. A 1.0 database, with its own 1.0 body."

say "3. deploy everything: version 1.1's pass, in order"
"$SGE" -c "$CFG" --source_dir="$SRC" migrate
echo "  One pass, two files: S1_1 added the column, then R1_1 replaced the"
echo "  body. Nothing re-ran at 1.0 - a V script runs once, and R1_0's"
echo "  checksum has not changed."

say "4. the body again, and a write from the old release's point of view"
body
psql -X -q -A -t -c \
  "insert into app.orders (email, total) values ('Someone@Example.COM', 9.99)
   returning id, email, email_domain" | sed 's/^/    /'
echo "  The body should carry both comments, 1.0#PROJ-1234 and 1.1#PROJ-1301."
echo "  The insert names neither email_domain nor a lower-case address, which"
echo "  is exactly what the old release's code does, and both columns should"
echo "  come back filled. That is obligation 1: the 1.1 body derives the new"
echo "  column instead of expecting a writer to supply it."

say "5. the history, which is the record of all of it"
psql -X -c \
  "select source_type, version, source, ok, times, checksum
     from public.sge_history order by id" | sed 's/^/    /'
echo "  R1_0 and R1_1 are two rows with two checksums, which is the whole"
echo "  point of the copy: one database's history says which body it got."
echo "  R__orders_audit.sql is one row at version 0, and its times column is"
echo "  what counts up if it is edited and the run repeated."

say "6. clean up"
psql -X -q -c "drop schema if exists app cascade;
               drop function if exists public.sge_audit_mark(text);
               delete from public.sge_history" | sed 's/^/    /'
