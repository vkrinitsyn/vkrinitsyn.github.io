#!/bin/sh
# 03-s-every-pass - a schema file at a version already recorded, run again.
#
# pass.py models the decision and needs nothing. This script is the other
# half: the same four passes against a real database, so that the rollback,
# the row and its counter are the tool's answers rather than a model's.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here
# guesses a host - and put the sge binary on PATH. Use a database nobody minds
# it creating a schema called `app` in.
#
# Every command is printed before it runs. The script edits
# scripts/S1_0__schema.yaml in pass 3, which is the whole point of the
# example; it keeps the original under $TMPDIR and puts it back at the end, so
# the directory is left as it was found and the example can be run twice.
set -eu

SGE="${SGE:-sge}"
KEEP="${TMPDIR:-/tmp}/03-s-every-pass-S1_0__schema.yaml"

restore() {
	if [ -f "$KEEP" ]; then
		cp "$KEEP" scripts/S1_0__schema.yaml
		rm -f "$KEEP"
	fi
	return 0
}
trap restore EXIT
cp scripts/S1_0__schema.yaml "$KEEP"

pass() {
	echo
	echo "== $1"
	echo "\$ $SGE -c sge.cfg plan"
	"$SGE" -c sge.cfg plan
	echo "\$ $SGE -c sge.cfg migrate"
	"$SGE" -c sge.cfg migrate
	psql -f history.sql
}

pass "pass 1: the file arrives. Two columns, one row, times 1"

pass "pass 2: the same file, the same database. Read the rollback line in the
   tool's own output, and then read the row: times is still 1 and executed_on
   is still pass 1's"

echo
echo "== pass 3: the file edited in place, the version left alone"
echo "\$ cp edit.yaml scripts/S1_0__schema.yaml"
cp edit.yaml scripts/S1_0__schema.yaml
pass "pass 3: one column added. times 2, a new checksum, and the earlier
   declaration is now nowhere - not in the row, not in the digest"

pass "pass 4: and again, with nothing left to do. No row, as in pass 2"

echo
echo "== the V and R files of the same directory, for the contrast"
echo "   Every pass above ran them too; look back at their rows. The V row"
echo "   was written once and gates its file from then on. Edit"
echo "   scripts/R1_0__view.sql and run one more pass: the R file runs again"
echo "   because its checksum differs, which is the lever the schema file has"
echo "   no equivalent of."

echo
echo "== two schema files whose versions parse equal"
echo "\$ $SGE -c sge.cfg --source_dir=./two-at-one-version plan"
"$SGE" -c sge.cfg --source_dir=./two-at-one-version plan
echo "\$ $SGE -c sge.cfg --source_dir=./two-at-one-version migrate"
"$SGE" -c sge.cfg --source_dir=./two-at-one-version migrate
psql -f history.sql
echo "   Exactly one of app.first_only and app.second_only exists, and the"
echo "   history row's version is one of '1' and '1.0'. Which of each is the"
echo "   order fs::read_dir gave, which is not specified."

echo
echo "== and the move the chapter ends on, which this directory cannot show"
echo "   Bump the number: ship the delta as S1_1__schema.yaml and leave"
echo "   S1_0__schema.yaml alone. The earlier declaration stays addressable"
echo "   as a file. It reverses nothing - no DROP is generated - and what"
echo "   re-running --target=1 does once 1.1 has been applied is documented"
echo "   nowhere. Append-only says the later columns stay."
