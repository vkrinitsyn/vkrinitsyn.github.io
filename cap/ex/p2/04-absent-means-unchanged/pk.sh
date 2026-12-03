#!/bin/sh
# 04-absent-means-unchanged - the one assertion the primary-key defect never got.
#
# The product's own example (sge/examples/schemas) migrates to version 1, dumps,
# migrates to version 2, dumps, and diffs each whole dump against a golden file.
# That catches this class by accident: a dropped key changes the dump, so the
# diff fails. What it does not do is name the class. This script is the named
# version - one grep, one diff, nothing else - so that a failure says "the
# primary key moved" instead of "the dump differs".
#
# It is NOT in either repository and it has NOT been run for the book. Run it on
# any host with psql, pg_dump and the sge binary; no cluster and no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here guesses
# a host - and put sge on PATH or name it in SGE.
#
# Every command is printed before it runs. Nothing is written outside the
# database named in sge.cfg and this directory's own *.out files.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }

# the two primary-key lines of test_schema and the ALTER TABLE ONLY line above
# each, which is what names the table
keys() {
	pg_dump -s "$@" \
		| grep -B1 'PRIMARY KEY' \
		| grep -v '^--$' \
		| grep 'test_schema'  -A1 \
		| grep -v '^--$'
}

say "$SGE -c sge.cfg --target=1 migrate      # the full declaration"
"$SGE" -c sge.cfg --target=1 migrate

say "pg_dump -s | the primary keys of test_schema   > after1.out"
keys "$@" > after1.out
cat after1.out

# S2_0__schema.yaml declares test_ref_table with one column - extra - and
# nothing else: not its primary key, not its existing columns. --target=2 does
# not replace the first file; both are loaded, S1_0 first, and S1_0 has nothing
# left to do.
say "$SGE -c sge.cfg --target=2 migrate      # the one-column second file"
"$SGE" -c sge.cfg --target=2 migrate

say "pg_dump -s | the primary keys of test_schema   > after2.out"
keys "$@" > after2.out
cat after2.out

# The assertion. Equality, in both directions: the key must be there after the
# second migration AND must not have moved. A "still has a primary key" check
# would pass on a key dropped and recreated under with_index_drop, which is a
# different outcome from never having been touched.
say "diff after1.out after2.out              # must be empty"
diff after1.out after2.out

say "grep -q 'test_ref_table_pkey PRIMARY KEY (id)' after2.out"
grep -q 'test_ref_table_pkey PRIMARY KEY (id)' after2.out

echo
echo "ok: the key never restated is the key test_ref_table still has"
