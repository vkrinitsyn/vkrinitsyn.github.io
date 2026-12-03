#!/bin/sh
# 04-contract-two-edits - the column that comes back, against a real database.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL. No output of
# this script appears in this directory. `recreate.py` is the half that was run,
# and it is a model of four rules rather than the product.
#
# Requires: psql and the sge binary, a database you may create a schema in, and
# the four connection lines of sge.cfg. No cluster, no container runtime, no
# options: nothing here needs a guard turned on, because nothing here asks the
# generator to drop anything. That is the whole problem.
#
# Five runs:
#
#   1  one-edit/    migrate   S1 creates the column, V2 drops it
#   2  one-edit/    migrate   S1 creates it again, V2 is recorded
#   3  two-edits/   migrate   the declaration no longer names it - and the
#                             column is STILL THERE, which is the finding
#   4  two-edits/   migrate   still there, steadily
#   5  two-edits/   migrate   with V3 now at a version that has not run
#
# Runs 3 and 4 are the half a reader is most likely to get wrong: removing the
# entity from the schema file stops the recreation and does not undo it.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }
cols() {
	psql -tAc "select column_name from information_schema.columns
	            where table_schema = 'ct' and table_name = 't'
	            order by ordinal_position" | tr '\n' ' '
	echo
}
hist() {
	psql -c "select source, version, source_type, ok, times from sge_history
	           order by id"
}

say "$SGE -c sge.cfg --source_dir=./one-edit migrate      # run 1"
"$SGE" -c sge.cfg --source_dir=./one-edit migrate
say "the columns"; cols

say "$SGE -c sge.cfg --source_dir=./one-edit migrate      # run 2, nothing changed on disk"
"$SGE" -c sge.cfg --source_dir=./one-edit migrate
say "the columns"; cols
say "the history"; hist

echo
echo "If old_col is in that list, the entity came back on a run in which"
echo "nothing on disk had changed, and the history shows V2 having run once"
echo "and succeeded. That is the article's scenario."

# The second edit, as a separate source folder rather than an edit in place, so
# that both versions of the declaration stay readable side by side. Against the
# same database: sge's history is in the database, so run 3 meets V2 already
# recorded, which is exactly the situation an operator who fixes this late is
# in.
say "$SGE -c sge.cfg --source_dir=./two-edits migrate     # run 3, the second edit"
"$SGE" -c sge.cfg --source_dir=./two-edits migrate
say "the columns"; cols

say "$SGE -c sge.cfg --source_dir=./two-edits migrate     # run 4"
"$SGE" -c sge.cfg --source_dir=./two-edits migrate
say "the columns"; cols

# V3 is in two-edits/ and has not run, so run 3 should already have dropped the
# column. If it did, runs 3 to 5 are all the same reading and the finding is in
# the contrast with runs 1 and 2. If it did not - because V3 was recorded on an
# earlier attempt, or because the version resolution put it elsewhere - say so:
# the point of the directory is what a recorded version does, not what this
# script expected.
say "$SGE -c sge.cfg --source_dir=./two-edits migrate     # run 5"
"$SGE" -c sge.cfg --source_dir=./two-edits migrate
say "the columns"; cols
say "the history"; hist

echo
echo "To see the late-fix case on its own, drop the schema, run one-edit"
echo "twice, then copy two-edits/S1_0__schema.yaml over one-edit's and run"
echo "one-edit again: the declaration has stopped naming the column, V2 is"
echo "recorded, and the column stays."
echo
echo "Clean up: psql -c 'drop schema ct cascade' and delete the sge_history"
echo "rows for these files if the same versions are to be run again."
