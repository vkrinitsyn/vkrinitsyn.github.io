#!/bin/sh
# 06-comment-cut - the same shapes past the real parser.
#
# cut.py models the two functions and needs nothing. This script is the other
# half: it puts S1_0__cut.yaml in front of the product and then reads the
# catalog, so that the column names, the defaults, the trigger and the grant
# are PostgreSQL's answers rather than a model's.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here
# guesses a host - and put the sge binary on PATH. Use a database nobody minds
# it creating a schema called `cut` in, and a role called `reader`:
#
#   psql -c 'create role reader'
#
# READ THE PLAN FIRST. The generated statements are where the two functions
# are visible; the catalog is where their consequences are. The point of the
# directory is that neither the plan nor the catalog contains a warning.
#
# Every command is printed before it runs. Nothing is written outside the
# database.
set -eu

SGE="${SGE:-sge}"

echo "\$ $SGE -c sge.cfg plan"
"$SGE" -c sge.cfg plan

echo
echo "\$ $SGE -c sge.cfg migrate"
"$SGE" -c sge.cfg migrate

echo
echo "== the columns, in order, with their defaults"
psql -c "select ordinal_position, column_name, column_default
         from information_schema.columns
         where table_schema = 'cut' and table_name = 'cut_me'
         order by ordinal_position"

echo
echo "== the whole table, the comment included"
psql -c '\d+ cut.cut_me'

echo
echo "== the trigger's name"
psql -c "select tgname from pg_trigger t
         join pg_class c on c.oid = t.tgrelid
         join pg_namespace n on n.oid = c.relnamespace
         where n.nspname = 'cut' and c.relname = 'cut_me' and not t.tgisinternal"

echo
echo "== the grantees"
psql -c "select grantee, privilege_type from information_schema.role_table_grants
         where table_schema = 'cut' order by grantee, privilege_type"

echo
echo "== and the table is still there"
psql -c '\dt cut.*'
