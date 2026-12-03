#!/bin/sh
# 05-one-directory - one directory with four prefixes in it, and then the same
# directory with the first prefix taken out.
#
# Half 1 is the product's own example and runs in its CI (e2e/run.sh step E1).
# Half 2 is this book's addition and is asserted nowhere.
#
# NEITHER HALF WAS RUN FOR THE BOOK: the authoring machine has no PostgreSQL and
# no container runtime. No output of this script appears in this directory, and
# no transcript of the shipped example is reprinted either.
#
# Requires: half 1, a checkout of sge and a container runtime, and nothing else
# - the example's test.sh starts its own PostgreSQL 14 and tears it down. Half 2
# needs psql, the sge binary, a database you may create a schema called
# test_schema in, and the four connection lines of sge.cfg.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }

# ---------------------------------------------------------------- half 1
# The mixed directory end to end: P, S, V, R, a second S and V, then after.sql.
# test.sh migrates, snapshots to YAML, diffs that against test_result.yaml,
# dumps the schema with pg_dump and diffs that against test_result.sql. Both
# diffs are the assertion; a silent run is a pass.
if [ -n "${SGE_SRC:-}" ]; then
	say "cd \"$SGE_SRC\" && ./test.sh sql-and-yaml"
	( cd "$SGE_SRC" && ./test.sh sql-and-yaml )

	# With psql as a second argument the container stays up afterwards, which is
	# when the history and the two .out files are worth reading.
	echo
	echo "To keep the database afterwards:  ./test.sh sql-and-yaml psql"
	echo "Then:  select source_type, version, source, ok from public.sge_history"
	echo "       order by id;"
else
	echo "SGE_SRC unset: skipping half 1. Set it to a checkout of sge."
fi

# ---------------------------------------------------------------- half 2
# The licence, shown by removing it. no-p/S1_0__schema.yaml is a byte copy of
# the shipped S file - the same declaration, naming set_updated_at() in its
# trigger and uuid_generate_v4() as a default - with no P file beside it.
#
# Expect a failure. What the message says is not printed here, because nothing
# here has run it: read it, and read it against the P file the shipped
# directory has and this one does not.
#
# The database must not already carry set_updated_at() or the uuid-ossp
# extension from an earlier run of half 1, or there is nothing to demonstrate.
say "$SGE -c sge.cfg --source_dir=./no-p migrate         # expected to FAIL"
if "$SGE" -c sge.cfg --source_dir=./no-p migrate; then
	echo
	echo "It succeeded. Before concluding anything, check whether the function"
	echo "and the extension were already in this database - from half 1, or"
	echo "from a previous run of this one. The licence is about what the P file"
	echo "creates, not about which directory it sits in."
else
	echo
	echo "Refused, which is the finding: the S file is not self-contained."
	echo "Read whether the trigger or the default was named first, and whether"
	echo "the table was left behind - it should not be. One S file is one"
	echo "transaction by default (--schema_transaction=file)."
fi

say "the history, if the run got far enough to write one"
psql -c "select source_type, version, source, ok, msg from sge_history
          order by id" || true

echo
echo "Clean up: psql -c 'drop schema test_schema cascade', and delete the"
echo "sge_history rows for these files if the same versions are to run again."
