#!/bin/sh
# 08-snapshot-data-round-trip - a snapshot with its data into a directory that
# is not ./, then a fresh database migrated from the pair of files that came
# out. THIS IS EXPECTED TO FAIL, at the last step, with SGE-E412.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL and no sge
# binary, so no output is shown anywhere in this directory for this script.
# paths.py beside it is the model of the three decisions involved and its
# output IS this directory's own, printed in README.md.
#
# Requires: the sge binary (2.4.0 or later for the source: line; the bug this
# walks into is older than that and is in 2.6.0 too), two databases you may
# create the schema app in - stage1 and stage2 below - and the connection
# lines of stage1.cfg and stage2.cfg. No psql, no cluster, no container
# runtime.
#
# What to read afterwards is in README.md under "What to look for when it is
# run". The one line that matters is the last error: the directory appears in
# it twice.
set -eu

SGE="${SGE:-sge}"
OUT=./out

rm -rf "$OUT"
mkdir -p "$OUT"

say() { echo; echo "\$ $*"; }

# ---- stage 1: a database built from src/, with rows in it ----------------
say "$SGE -c stage1.cfg --source_dir=./src migrate"
"$SGE" -c stage1.cfg --source_dir=./src migrate

# ---- stage 2: snapshot the schema AND the rows, into out/ ---------------
# --snapshot_to names a directory, so sge names the schema file itself:
# D<next>__<database>.yaml. --snapshot_data names the two tables, and each
# gets D<next>__<schema>_<table>.csv beside it in the same directory.
say "$SGE -c stage1.cfg --snapshot_to=$OUT/ --snapshot_data=app.customer,app.order_line snapshot"
"$SGE" -c stage1.cfg --snapshot_to="$OUT/" \
    --snapshot_data=app.customer,app.order_line snapshot

echo
echo "What came out:"
ls -1 "$OUT"
echo
echo "The data_file key each table got - read it, this is the finding:"
grep -n "data_file" "$OUT"/*.yaml || echo "   no data_file key at all"

# ---- stage 3: make that pair a declaration ------------------------------
# A schema file is read only if its name starts with S and parses as
# S<version>__<name> (sge/src/dbm_files.rs, load_dir), and the snapshot is
# called D<next>__<database>.yaml, so it has to be renamed before migrate
# sees it as a declaration at all. That is a naming rule, not the bug.
say "mv $OUT/D*.yaml $OUT/S1_1__from_snapshot.yaml"
mv "$OUT"/D*__*.yaml "$OUT/S1_1__from_snapshot.yaml"

# ---- stage 4: a fresh database from the pair. THIS FAILS ----------------
# Two spellings of the same thing, because which option sets the data
# directory is the first thing a reader will suspect. Both end the same way.
say "$SGE -c stage2.cfg --source_dir=$OUT migrate     # expected to fail"
"$SGE" -c stage2.cfg --source_dir="$OUT" migrate || echo "   ^ as expected"

say "$SGE -c stage2.cfg --source_dir=$OUT --snapshot_to=$OUT/ migrate   # also fails"
"$SGE" -c stage2.cfg --source_dir="$OUT" --snapshot_to="$OUT/" migrate \
    || echo "   ^ as expected"

# ---- stage 5: and the same pair with the contract's own spelling --------
# The article, the --etl help and the man page all say a data_file is a
# RELATIVE name resolved against the data directory. Rewrite the two keys
# that way and the same two files load.
say "sed -i 's|data_file: .*/|data_file: |' $OUT/S1_1__from_snapshot.yaml"
sed -i 's|data_file: .*/|data_file: |' "$OUT/S1_1__from_snapshot.yaml"
grep -n "data_file" "$OUT/S1_1__from_snapshot.yaml"

say "$SGE -c stage2.cfg --source_dir=$OUT migrate     # expected to succeed"
"$SGE" -c stage2.cfg --source_dir="$OUT" migrate

echo
echo "Stage 4 fails and stage 5 succeeds on the same two files: the only"
echo "difference is the directory in front of the CSV name. Compare the"
echo "paths in the two errors with Part 1 of paths.py."
echo
echo "Clean up: drop the schema app in both databases, and rm -rf $OUT"
