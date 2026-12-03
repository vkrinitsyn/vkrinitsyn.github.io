#!/bin/sh
# 08-what-a-snapshot-keeps - build one table carrying everything, snapshot it,
# and set the snapshot beside the declaration and beside a pg_dump of the same
# database.
#
# The method is the project's own. Every one of sge's sixteen example
# directories runs `sge snapshot` into *.out.yaml and `diff -B`s it against a
# committed fixture, and seven of them run `pg_dump -s` through the same grep
# filter and diff that too. The filter below is copied from
# sge/examples/sql-and-yaml/test.sh, so that the two dumps here are comparable
# with the ones CI compares.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL, no pg_dump
# and no sge binary, so no output is shown for this script anywhere in this
# directory. What IS shown in README.md are two committed fixtures of
# sge/examples/sql-and-yaml/ - the YAML snapshot and the pg_dump of one
# database, in one CI run - because they make the same point with evidence.
#
# Requires: the sge binary (2.6.0 or later, or the index lines will be
# missing and half of this reads as a bug), pg_dump of the server's major or
# newer, a database you may create the schema keeps in and a loginless role
# in, and the connection lines of sge.cfg. No cluster, no container runtime.
set -eu

SGE="${SGE:-sge}"
OUT=./out
FILTER='\-\-|SET|COMMENT ON|pg_catalog.set_config|^\\(un)?restrict '

rm -rf "$OUT"
mkdir -p "$OUT"

say() { echo; echo "\$ $*"; }

# ---- build it -----------------------------------------------------------
say "$SGE -c sge.cfg --source_dir=./src migrate"
"$SGE" -c sge.cfg --source_dir=./src migrate

# ---- the snapshot -------------------------------------------------------
say "$SGE -c sge.cfg --snapshot_to=$OUT/keeps.yaml snapshot"
"$SGE" -c sge.cfg --snapshot_to="$OUT/keeps.yaml" snapshot

# ---- the whole schema, for the other side of the asymmetry --------------
say "pg_dump -s | grep -Ev ... > $OUT/keeps.sql"
pg_dump -s "$(grep '^db_name=' sge.cfg | cut -d= -f2)" \
    | grep -Ev "$FILTER" > "$OUT/keeps.sql"

# ---- what the declaration said, and what came back ----------------------
echo
echo "The three questions this directory asks, as three greps."
echo

say "grep -c tableName $OUT/keeps.yaml   # how many relations came back"
grep -c "tableName" "$OUT/keeps.yaml"
echo "   Expect the two declared tables, the view, the materialised view,"
echo "   the partitioned table, its partition, and sge_history. A view and"
echo "   a materialised view are tables here; nothing says they are not."

say "grep -n 'triggers\\|grant\\|CHECK\\|SEQUENCE\\|CREATE FUNCTION' $OUT/keeps.yaml"
grep -n "triggers\|grant\|CHECK\|SEQUENCE\|CREATE FUNCTION" "$OUT/keeps.yaml" \
    || echo "   nothing - which is the finding"
echo "   The declaration carries a trigger and a GRANT, V1_1__beyond.sql"
echo "   adds a CHECK, a sequence and a function, and none of the five is"
echo "   in the snapshot. All five ARE in the dump:"

say "grep -c 'CREATE TRIGGER\\|^GRANT\\|CHECK\\|CREATE SEQUENCE\\|CREATE FUNCTION' $OUT/keeps.sql"
grep -c "CREATE TRIGGER\|^GRANT\|CHECK\|CREATE SEQUENCE\|CREATE FUNCTION" \
    "$OUT/keeps.sql"

say "grep -n -A3 'name: region' $OUT/keeps.yaml    # one index of three"
grep -n -A3 "name: region" "$OUT/keeps.yaml"
echo "   Expect everything_region_uq and nothing else: region is in three"
echo "   indexes and a column carries one. everything_region_ix came out of"
echo "   the declaration beside this file and is not in its own dump."

# ---- and the round trip, as a diff --------------------------------------
# Not a pass-or-fail comparison: the snapshot is sorted, carries the history
# table, spells defaults as the database does and has a mark on its first
# line, so it will never equal the hand-written declaration. Read the diff.
say "diff -u src/S1_1__keeps.yaml $OUT/keeps.yaml | head -80"
diff -u src/S1_1__keeps.yaml "$OUT/keeps.yaml" | head -80 || true

echo
echo "Clean up: psql -c 'drop schema keeps cascade', drop role keeps_reader,"
echo "drop function set_touched_at(), and rm -rf $OUT"
