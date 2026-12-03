#!/bin/sh
# 06-sql-slots - every slot filled once, then every write-once slot changed.
#
# Two passes, because the claim needs both:
#
#   pass 1  P1_0__sp.sql and S1_0__slots.yaml - the table created, with each
#           fragment in the statement the README's table names
#   pass 2  S2_0__unchanged.yaml added - every write-once slot given a new
#           value, and nothing happening
#
# Run on any host with psql, pg_dump and the sge binary; no cluster, no
# container runtime. Fill the four connection lines in sge.cfg first - nothing
# here guesses a host - and put the sge binary on PATH. Use a database nobody
# minds it creating a schema called `slots` in.
#
# The method is the shipped example's own: migrate, then pg_dump the schema and
# read the result, rather than trusting the tool's own account of what it did
# (sge/examples/sql-and-yaml/test.sh does exactly this, and diffs the dump
# against a file kept in the repository).
#
# Every command is printed before it runs. The only thing written outside the
# database is the staging directory ./one, which is emptied each time and
# removed at the end, and slots-1.sql / slots-2.sql, the two dumps.
set -eu

SGE="${SGE:-sge}"

stage() { # stage <file>... - the files this pass loads
	rm -rf ./one
	mkdir ./one
	for f in "$@"; do cp "$f" "./one/$f"; done
}

echo "== pass 1: the table created, every slot filled"
stage P1_0__sp.sql S1_0__slots.yaml
echo "\$ $SGE -c sge.cfg plan"
"$SGE" -c sge.cfg plan
echo "\$ $SGE -c sge.cfg migrate"
"$SGE" -c sge.cfg migrate
echo "\$ pg_dump -s -n slots > slots-1.sql"
pg_dump -s -n slots > slots-1.sql
cat slots-1.sql

echo
echo "== pass 2: every write-once slot changed, and nothing to do"
stage P1_0__sp.sql S1_0__slots.yaml S2_0__unchanged.yaml
echo "\$ $SGE -c sge.cfg plan"
"$SGE" -c sge.cfg plan
echo "\$ $SGE -c sge.cfg migrate"
"$SGE" -c sge.cfg migrate
echo "\$ pg_dump -s -n slots > slots-2.sql"
pg_dump -s -n slots > slots-2.sql

echo
echo "== the finding: the two dumps, compared"
echo "\$ diff slots-1.sql slots-2.sql"
diff slots-1.sql slots-2.sql && echo "   identical - which is the whole claim"

echo
echo "== and what a snapshot of it carries"
echo "\$ $SGE -c sge.cfg --snapshot_to=slots-snapshot.yaml snapshot"
"$SGE" -c sge.cfg --snapshot_to=slots-snapshot.yaml snapshot
cat slots-snapshot.yaml

rm -rf ./one
