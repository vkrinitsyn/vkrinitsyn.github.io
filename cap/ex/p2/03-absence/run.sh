#!/bin/sh
# 03-absence - the full declaration, then the one-column second file.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here
# guesses a host - and put the sge binary on PATH.
#
# Every command is printed before it runs. Nothing is written outside the
# database named in sge.cfg.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }

say "$SGE -c sge.cfg --target=1 plan"
"$SGE" -c sge.cfg --target=1 plan

say "$SGE -c sge.cfg --target=1 migrate"
"$SGE" -c sge.cfg --target=1 migrate

say "psql -f catalog.sql       # after the first file"
psql -f catalog.sql

# The second file declares test_ref_table with one column - extra - and nothing
# else, then declares test_table again, unchanged. --target=2 does not drop the
# first file: both are loaded, S1_0 first, and S1_0 has nothing left to do.
say "$SGE -c sge.cfg --target=2 plan"
"$SGE" -c sge.cfg --target=2 plan

say "$SGE -c sge.cfg --target=2 migrate"
"$SGE" -c sge.cfg --target=2 migrate

say "psql -f catalog.sql       # after the second file"
psql -f catalog.sql

# What the tool itself makes of the result, in the same YAML the files are in.
say "$SGE -c sge.cfg --snapshot_to=./snapshot.out.yaml snapshot"
"$SGE" -c sge.cfg --snapshot_to=./snapshot.out.yaml snapshot
