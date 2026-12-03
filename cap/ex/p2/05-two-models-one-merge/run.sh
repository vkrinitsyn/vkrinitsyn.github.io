#!/bin/sh
# 05-two-models-one-merge/run.sh - the two models against a real database.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL. No output of
# this script appears in this directory. `merge.sh` is the half that was run,
# and it is a text merge rather than the product.
#
# Requires: psql and the sge binary, a database you may create a schema called
# test_schema in, and the four connection lines of sge.cfg. No cluster, no
# container runtime, no options.
#
# Four runs, each into a schema of its own so that they do not meet:
#
#   1  work-yaml/   the merged declaration, one apply, two columns
#   2  work-sql/    the base script and the two one-column scripts
#   3  work-clash/  the same, with John's script declaring name as text
#   4  work-yaml/   the merged declaration again, to show it is the same file
#
# Run 3 is the one to watch. There was no text conflict in run 3's files -
# merge.sh shows that - so the first time anybody learns about the clash is
# when V1_2 reaches the database.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }
cols() {
	psql -tAc "select table_name, column_name, data_type
	             from information_schema.columns
	            where table_schema = 'test_schema'
	            order by table_name, ordinal_position"
}
hist() {
	psql -c "select id, source_type, version, source, ok, msg
	           from sge_history order by id"
}

rm -rf work-yaml work-sql work-clash
mkdir work-yaml work-sql work-clash
cp yaml/merged.yaml work-yaml/S1_0__schema.yaml
cp sql/V1_0__base.sql sql/V1_1__schema_alise.sql sql/V1_2__schema_john.sql work-sql/
cp sql/V1_0__base.sql sql/V1_1__schema_alise.sql work-clash/
cp sql/V1_2__schema_john_clash.sql work-clash/

# ---- the declarative half ------------------------------------------------
say "$SGE -c sge.cfg --source_dir=./work-yaml migrate         # run 1"
"$SGE" -c sge.cfg --source_dir=./work-yaml migrate
say "the columns"; cols
say "the history"; hist
echo
echo "One file, one apply, one history row, two tables, and both developers'"
echo "columns. Nothing merged the declarations: whatever version control the"
echo "team already has merged the text, and the merged text is the input."

say "$SGE -c sge.cfg --source_dir=./work-yaml migrate         # run 4, early"
"$SGE" -c sge.cfg --source_dir=./work-yaml migrate
echo
echo "Nothing to do, and the file was read and compared again anyway."

# ---- the imperative half -------------------------------------------------
# A different schema, so the two halves cannot be confused. Change the name
# in the three scripts, or run this half against a second database.
echo
echo "The imperative half wants a database where test_schema does not exist."
echo "Drop it, or point sge.cfg at a second database, before continuing."
echo "Press Return when ready, or Ctrl-C to stop here."
read _

say "$SGE -c sge.cfg --source_dir=./work-sql migrate          # run 2"
"$SGE" -c sge.cfg --source_dir=./work-sql migrate
say "the columns"; cols
say "the history"; hist
echo
echo "Three files, three history rows, three versions. The same two columns."
echo "Note the versions: 1.0, 1.1, 1.2. Two V scripts at the SAME version"
echo "share one history key, which is what the repository's own pair does -"
echo "see the README. These do not."

# ---- the clash, the imperative way ---------------------------------------
echo
echo "Now the clash. Drop test_schema again, or use a third database."
echo "Press Return when ready."
read _

say "$SGE -c sge.cfg --source_dir=./work-clash migrate        # run 3"
if "$SGE" -c sge.cfg --source_dir=./work-clash migrate; then
	echo
	echo "It succeeded, which would mean the second add column did not clash."
	echo "Read the columns: if name is there once, read which type it has and"
	echo "which script was recorded. That is a finding, not a pass."
else
	echo
	echo "Refused on V1_2, which is the argument: no text conflict, no review"
	echo "signal, and the first notice is a failed deployment. Read the"
	echo "history - V1_0 and V1_1 are recorded ok, so this database now holds"
	echo "half of the change, and the next migration will try V1_2 again."
fi
say "the columns"; cols
say "the history"; hist

rm -rf work-yaml work-sql work-clash

echo
echo "Clean up: psql -c 'drop schema test_schema cascade', and delete the"
echo "sge_history rows for these files if the same versions are to run again."
