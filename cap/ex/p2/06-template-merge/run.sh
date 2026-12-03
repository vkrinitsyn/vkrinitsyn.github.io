#!/bin/sh
# 06-template-merge - the two declarations past the real tool.
#
# merge.py models the merge and needs nothing. This script is the other half:
# it applies the same two files with the product and then reads the result out
# of the catalog, so that the column order, the trigger, the grants and the
# comments are PostgreSQL's answers rather than a model's.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime, single node throughout - nothing in the cluster material mentions
# templates. Fill the four connection lines in sge.cfg first and put the sge
# binary on PATH. Use a database nobody minds it creating the schemas `tmpl`
# and `tmpl2` in.
#
# S1_0__fields.yaml names set_changed_at() in a trigger, which no declaration
# can create, so P1_0__fn.sql beside it makes the function first - which is
# what a P file is for (chapter 2.06's second half).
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
echo "== the three tables declared in tmpl, and the two that exist"
echo "\$ psql -c '\\dt tmpl.*'"
psql -c '\dt tmpl.*'

echo
echo "== plain: the merge with nothing of its own"
psql -c '\d+ tmpl.plain'

echo
echo "== loud: the same template, four fields overridden"
psql -c '\d+ tmpl.loud'

echo
echo "== the grants, where nothing is deduplicated"
psql -c "select grantee, privilege_type from information_schema.role_table_grants
         where table_schema = 'tmpl' order by table_name, grantee, privilege_type"

echo
echo "== the list of two templates: the column order orders came out with"
psql -c "select table_name, ordinal_position, column_name
         from information_schema.columns where table_schema = 'tmpl2'
         order by table_name, ordinal_position"

echo
echo "== and the four a template does not hand down"
echo "   tmpl.audit_t declares transaction, labelAdmin and one data row."
echo "   Neither child should carry a row, and no label column should exist."
psql -c 'select count(*) as rows_in_plain from tmpl.plain'
psql -c 'select count(*) as rows_in_loud  from tmpl.loud'
