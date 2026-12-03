#!/bin/sh
# 03-history-table - prepare against an empty database, and the snapshot that
# reads the history table back as an ordinary declared table.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here
# guesses a host - and put the sge binary on PATH. Use an empty database, or
# at least one with no schema called `sge` in it.
#
# Every command is printed before it runs. The only file written outside the
# database is snapshot.out.yaml beside this script.
set -eu

SGE="${SGE:-sge}"

echo
echo "== 1. the version, so that what follows is attributable"
echo "\$ $SGE -V"
"$SGE" -V

echo
echo "== 2. prepare: the history table, and nothing else"
echo "   sge.cfg names it sql_history and puts it in a schema called sge, so"
echo "   that nothing here depends on the default name."
echo "\$ $SGE -c sge.cfg prepare"
"$SGE" -c sge.cfg prepare

echo
echo "== 3. the table, read as a table"
psql -f read_back.sql

echo
echo "== 4. the snapshot: the same table written back out as a declaration"
echo "\$ $SGE -c sge.cfg --snapshot_to=./snapshot.out.yaml snapshot"
"$SGE" -c sge.cfg --snapshot_to=./snapshot.out.yaml snapshot

echo
echo "== 5. the round trip, side by side"
echo "   hl_table.yaml is the declaration compiled into the binary;"
echo "   snapshot.out.yaml is what the database says after it was deployed."
echo "   They are not expected to match byte for byte - the snapshot resolves"
echo "   types to the catalog's names and the table carries the configured"
echo "   name - so read them rather than diffing them."
echo "\$ diff hl_table.yaml snapshot.out.yaml"
diff hl_table.yaml snapshot.out.yaml || true

echo
echo "== 6. what prepare did not do"
echo "\$ psql -c '\\dt *.*'    # no user table, no source_dir was read"
psql -c '\dt *.*'
