#!/bin/sh
# 07-five-rules - the article's three layouts against the five values of
# --etl, with and without --snapshot_data, on a real database.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL. No output of
# this script appears in this directory, and nothing in the README is presented
# as having come from it. What IS in the README is the output of rules.py,
# which is the same decision ported and run with no database at all - and
# rules.py is a model, so this script is how the model gets checked.
#
# Requires: psql and the sge binary, a database you may create the schema
# `dict` in, and the four connection lines of sge.cfg. No cluster, no
# container runtime.
#
# Thirty cells: three layouts, five rules, two invocations each. Each cell is
# one migrate into a freshly recreated schema, so no cell can be read as the
# leftovers of the one before it. That matters more here than anywhere else in
# this chapter, because sge skips a data file whose checksum matches the one
# its history holds (etl.unchanged, sge/src/dbm_etl.rs): without the reset,
# cells 2 to 30 would all be no-ops and the grid would look like a bug in the
# rules.
#
# The three layouts are the article's, cap/p4old/07-etl-extract-transform-load.md
# section 5, and they differ only in where the files sit. The YAML is the same
# bytes in all three.
#
#   w/one    S1_0__dict.yaml, table_a.csv, table_b.csv   all together
#   w/two    src/S1_0__dict.yaml, table_a.csv, table_b.csv
#   w/three  S1_0__dict.yaml, csv/table_a.csv, table_b.csv
#
# A fourth invocation is run after the grid, and it is not in the article:
# --snapshot_data with the schema-qualified name. EtlComposer::new ANDs
# deploy_all's decision with tables.get("schema.table"), so a bare table_a
# gets the log line and the apply behaviour, while dict.table_a gets the rule.
set -eu

SGE="${SGE:-sge}"
W="${W:-./work}"
say() { echo; echo "\$ $*"; }

# -- the three layouts, built from the files in this directory ---------------
rm -rf "$W"
mkdir -p "$W/one" "$W/two/src" "$W/three/csv"
cp S1_0__dict.yaml table_a.csv table_b.csv "$W/one/"
cp S1_0__dict.yaml "$W/two/src/"
cp table_a.csv table_b.csv "$W/two/"
cp S1_0__dict.yaml table_b.csv "$W/three/"
cp table_a.csv "$W/three/csv/"

reset() {
	psql -q -c 'drop schema if exists dict cascade' \
	        -c "delete from sge_history where source_type = 'D'"
}

counts() {
	psql -At -c "select 'table_a=' || count(*) from dict.table_a" 2>/dev/null \
		|| echo "table_a: no such table"
	psql -At -c "select 'table_b=' || count(*) from dict.table_b" 2>/dev/null \
		|| echo "table_b: no such table"
}

# cell <layout> <label> <extra flags...>
# One migrate, its exit status kept rather than fatal - half the grid is
# supposed to fail - then the row counts and the D rows sge recorded.
cell() {
	layout="$1"; label="$2"; shift 2
	echo
	echo "--------------------------------------------------------------"
	echo "$layout | $label"
	reset
	say "$SGE -c sge.cfg $* migrate"
	if (cd "$W/$layout" && "$SGE" -c "$OLDPWD/sge.cfg" "$@" migrate) \
		> "$W/$layout-$label.log" 2>&1
	then echo "migrate: ok"
	else echo "migrate: FAILED, exit $? - the last three lines:"
	     tail -3 "$W/$layout-$label.log"
	fi
	grep -E 'SGE-E4|etl\.|ETL:' "$W/$layout-$label.log" | head -8 || true
	counts
}

# -- the grid ----------------------------------------------------------------
# Layout one: everything in one directory, so no path flag is needed at all.
for rule in clean force apply ignore skip; do
	cell one "etl=$rule"              --etl="$rule"
	cell one "etl=$rule+sd"           --etl="$rule" --snapshot_data=table_a
done

# Layout two: the YAML in src/, the CSVs where they were. The first column is
# the one that surprises people - the directory of the YAML file is never
# consulted, so --source_dir=src sends the loader to src/ for the CSVs too.
for rule in clean force apply ignore skip; do
	cell two "etl=$rule+sd"  --source_dir=src --etl="$rule" --snapshot_data=table_a
	cell two "etl=$rule+to"  --source_dir=src --etl="$rule" --snapshot_to=.
done

# Layout three: one CSV moved. --snapshot_to=data names a directory that is not
# there, which is the branch no document mentions: not a directory, no slash in
# the name, so the data directory is ./ and the name `data` is simply dropped.
for rule in clean force apply ignore skip; do
	cell three "etl=$rule+data" --etl="$rule" --snapshot_to=data
	cell three "etl=$rule+csv"  --etl="$rule" --snapshot_to=csv \
		--snapshot_data=table_a
done

# -- the gate, which is not in the article's grid ----------------------------
# Three spellings of one table's name under one rule. The log line in the
# middle run says the rule is set; the generated SQL in the middle run is an
# apply. Read the dry run's SQL, not the log.
for sd in "" "--snapshot_data=table_a" "--snapshot_data=dict.table_a"; do
	cell one "clean-gate" --etl=clean --dry_run=yes \
		--dry_run_to="$OLDPWD/$W/gate.out.sql" ${sd:+$sd}
	say "grep -c 'DELETE FROM' $W/gate.out.sql    # [$sd]"
	grep -c 'DELETE FROM' "$W/gate.out.sql" || echo 0
done

echo
echo "Clean up: psql -c 'drop schema dict cascade' and rm -rf $W"
