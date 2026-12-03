#!/bin/sh
# 07-data-file-or-etl - one key name, two spellings, and which of them a
# running sge accepts.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL. No output of
# this script appears in this directory. What the README states instead is what
# the parser reads, what the format definition declares and what a named CI
# test asserts - each with its path - and it marks the one claim this script
# would settle as derived.
#
# Requires: psql and the sge binary, a database you may create the schema `ref`
# in, and the four connection lines of sge.cfg. No cluster, no container
# runtime.
#
# Why a database at all, for a question about a YAML key: sge connects before
# it loads any schema file, so there is no offline way to put a declaration
# through the parser with the shipped binary. The no-database route is the
# library's own test, at the end of this file.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }

# -- 1. the shipped spelling -------------------------------------------------
# data_file: read from input["data_file"] (schema_guard/src/table.rs) and
# declared among the table's items (schema_guard/src/schema.yaml).
say "$SGE -c sge.cfg --source_dir=shipped migrate"
"$SGE" -c sge.cfg --source_dir=shipped migrate

say "psql -c 'select * from ref.tax_band order by id'"
psql -c 'select * from ref.tax_band order by id'

say "psql -c 'select * from ref.holiday order by id'"
psql -c 'select * from ref.holiday order by id'

say "what sge recorded for the two data files"
psql -c "select source, version, source_type, times, ok from sge_history
           where source_type = 'D' order by id"

# -- 2. the designed spelling ------------------------------------------------
# Expected: SG-E009, naming the undeclared key, before any statement runs -
# because the vendored validator refuses a table key schema.yaml does not
# declare, and `etl` is defined in that file as an orphan no table refers to.
#
# `|| true` because a refusal here is the result, not a script failure. Read
# the code in the message: SG-E009 is the schema validation error, and the line
# under it names the field.
psql -q -c 'drop schema if exists ref cascade' \
        -c "delete from sge_history where source_type = 'D'"

say "$SGE -c sge.cfg --source_dir=designed migrate   # expected: SG-E009"
"$SGE" -c sge.cfg --source_dir=designed migrate || true

say "psql -c '\\dt ref.*'                             # expected: no tables"
psql -c '\dt ref.*' || true

# -- 3. the question settled without a database ------------------------------
# From the schema_guard repository root. Neither needs PostgreSQL, and both run
# in CI under cargo test.
say "cargo test a_file_with_an_unknown_field_is_refused   # the validator"
echo "   asserts SG-E009 naming the undeclared key, and that a correct file"
echo "   passes - schema_guard/src/lib.rs"
say "cargo test test_schema                              # the live fixture"
echo "   asserts t.data_file == Some(\"data.cvs\") for"
echo "   schema_guard/tests/example.yaml - schema_guard/src/lib.rs"

# -- 4. and the four worked directories, as they ship ------------------------
# From the sge repository root. This is the command chapter 2.07 names as the
# one that would settle whether those four directories pass; what it misses is
# that CI already runs them, by another route - e2e/run.sh step E1, under
# .github/workflows/e2e.yml, on every push and daily.
say "./test-all.sh        # every examples/*/test.sh, needs a local PostgreSQL"
say "e2e/run.sh           # the same set in Docker, as CI runs it"

echo
echo "Clean up: psql -c 'drop schema ref cascade'"
