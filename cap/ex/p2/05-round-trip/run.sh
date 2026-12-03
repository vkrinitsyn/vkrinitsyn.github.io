#!/bin/sh
# 05-round-trip - the two hazards of a mixed directory, one run each, both
# ending with the remedy.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL, and nothing in
# this directory was run anywhere else either. No output appears here, and no
# test in either repository runs a V script and then an S file in one directory
# to show any of this.
#
# Requires: psql and the sge binary, a database you may create a schema called
# rt in, and the four connection lines of sge.cfg. No cluster, no container
# runtime, and NO OPTION TURNED ON - neither hazard needs one.
#
# Eight runs, two source sets each, all against one database:
#
#   1  one/        S creates account, V adds the NOT NULL
#   2  one/        nothing changed on disk - and the NOT NULL is DROPPED
#   3  one-fixed/  the declaration now says nullable: false
#   4  one-fixed/  again, to show it is steady
#   5  two/        S creates account and audit, V2 drops audit
#   6  two/        nothing changed on disk - and audit is BACK, empty
#   7  two-fixed/  the declaration has stopped naming audit, V3 drops it
#   8  two-fixed/  again, to show it is steady
#
# Runs 2 and 6 are the findings. Runs 3 and 7 are the remedies, and run 3 is
# the one that is easiest to over-read: it stops the next drop and does not
# restore the constraint the last one removed.
set -eu

SGE="${SGE:-sge}"
say() { echo; echo "\$ $*"; }
check() { say "psql -f check.sql"; psql -f check.sql || true; }

# ---- hazard one: the declaration wins -----------------------------------
say "$SGE -c sge.cfg --source_dir=./one migrate              # run 1"
"$SGE" -c sge.cfg --source_dir=./one migrate
check
echo
echo "Expect is_nullable = NO. The script did what the declaration cannot:"
echo "a NOT NULL is never added to an existing column by a comparison."

say "$SGE -c sge.cfg --source_dir=./one migrate              # run 2"
"$SGE" -c sge.cfg --source_dir=./one migrate
check
echo
echo "THE FINDING: expect is_nullable = YES. The database had a NOT NULL the"
echo "YAML does not have, so the comparison dropped it - under the defaults,"
echo "with no option asked for and no refusal. V1_0 is recorded and did not"
echo "run again. Both halves did exactly what they are specified to do."
echo
echo "Read the history: nothing in it is wrong, which is why this is found"
echo "by looking at the schema rather than by reading a log."

say "$SGE -c sge.cfg --source_dir=./one-fixed migrate        # run 3"
"$SGE" -c sge.cfg --source_dir=./one-fixed migrate
check
echo
echo "Expect is_nullable = YES, STILL. The remedy stops the recreation of"
echo "the problem and does not undo it: declaring nullable: false against a"
echo "column the database holds as nullable generates nothing at all. What"
echo "is needed to get the constraint back is a third action - the same"
echo "ALTER again, at a version that has not run."

say "$SGE -c sge.cfg --source_dir=./one-fixed migrate        # run 4"
"$SGE" -c sge.cfg --source_dir=./one-fixed migrate
check
echo
echo "Steady now: the declaration and the database agree, so there is"
echo "nothing to undo on any future run. That is what the two edits buy."

# ---- hazard two: the script loses ---------------------------------------
echo
echo "Hazard two wants a database where rt.audit does not exist yet."
echo "Drop the schema if run 1 to 4 left one: psql -c 'drop schema rt cascade'"
echo "and delete the sge_history rows for one/ and one-fixed/."
echo "Press Return when ready, or Ctrl-C to stop here."
read _

say "$SGE -c sge.cfg --source_dir=./two migrate              # run 5"
"$SGE" -c sge.cfg --source_dir=./two migrate
check
echo
echo "Expect account and no audit: the S file created both at 1.0 and V2_0"
echo "dropped one at 2.0."

say "$SGE -c sge.cfg --source_dir=./two migrate              # run 6"
"$SGE" -c sge.cfg --source_dir=./two migrate
check
echo
echo "THE FINDING: expect audit back, with 0 rows. The S file is compared"
echo "with the database every run and still names the table; V2_0 is"
echo "recorded and will not run again. An empty table where a dropped one"
echo "was is not an error anybody is paged for."

say "$SGE -c sge.cfg --source_dir=./two-fixed migrate        # run 7"
"$SGE" -c sge.cfg --source_dir=./two-fixed migrate
check
echo
echo "Expect audit gone. Two things happened and only one of them was the"
echo "declaration's doing: the edited S file stopped asking for the table,"
echo "and V3_0 - a version that had not run - dropped it. Had the second"
echo "edit arrived alone, the table would still be there."

say "$SGE -c sge.cfg --source_dir=./two-fixed migrate        # run 8"
"$SGE" -c sge.cfg --source_dir=./two-fixed migrate
check
echo
echo "Gone, and staying gone."

echo
echo "Both hazards are hybrid-only. A directory with one prefix in it cannot"
echo "produce either: there is nothing to undo the script, and nothing for"
echo "the declaration to argue with."
echo
echo "Clean up: psql -c 'drop schema rt cascade', and delete the sge_history"
echo "rows for these files if the same versions are to be run again."
