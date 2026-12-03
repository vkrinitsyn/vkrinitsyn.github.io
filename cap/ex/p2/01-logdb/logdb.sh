#!/bin/sh
# The history in a database of its own: the copy the product's example
# demonstrates, the primary mode beside it, and the target column per row.
#
# NOT RUN for the book: this needs the sge binary, psql and a PostgreSQL to
# connect to, and the authoring machine has none of the three.
#
# Fill in copy.cfg and primary.cfg first - both name a log database called
# `sge` and neither names a host. The psql calls take libpq's own environment,
# so export PGHOST, PGUSER and PGPASSWORD too.
set -eu

SGE=${SGE:-sge}
TARGET_DB=${TARGET_DB:-postgres}
LOG_DB=${LOG_DB:-sge}

say() { printf '\n== %s\n' "$1"; }
run() { printf '+ %s\n' "$*"; "$@"; }

say "1. migrate with the log database as a COPY (the default)"
run "$SGE" -c copy.cfg migrate

say "2. the external copy"
run psql -f export.sql "$LOG_DB"

say "3. the local history table, which still exists in copy mode"
run psql -f export.sql "$TARGET_DB"

say "4. the two, compared - the example's own assertion"
# The product's example runs exactly this and expects no difference but the
# connection line psql prints. Its own wording for a match is "Exact match".
# Written beside this script and removed again: nothing here writes outside
# its own directory.
psql -f export.sql "$LOG_DB" > ext.out
psql -f export.sql "$TARGET_DB" > local.out
if diff -I connected ext.out local.out; then
	echo "Exact match"
fi
rm -f ext.out local.out

say "5. the same schema against a SECOND target, into the same log database"
# One out-of-band tool against many service databases: the rows of both targets
# land in one history, told apart by the target column alone. Point this at a
# second database of your own.
printf 'set SECOND_DB and re-run step 5 by hand; it is not guessed at here.\n'
if [ -n "${SECOND_DB:-}" ]; then
	run "$SGE" -c copy.cfg --db_name="$SECOND_DB" migrate
	run psql -f export.sql "$LOG_DB"
fi

say "6. the primary mode: no history table on the target at all"
# Run this against a DIFFERENT target database, or against one whose sge schema
# has been dropped: with logdb=primary the table is not created on the target,
# so a target that already has one is not the case being shown.
printf 'set PRIMARY_DB to a fresh target database to run step 6.\n'
if [ -n "${PRIMARY_DB:-}" ]; then
	run "$SGE" -c primary.cfg --db_name="$PRIMARY_DB" migrate
	run psql -f export.sql "$LOG_DB"
	printf '+ and the target itself, which should have no sge schema:\n'
	run psql -c '\dn' "$PRIMARY_DB"
fi
