#!/bin/sh
# 07-load-end-to-end - the repository's own two-version case, walked by hand
# with the history table after each step.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL. No output of
# this script appears in this directory. The one thing this case produces that
# IS recorded - the two snapshot CSVs - is diffed against checked-in fixtures by
# sge/tests/integration-test4.rs on every CI run, and the README quotes those
# fixtures rather than anything from here.
#
# Requires: psql, the sge binary, a database you may create test_schema in, the
# four connection lines of sge.cfg, and SGE_SRC pointing at the sge repository.
# No cluster, no container runtime.
#
# Why by hand at all, when a test already walks it: the test asserts a schema
# dump and the two CSVs. It does not look at the history table, so the checksum
# skip, the times counter and the D row's keying are invisible in it. Those are
# the three things this script stops to read.
#
# Four steps:
#
#   1  case1   the table, and a versioned script's three rows
#   2  case2   the column, the two data files, and a versioned script's fifth
#   3  snapshot   both tables back out as CSV
#   4  case2 again   the checksum skip, with the files unchanged
set -eu

SGE="${SGE:-sge}"
SGE_SRC="${SGE_SRC:?set SGE_SRC to the sge repository, for its tests/test_scen}"
WORK="${WORK:-./work}"

say() { echo; echo "\$ $*"; }
read_state() { psql -f history.sql; }

# The case directories are copied, never migrated in place. sge writes into the
# directory it snapshots to - the generated D2__*.csv land beside the fixtures
# of the same name, which is why the repository carries both those files and
# their .dump goldens - and this script has no business touching either.
rm -rf "$WORK"
mkdir -p "$WORK"
cp -r "$SGE_SRC/tests/test_scen/case1" "$WORK/case1"
cp -r "$SGE_SRC/tests/test_scen/case2" "$WORK/case2"

# -- 1. version 1: the table and three rows ----------------------------------
# S1__schema.yaml declares test_table with id serial as primary key and no data
# file. V1_1__sample_ddl.sql inserts a SQL NULL, the text 'NULL' and 'third'.
say "$SGE -c sge.cfg --source_dir=$WORK/case1 --createdb=yes migrate"
"$SGE" -c sge.cfg --source_dir="$WORK/case1" --createdb=yes migrate

say "the state after version 1"
read_state

# -- 2. version 2: the column, the dictionary, the fifth row -----------------
# S1_2__schema.yaml adds tr int with a foreign key, names D1__test.csv on
# test_table, and declares test_ref_table with D1__test_ref.csv. Both files are
# version D1, so the weight decides: test_ref_table's declaration has no
# foreign-key column and test_table's has one, fewer first.
#
# No --etl: the default is apply, so each row is inserted only where the table
# does not have it - by key for D1__test.csv, whose header carries id, and by a
# full-row comparison for D1__test_ref.csv, whose header does not.
say "$SGE -c sge.cfg --source_dir=$WORK/case2 migrate"
"$SGE" -c sge.cfg --source_dir="$WORK/case2" migrate

say "the state after version 2"
read_state

echo
echo "Read the two tables now, before the snapshot. test_table should hold the"
echo "three rows of version 1, then 4444 from the CSV with its explicit id = 4,"
echo "then extra from the versioned script with id = 5. The 5 is the receipt"
echo "for the setval the loader ran after the CSV row: without it the script's"
echo "insert would have asked for 4 and the migration would have failed on the"
echo "primary key."

# -- 3. the snapshot: both tables back out -----------------------------------
# The result's own column names become the CSV header, and the file is written
# as D<n>__<schema>_<table>.csv under the snapshot directory. --snapshot_version
# fixes the D number, which is what makes the fixture names stable.
say "$SGE -c sge.cfg --source_dir=$WORK/case2 --snapshot_data=test_ref_table,test_table --snapshot_version=2 --snapshot_to=$WORK/out.yaml snapshot"
"$SGE" -c sge.cfg --source_dir="$WORK/case2" \
	--snapshot_data=test_ref_table,test_table --snapshot_version=2 \
	--snapshot_to="$WORK/out.yaml" snapshot

say "cat $WORK/D2__test_schema_test_table.csv"
cat "$WORK/D2__test_schema_test_table.csv"

say "cat $WORK/D2__test_schema_test_ref_table.csv"
cat "$WORK/D2__test_schema_test_ref_table.csv"

say "grep -n data_file $WORK/out.yaml"
# The snapshot writes data_file with the directory included. The load path
# prepends its own configured directory to whatever the declaration holds, so
# re-migrating this file joins the path twice. Chapter 09 carries that on.
grep -n data_file "$WORK/out.yaml"

# -- 4. the same migration again: nothing is read ----------------------------
# The checksum is compared before the file is opened, so an unchanged file is
# skipped with etl.unchanged and the loader never compares the file to the
# table. The cost of that economy is the next two commands.
say "$SGE -c sge.cfg --source_dir=$WORK/case2 migrate     # again, unchanged"
"$SGE" -c sge.cfg --source_dir="$WORK/case2" migrate

say "the state after the second run of version 2"
read_state

say "psql -c \"update test_schema.test_ref_table set test = 'edited' where id = 4\""
psql -c "update test_schema.test_ref_table set test = 'edited' where id = 4"

say "$SGE -c sge.cfg --source_dir=$WORK/case2 migrate     # the edit survives"
"$SGE" -c sge.cfg --source_dir="$WORK/case2" migrate

say "psql -c 'select id, test from test_schema.test_ref_table order by id'"
psql -c "select id, test from test_schema.test_ref_table order by id"

echo
echo "Expected: row 4 still reads edited. Its file holds 4444 and has not"
echo "changed, so the file was never opened and nothing compared the two. A"
echo "dictionary row somebody edits by hand stays edited until the file does."
echo
echo "Clean up: psql -c 'drop schema test_schema cascade'; rm -rf $WORK"
