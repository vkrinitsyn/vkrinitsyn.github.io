#!/bin/sh
# 05-what-the-record-says - the two records of one mixed run, side by side, and
# the three questions neither answers.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL and no
# container runtime. The two expectation files in this directory are BYTE
# COPIES of the shipped example's own, which its test.sh diffs a real run
# against in CI; they are not output of anything run here.
#
# Requires: a checkout of sge and a container runtime for half 1 - the
# example's test.sh starts its own PostgreSQL 14, and `psql` as its second
# argument leaves it up, which is the only way record.sql has a database to
# read. Half 2 needs the sge binary and a database of your own.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }

# ---- half 1: the shipped example, and then the questions ---------------
if [ -n "${SGE_SRC:-}" ]; then
	say "cd \"$SGE_SRC\" && ./test.sh sql-and-yaml psql"
	echo "Run that by hand: it ends at a psql prompt on the database the"
	echo "mixed directory just built, and leaves two files behind in"
	echo "$SGE_SRC/examples/sql-and-yaml/ -"
	echo "  test_result.out.yaml   the snapshot this run took"
	echo "  test_result.out.sql    the filtered pg_dump of the same database"
	echo
	echo "Those two are what the example diffs against its committed"
	echo "test_result.yaml and test_result.sql. The copies in this"
	echo "directory are of the committed pair."
	echo
	echo "At the prompt:  \\i $(pwd)/record.sql"
	echo
	say "diff the committed pair against the copies here"
	diff "$SGE_SRC/examples/sql-and-yaml/test_result.yaml" \
	     snapshot.expected.yaml && echo "  snapshot copy: identical"
	diff "$SGE_SRC/examples/sql-and-yaml/test_result.sql" \
	     pg_dump.expected.sql && echo "  pg_dump copy: identical"
else
	echo "SGE_SRC unset: set it to a checkout of sge to check the two copies"
	echo "in this directory against the files they were copied from."
fi

# ---- half 2: a snapshot of a database of your own ----------------------
echo
echo "To take the same two records of a database of your own:"
echo
say "$SGE -c sge.cfg --snapshot_to=./mine.yaml snapshot"
echo "and the dump the example filters the same way it does:"
echo
echo "  pg_dump -s | grep -Ev '\\-\\-|SET|COMMENT ON|pg_catalog.set_config' \\"
echo "    > mine.sql"
echo
echo "Then read the two against each other. The question is not which is"
echo "bigger: it is which of the objects in your schema appears in only one"
echo "of them, and whether you could tell from either which half of the"
echo "directory made it."
echo
echo "Note the filter: COMMENT ON is removed, so a table's description is in"
echo "the snapshot and in the database and not in the dump. Each record is"
echo "missing something different."
