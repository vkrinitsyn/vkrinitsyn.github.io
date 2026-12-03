#!/bin/sh
# 05-three-contracts - three edits to one directory, each re-migrated, and then
# a file that opted out of the single transaction and failed partway.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL. No output of
# this script appears in this directory. `contracts.py` is the half that was
# run, and it is a model of six rules rather than the product.
#
# Requires: psql and the sge binary, a database you may create a schema called
# tc in, and the four connection lines of sge.cfg. No cluster, no container
# runtime.
#
# The files are staged into work/ because an edit in place is the gesture under
# test: the same file name, the same version, a different body. work/ is
# removed at the end.
#
#   run 1  dir/ as it stands                      P, S, V, R all deploy
#   run 2  V edited, --checksum=yes               expect SGE-E305
#   run 3  V edited, --checksum=no                expect the file passed over
#   run 4  R edited                               expect the new body
#   run 5  S edited                               expect note added, name wider
#   run 6  half/V2_0__half.sql                    expect a failure partway
#   run 7  the same file again                    expect it to stop earlier
#   run 8  half/V2_0__half_guarded.sql, twice     expect the same stop twice
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }
record() { say "psql -f history.sql"; psql -f history.sql || true; }

rm -rf work
mkdir work
cp dir/* work/

say "$SGE -c sge.cfg --source_dir=./work migrate              # run 1"
"$SGE" -c sge.cfg --source_dir=./work migrate
record

# ---- the V contract: an edit is an error, or nothing at all --------------
cp edits/V1_0__add.sql work/V1_0__add.sql

say "$SGE -c sge.cfg --source_dir=./work migrate              # run 2"
if "$SGE" -c sge.cfg --source_dir=./work migrate; then
	echo "It did not fail. Read why before reading anything else:"
	echo "--checksum defaults to yes, and this file changed after it ran."
else
	echo "Refused, as expected. The code and the message are the thing to"
	echo "read: the unit test in contract_cases.rs asserts the prefix only."
fi

say "$SGE -c sge.cfg --source_dir=./work --checksum=no migrate # run 3"
"$SGE" -c sge.cfg --source_dir=./work --checksum=no migrate
record
echo
echo "Now the question this run exists for: is there a row in tc.job called"
echo "'second'? There should NOT be. The check being off makes the edit"
echo "legal, not effective - V1_0 is recorded, so the file is passed over."

# ---- the R contract: the edit IS the deployment --------------------------
cp edits/R1_0__code.sql work/R1_0__code.sql

say "$SGE -c sge.cfg --source_dir=./work migrate              # run 4"
"$SGE" -c sge.cfg --source_dir=./work migrate
record
echo
echo "query 4 of history.sql prints the body the database now holds. The"
echo "history row for R1_0 has a new checksum and says nothing about which"
echo "body that is: the comment inside the function is the only marker."

# ---- the S contract: compared again, every run --------------------------
cp edits/S1_0__schema.yaml work/S1_0__schema.yaml

say "$SGE -c sge.cfg --source_dir=./work migrate              # run 5"
"$SGE" -c sge.cfg --source_dir=./work migrate
record
echo
echo "note should be there and name should be varchar(120). The version"
echo "number did not change and nothing complained, which is the contract"
echo "and also the author's warning: there is nothing to go back to."

say "$SGE -c sge.cfg --source_dir=./work migrate              # run 5 again"
"$SGE" -c sge.cfg --source_dir=./work migrate
echo
echo "Nothing to do, and still no history gate: the file was read and"
echo "compared again anyway."

# ---- the practice: a file that opted out, and failed partway ------------
cp half/V2_0__half.sql work/V2_0__half.sql

say "$SGE -c sge.cfg --source_dir=./work migrate              # run 6"
"$SGE" -c sge.cfg --source_dir=./work migrate || true
record
echo
echo "Expect: opt added and committed, the file stopped at statement 2,"
echo "one history row with ok = false."

say "$SGE -c sge.cfg --source_dir=./work migrate              # run 7"
"$SGE" -c sge.cfg --source_dir=./work migrate || true
record
echo
echo "Expect it to stop at statement 1 this time - earlier than before, on"
echo "its own committed work. That is the whole argument for the guards."

rm -f work/V2_0__half.sql
cp half/V2_0__half_guarded.sql work/V2_0__half.sql
echo
echo "The guarded body, under the same file name and the same version: the"
echo "version is not recorded as ok, so it is still eligible to run."

say "$SGE -c sge.cfg --source_dir=./work migrate              # run 8"
"$SGE" -c sge.cfg --source_dir=./work migrate || true
record
echo
echo "Expect statement 2 again - the same place as the first attempt. To"
echo "make the whole file pass, give opt a default or back-fill it, which is"
echo "the fix a reviewer should have asked for in the first place."

rm -rf work

echo
echo "Clean up: psql -c 'drop schema tc cascade', and delete the sge_history"
echo "rows for these files if the same versions are to be run again. Those"
echo "two steps are separate, and forgetting the second is how a directory"
echo "that looks fresh behaves as though it is not."
