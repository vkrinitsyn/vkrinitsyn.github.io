#!/bin/sh
# 08-two-databases-one-text - the same tables in two databases in two orders,
# each with one bookkeeping table of its own, compared.
#
# Two halves, and the difference between them is the whole point:
#
#   the command line     sge snapshot per database, then diff. It can be done,
#                        and the skip list has to be done by hand, because no
#                        subcommand takes one.
#   the library          snapshot_text(cfg, skip, log), one call per database.
#                        compare.rs beside this file; see its header for where
#                        to put it.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL, no psql and no
# sge binary, so no output is shown for this script. What IS evidence is
# sge/src/lib.rs, a_snapshot_text_compares, which runs this comparison in CI on
# a throwaway PostgreSQL; README.md quotes its assertions.
#
# Requires: psql and the sge binary, a server you may CREATE DATABASE on, and
# PGHOST/PGPORT/PGUSER (or PGSERVICE) in the environment - this script passes
# no connection options of its own and refuses to guess. No cluster, no
# container runtime.
set -eu

SGE="${SGE:-sge}"
OUT=./out
: "${PGHOST:?set PGHOST, PGPORT and PGUSER first - nothing here guesses}"

rm -rf "$OUT"
mkdir -p "$OUT"

say() { echo; echo "\$ $*"; }

cfg() { # cfg <database>: a config file for that database, nothing else in it
    printf 'db_host=%s\ndb_port=%s\ndb_user=%s\ndb_name=%s\nverbose=y\n' \
        "$PGHOST" "${PGPORT:-5432}" "${PGUSER:-postgres}" "$1" > "$OUT/$1.cfg"
}

# ---- the two databases, as the test makes them --------------------------
say "psql -c 'CREATE DATABASE one' -c 'CREATE DATABASE two'"
psql -q -d postgres -c 'CREATE DATABASE one' -c 'CREATE DATABASE two'

say "psql -d one -f one.sql; psql -d two -f two.sql"
psql -q -d one -f one.sql
psql -q -d two -f two.sql
cfg one
cfg two

# ---- the command line, which has no skip list --------------------------
say "$SGE -c $OUT/one.cfg --snapshot_to=$OUT/one.yaml snapshot"
"$SGE" -c "$OUT/one.cfg" --snapshot_to="$OUT/one.yaml" snapshot
say "$SGE -c $OUT/two.cfg --snapshot_to=$OUT/two.yaml snapshot"
"$SGE" -c "$OUT/two.cfg" --snapshot_to="$OUT/two.yaml" snapshot

say "diff -u $OUT/one.yaml $OUT/two.yaml"
diff -u "$OUT/one.yaml" "$OUT/two.yaml" || true
echo "   Expect a difference, and expect it to be only own_one against"
echo "   own_two: the three application tables are in the same order in"
echo "   both files although they were created in opposite orders."

# ---- the skip list, by hand, which is the thing the CLI cannot do ------
# drop_table.py beside this file, and read its header before trusting it: it
# is a block remover that knows sge's layout, not a YAML tool and not the
# skip list. Needs python3.
say "python3 drop_table.py $OUT/one.yaml own_one"
python3 drop_table.py "$OUT/one.yaml" own_one
say "python3 drop_table.py $OUT/two.yaml own_two"
python3 drop_table.py "$OUT/two.yaml" own_two

say "diff -u $OUT/one.yaml $OUT/two.yaml && echo SAME"
diff -u "$OUT/one.yaml" "$OUT/two.yaml" && echo "SAME"
echo "   This is what the library call returns in one step. Doing it here"
echo "   took a text filter over sge's output format, which is the finding:"
echo "   a cross-database compare is a library call, not a command - and the"
echo "   filter is not even equivalent to the skip list, because it leaves a"
echo "   bare 'tables:' where the library leaves 'tables: []'. Here both"
echo "   files get the same treatment, so the two agree anyway."

echo
echo "Clean up: psql -d postgres -c 'DROP DATABASE one' -c 'DROP DATABASE two'"
echo "and rm -rf $OUT"
