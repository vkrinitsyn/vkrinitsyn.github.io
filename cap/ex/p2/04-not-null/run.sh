#!/bin/sh
# 04-not-null - the unguarded drop, and the direction that generates nothing.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL. Nothing in this
# directory is a transcript. The behaviour itself is asserted by a test that
# does run - schema_guard/tests/plan.rs, each_table_comes_with_its_changes - and
# the README cites it; this script is the version an engineer can watch.
#
# Requires: psql and the sge binary, a database you may create two tables in,
# and the four connection lines of sge.cfg. No cluster, no container runtime, no
# options: the defaults are in force the whole way through, which is the point.
#
# Every command is printed before it runs.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }

nn() {  # the one fact the whole example turns on
	psql -tAc "select column_name, data_type, character_maximum_length, is_nullable
	             from information_schema.columns
	            where table_schema = 'public' and table_name = 't'
	            order by ordinal_position"
}

say "psql -f baseline.sql"
psql -f baseline.sql

say "the column, before"
nn

# A dry run first, because this is the statement the chapter says a dry run is
# the cheapest place to meet. --dry_run writes the SQL it would run and touches
# nothing; the ALTER should be in it.
say "$SGE -c sge.cfg --target=1 --dry_run=yes migrate"
"$SGE" -c sge.cfg --target=1 --dry_run=yes migrate

say "the column, after the dry run - must be unchanged"
nn

say "$SGE -c sge.cfg --target=1 migrate        # the real one"
"$SGE" -c sge.cfg --target=1 migrate

say "the column, after"
nn

# What the drop permits, which is the thing that is actually at stake. With the
# constraint gone this succeeds; with it in place it is an error.
say "psql -c 'update public.t set name = null where id = 1'"
psql -c 'update public.t set name = null where id = 1'

say "psql -c 'select id, name is null as name_is_null from public.t'"
psql -c 'select id, name is null as name_is_null from public.t'

# And the other direction. S2_0__nn.yaml declares the same column with
# nullable: false. No SET NOT NULL exists in the engine, so the expectation is
# a migration with nothing to do and a column that is still nullable.
say "$SGE -c sge.cfg --target=2 --dry_run=yes migrate"
"$SGE" -c sge.cfg --target=2 --dry_run=yes migrate

say "$SGE -c sge.cfg --target=2 migrate"
"$SGE" -c sge.cfg --target=2 migrate

say "the column, after asking for NOT NULL back"
nn

echo
echo "Expected: YES in the last reading. The row with a null name is still"
echo "there, and the declaration that asked for the constraint generated no"
echo "statement to put it back."
echo
echo "Clean up: psql -c 'drop table public.t, public.same'"
