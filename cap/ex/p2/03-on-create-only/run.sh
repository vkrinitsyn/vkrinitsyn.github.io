#!/bin/sh
# 03-on-create-only - four declarations changed on objects that exist, and the
# fifth on its own.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here
# guesses a host - and put the sge binary on PATH. Use a database nobody minds
# it creating a schema called `app` in.
#
# Every command is printed before it runs. The only thing written outside the
# database is the staging directory ./one, which is removed at the end. The two
# catalog read-outs are kept as before.out.txt and after.out.txt so that the
# comparison is a diff rather than a squint.
set -eu

SGE="${SGE:-sge}"

stage() { rm -rf ./one; mkdir ./one; cp "$1" "./one/S1__customers.yaml"; }

echo
echo "== 1. before.yaml: the objects created, every key honoured"
stage before.yaml
echo "\$ $SGE -c sge.cfg --source_dir=./one plan"
"$SGE" -c sge.cfg --source_dir=./one plan
echo "\$ $SGE -c sge.cfg --source_dir=./one migrate"
"$SGE" -c sge.cfg --source_dir=./one migrate
psql -f read_back.sql | tee before.out.txt

echo
echo "== 2. after.yaml: four declarations changed, one column added"
stage after.yaml
echo "\$ $SGE -c sge.cfg --source_dir=./one plan"
# read this plan before the migrate: it is the shortest statement of the
# finding. One column added, one table comment, and nothing for the four
# changed lines.
"$SGE" -c sge.cfg --source_dir=./one plan
echo "\$ $SGE -c sge.cfg --source_dir=./one migrate"
"$SGE" -c sge.cfg --source_dir=./one migrate
psql -f read_back.sql | tee after.out.txt

echo
echo "== 3. what changed in the catalog between the two"
echo "\$ diff before.out.txt after.out.txt"
diff before.out.txt after.out.txt || true

echo
echo "== 4. pk.yaml, on its own: the composite key on an existing table"
stage pk.yaml
echo "\$ $SGE -c sge.cfg --source_dir=./one plan"
"$SGE" -c sge.cfg --source_dir=./one plan \
	|| echo "   (a non-zero exit here is the finding, not a failure)"
echo
echo "   There is no flag to pass here that would let it through. The option"
echo "   that governs it, with_index_drop, is not an sge option: standalone,"
echo "   the tool runs with schema_guard's defaults. The two ways to reach it"
echo "   are the cluster's own C sg_migration row, read with --yt_cluster,"
echo "   and the library, where it is a MigrationOptions value:"
echo
echo "     MigrationOptions::new().with_index_drop(true)"
echo "     migrate_opt(yaml, &url, &opt)"
echo
echo "   Either is a deliberate act and neither is a line in a config file,"
echo "   which is the design the code comments on migration_options states."

rm -rf ./one
