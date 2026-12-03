#!/bin/sh
# 07-null-spellings - the four spellings round-tripped, and the two column types
# the round trip stops on.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL. No output of
# this script appears in this directory. What a real snapshot writes for eleven
# PostgreSQL types IS asserted, by sge/tests/integration-test6.rs on every CI
# run, and the README quotes that assertion rather than anything from here.
#
# Requires: psql, the sge binary, a database you may create the schema nul in,
# and the four connection lines of sge.cfg. No cluster, no container runtime.
#
# Five steps:
#
#   1  load D1__spellings.csv            the four spellings, one nullable text
#                                        column, one NOT NULL, one int
#   2  read the table with "is null"     the NULL told from the word
#   3  snapshot and diff                 which spellings survive a round trip
#   4  extra.sql, snapshot, diff again   the value no CSV can express
#   5  load D1__stamps.csv               a date and a timestamptz, as the
#                                        tested extract writes them
#
# The two schema files are migrated from two work directories, because step 5 is
# expected to fail and a failed pass rolls back everything in its transaction.
set -eu

SGE="${SGE:-sge}"
WORK="${WORK:-./work}"
OUT="${OUT:-./out}"

say() { echo; echo "\$ $*"; }

# A data file whose checksum matches the one the history holds is skipped
# unopened (etl.unchanged), and the skip is decided before the file is read. So
# every step that expects a load clears the D rows first. Without this, steps 4
# and 5 are no-ops and the whole directory reads as a bug in the spellings.
forget_files() { psql -q -c "delete from sge_history where source_type = 'D'"; }

rm -rf "$WORK" "$OUT"
mkdir -p "$WORK/spellings" "$WORK/stamps" "$OUT"
cp S1_0__spellings.yaml D1__spellings.csv "$WORK/spellings/"
cp S1_0__stamps.yaml D1__stamps.csv "$WORK/stamps/"

# -- 1. the four spellings in ------------------------------------------------
say "$SGE -c sge.cfg --source_dir=$WORK/spellings --createdb=yes migrate"
"$SGE" -c sge.cfg --source_dir="$WORK/spellings" --createdb=yes migrate

# -- 2. what the table holds -------------------------------------------------
# Three columns, three branches. t_null is nullable text, so unesc_null decides
# and all four spellings mean something different. t_notnull is text that cannot
# be null, so nothing is unescaped and the word NULL is the word. n is a
# nullable int, so an empty field is a SQL NULL and anything else goes in bare.
say "psql -c 'select ... from nul.spellings'"
psql -c "select id, t_null, t_null is null as t_null_is_sql_null,
                length(t_null) as t_null_len,
                t_notnull, length(t_notnull) as t_notnull_len,
                n, n is null as n_is_sql_null
           from nul.spellings order by id"

# -- 3. the round trip -------------------------------------------------------
# The result's own column names become the CSV header, and the file is written
# as D<n>__<schema>_<table>.csv under --snapshot_to. --snapshot_version fixes
# the number so the name is predictable.
say "$SGE -c sge.cfg --source_dir=$WORK/spellings --snapshot_data=nul.spellings --snapshot_version=9 --snapshot_to=$OUT snapshot"
"$SGE" -c sge.cfg --source_dir="$WORK/spellings" --snapshot_data=nul.spellings \
	--snapshot_version=9 --snapshot_to="$OUT" snapshot

say "cat $OUT/D9__nul_spellings.csv"
cat "$OUT/D9__nul_spellings.csv"

say "diff D1__spellings.csv $OUT/D9__nul_spellings.csv"
# Expected: one line, and it is the int column. Rows 1, 3 and 4 should come back
# as themselves in both text columns - that is the four spellings working. Row
# 2's n field is the word NULL on the way in and an empty field on the way out,
# because outside a text column there is no spelling to preserve: the word is
# the bare null literal and the empty field is a SQL NULL, and afterwards
# nothing can tell which was written.
diff D1__spellings.csv "$OUT/D9__nul_spellings.csv" || true

# -- 4. the value no CSV can express ----------------------------------------
say "psql -f extra.sql"
psql -f extra.sql

say "$SGE ... --snapshot_version=10 snapshot                 # the same table again"
"$SGE" -c sge.cfg --source_dir="$WORK/spellings" --snapshot_data=nul.spellings \
	--snapshot_version=10 --snapshot_to="$OUT" snapshot

say "cat $OUT/D10__nul_spellings.csv"
cat "$OUT/D10__nul_spellings.csv"

# Load that snapshot back over the declaration's own data file and migrate
# again. The extract has no rung above \NULL, so the six-character value came
# out unchanged; the load has one below it, so it goes back in five characters
# long.
say "cp $OUT/D10__nul_spellings.csv $WORK/spellings/D1__spellings.csv   # and again"
cp "$OUT/D10__nul_spellings.csv" "$WORK/spellings/D1__spellings.csv"
forget_files

say "$SGE -c sge.cfg --source_dir=$WORK/spellings --etl=force --snapshot_data=nul.spellings migrate"
# force, not apply: the rows are already there by key, so apply would insert
# nothing and the lengths would not move. ex/p2/07-five-rules/ is why the
# schema-qualified name is required for force to take effect at all.
"$SGE" -c sge.cfg --source_dir="$WORK/spellings" --etl=force \
	--snapshot_data=nul.spellings migrate

say "psql -c 'the lengths, after'"
psql -c "select id, t_null, length(t_null) as t_null_len,
                t_notnull, length(t_notnull) as t_notnull_len
           from nul.spellings order by id"

echo
echo "Expected: on the row extra.sql inserted, t_null is now five characters"
echo "and t_notnull is still six - the same six characters in both columns on"
echo "the way out, and only the nullable one goes through unesc_null on the way"
echo "back in. Everything else unchanged."

# -- 5. a date and a timestamptz --------------------------------------------
# D1__stamps.csv is the tested extract's own output for these four types. Fed
# back through the load path, each value is appended with no quotes, because the
# quoting test is a substring match for text or char on the declared type.
forget_files

say "$SGE ... --dry_run=yes --dry_run_to=./stamps.out.sql migrate     # the statement only"
"$SGE" -c sge.cfg --source_dir="$WORK/stamps" --dry_run=yes \
	--dry_run_to=./stamps.out.sql migrate || true

say "cat stamps.out.sql"
cat stamps.out.sql || true

echo
echo "Read the VALUES list. Four fields the extract wrote carefully, appended"
echo "bare. That file is the finding; what follows is only its consequence."

say "$SGE -c sge.cfg --source_dir=$WORK/stamps migrate                # for real"
"$SGE" -c sge.cfg --source_dir="$WORK/stamps" migrate || true

echo
echo "Expected: a failure carrying PostgreSQL's own message and SQLSTATE -"
echo "2026-10-20 unquoted is subtraction, not a date, and"
echo "2026-10-20 12:30:05 UTC unquoted does not parse at all. A success here"
echo "would mean the quoting decision has changed since this was written, and"
echo "the chapter's account of it needs rewriting rather than correcting."
echo
echo "Clean up: psql -c 'drop schema nul cascade'; rm -rf $WORK $OUT stamps.out.sql"
