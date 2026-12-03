#!/bin/sh
# 04-clean-load - the one generated statement that deletes rows, and the flag
# that narrows which tables it is generated for.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL. No output of
# this script appears in this directory. What the key list and the plan's counts
# look like is asserted by two tests that do run in CI, and the README cites
# them; this script is the version that shows the statement itself.
#
# Requires: psql and the sge binary, a database you may create a schema in, and
# the four connection lines of sge.cfg. No cluster, no container runtime.
#
# Four runs, and the difference between them is two flags:
#
#   1  --etl=skip                      the schema, no data file read at all
#   2  --etl=clean, dry run            the DELETE for BOTH tables
#   3  --etl=clean --snapshot_data=app.items, dry run   the DELETE for one
#   4  --etl=clean --snapshot_data=app.items, for real  one table cleaned
#
# Run 1 is --etl=skip and not a plain migrate for a reason worth knowing before
# reading any of this: sge skips a data file whose checksum matches the one its
# history holds. A first run that LOADED the files would record them, and every
# run after it on the same files would say etl.unchanged and do nothing - the
# clean included. That is a fourth brake on the clean rule, and unlike the three
# the chapter lists it is not the operator's.
#
# Runs 2 and 3 write the statements they would have run to a file rather than
# among the log lines, which is what makes them comparable: diff the two files
# and the narrowing is a change in the generated SQL rather than a claim about
# it.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }
counts() {
	psql -c "select 'items' as t, count(*) from app.items
	          union all select 'other', count(*) from app.other"
}

rm -f clean-both.out.sql clean-items.out.sql

# -- 1. the schema alone -----------------------------------------------------
say "$SGE -c sge.cfg --etl=skip migrate            # the schema, no data files"
"$SGE" -c sge.cfg --etl=skip migrate

say "psql -f extra.sql                             # the rows the files do not hold"
psql -f extra.sql

# -- 2. clean, every table ---------------------------------------------------
# A dry run does not skip the clean branch: the statement is built and handed to
# execute(), which stores it instead of running it (sge/src/dbm_etl.rs). The
# file below therefore holds the upserts and then the DELETE, in that order -
# the key list is built row by row as the CSV is read, so the DELETE can only be
# written once the file has been read to the end.
say "$SGE -c sge.cfg --etl=clean --dry_run=yes --dry_run_to=./clean-both.out.sql migrate"
"$SGE" -c sge.cfg --etl=clean --dry_run=yes --dry_run_to=./clean-both.out.sql migrate

say "grep -n 'DELETE FROM' clean-both.out.sql"
grep -n 'DELETE FROM' clean-both.out.sql

say "the counts, which a dry run must not have moved"
counts

# -- 3. clean, narrowed to one table -----------------------------------------
# --snapshot_data names the tables the rule applies to; every other table in the
# same run falls back to apply. The log says which is which, in the two messages
# etl.rule_set and etl.rule_not_set.
say "$SGE -c sge.cfg --etl=clean --snapshot_data=app.items --dry_run=yes --dry_run_to=./clean-items.out.sql migrate"
"$SGE" -c sge.cfg --etl=clean --snapshot_data=app.items --dry_run=yes \
	--dry_run_to=./clean-items.out.sql migrate

say "grep -n 'DELETE FROM' clean-items.out.sql"
grep -n 'DELETE FROM' clean-items.out.sql

say "diff clean-both.out.sql clean-items.out.sql   # the narrowing, as SQL"
diff clean-both.out.sql clean-items.out.sql || true

# -- 4. the same, applied ----------------------------------------------------
say "$SGE -c sge.cfg --etl=clean --snapshot_data=app.items migrate"
"$SGE" -c sge.cfg --etl=clean --snapshot_data=app.items migrate

say "the counts, after"
counts

say "what sge recorded, by data file"
psql -c "select source, version, source_type, ok, times from sge_history
           where source_type = 'D' order by id"

echo
echo "Expected: items at the two rows its file holds, other at three - its own"
echo "file's one row inserted under apply, its two extra rows untouched. One"
echo "flag, one table, and the rows outside that file are gone."
echo
echo "Clean up: psql -c 'drop schema app cascade'"
