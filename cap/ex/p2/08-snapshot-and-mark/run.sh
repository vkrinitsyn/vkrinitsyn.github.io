#!/bin/sh
# 08-snapshot-and-mark - three migrations, five snapshots, and the first line
# of each.
#
# The source files under step1/, step2/ and step3/ are lifted verbatim from
# sge/src/dbm_rollout_test.rs, two_migrations_snapshotted_and_compared, which
# runs in sge's CI on a throwaway PostgreSQL the test starts itself. That test
# is where the marks quoted in README.md come from. THIS SCRIPT was not run
# for the book - the authoring machine has no PostgreSQL and no sge binary -
# and it prints no expected output, only what it runs.
#
# What it adds to the test is the command line: the test calls the library
# (snapshot_text), so it never asks for a snapshot file, a directory to put
# one in, or --snapshot_version. Snapshots 0, 2 and 4 below are the test's
# three; snapshots 3a and 3b are the two the test does not take.
#
# Requires: the sge binary at 2.6.0 or later (the mark is 2.6.0's), psql for
# nothing at all - this directory needs none - a database you may create a
# schema called app in, and the four connection lines of sge.cfg. No cluster,
# no container runtime.
set -eu

SGE="${SGE:-sge}"
SRC=./src
OUT=./out

say() { echo; echo "\$ $*"; }
first() { echo "   first line: $(head -1 "$1")"; }

rm -rf "$SRC" "$OUT"
mkdir -p "$SRC" "$OUT"

# ---- snapshot 0: no history at all --------------------------------------
# The database has no sge_history yet, so there is no version to read and no
# tag. The snapshot is written all the same.
say "$SGE -c sge.cfg --snapshot_to=$OUT/snap0.yaml snapshot"
"$SGE" -c sge.cfg --snapshot_to="$OUT/snap0.yaml" snapshot
first "$OUT/snap0.yaml"
echo "   Expect NO mark line: no history, no mark. The source: line is"
echo "   first instead, which a snapshot has carried since 2.4.0."

# ---- step 1 -------------------------------------------------------------
cp step1/* "$SRC"/
say "$SGE -c sge.cfg --source_dir=$SRC --script_tag=v1 migrate"
"$SGE" -c sge.cfg --source_dir="$SRC" --script_tag=v1 migrate

say "$SGE -c sge.cfg --snapshot_to=$OUT/snap1.yaml snapshot"
"$SGE" -c sge.cfg --snapshot_to="$OUT/snap1.yaml" snapshot
first "$OUT/snap1.yaml"

# ---- step 2: the compatible migration, and the R script changed ---------
cp step2/* "$SRC"/
say "$SGE -c sge.cfg --source_dir=$SRC --script_tag=v2 migrate"
"$SGE" -c sge.cfg --source_dir="$SRC" --script_tag=v2 migrate

say "$SGE -c sge.cfg --snapshot_to=$OUT/snap2.yaml snapshot"
"$SGE" -c sge.cfg --snapshot_to="$OUT/snap2.yaml" snapshot
first "$OUT/snap2.yaml"

# ---- step 3: the incompatible migration, the R script untouched ---------
cp step3/* "$SRC"/
say "$SGE -c sge.cfg --source_dir=$SRC --script_tag=v3 migrate"
"$SGE" -c sge.cfg --source_dir="$SRC" --script_tag=v3 migrate

# snapshot 3a: --snapshot_to is a DIRECTORY, so sge names the file itself
say "$SGE -c sge.cfg --snapshot_to=$OUT/ snapshot"
"$SGE" -c sge.cfg --snapshot_to="$OUT/" snapshot
echo "   Expect a new file named D<next>__<database>.yaml in $OUT - one above"
echo "   the highest D file already there. ls it:"
ls "$OUT"

# snapshot 3b: the same, with the number overridden
say "$SGE -c sge.cfg --snapshot_to=$OUT/ --snapshot_version=9.1 snapshot"
"$SGE" -c sge.cfg --snapshot_to="$OUT/" --snapshot_version=9.1 snapshot
echo "   Expect D9_1__<database>.yaml: the dot becomes an underscore."
ls "$OUT"

# ---- and the question the snapshot cannot answer ------------------------
say "$SGE -c sge.cfg info"
"$SGE" -c sge.cfg info
echo
echo "info answers from the history and the snapshot answers from the"
echo "catalog. Here they agree because nothing changed this database by"
echo "hand. Change something by hand and run both again: the version does"
echo "not move and the shape does."

echo
echo "Clean up: psql -c 'drop schema app cascade', and delete the"
echo "sge_history rows for these files to run the same versions again."
