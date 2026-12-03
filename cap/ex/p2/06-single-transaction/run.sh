#!/bin/sh
# 06-single-transaction - the marker, the key that overrides it, and what the
# opt-out costs.
#
# scan.py models the scanner and needs nothing. This script is the other half:
# it runs each file through the real executor, which is where the narrowing to
# V files lives, and then reads tx.step and sge_history to see what survived.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here
# guesses a host - and put the sge binary on PATH. Use a database nobody minds
# it creating a schema called `tx` in.
#
# THE LAST PASS FAILS ON PURPOSE, twice, and the second failure is the finding:
# a script that gave up its transaction breaks EARLIER the second time, because
# what ran before the first failure stayed committed. Nothing here cleans that
# up, so reset.sql is the way back.
#
# Every command is printed before it runs. The only thing written outside the
# database is the staging directory ./one, which is emptied each time and
# removed at the end.
set -eu

SGE="${SGE:-sge}"

stage() { # stage <file>... - the files this pass loads
	rm -rf ./one
	mkdir ./one
	for f in "$@"; do cp "each/$f" "./one/$f"; done
}

step() { # step <what to expect>
	echo
	echo "   expect: $1"
	echo "\$ $SGE -c sge.cfg migrate"
	# a failing script is this script's subject, so a non-zero exit is not
	# an error
	"$SGE" -c sge.cfg migrate || echo "   (a non-zero exit is expected here)"
}

rows() { # rows <label>
	echo
	echo "== $1"
	psql -c 'select n, note from tx.step order by n'
	psql -c "select source_type, version, source, ok, msg
	         from public.sge_history where version <> 'baseline' order by id"
}

echo "== the schema and the table, from a P file that FAILS inside its"
echo "   transaction: a P file never gives up the transaction, whatever its"
echo "   marker says, so nothing of it should be left"
stage P1_0__marker-ignored.sql
step "the migration stops, and tx.step holds no row from P1_0"
echo
echo "   If the schema was not created either, create it by hand and comment"
echo "   the duplicate-key line out of each/P1_0__marker-ignored.sql before"
echo "   running the rest:"
echo "\$ psql -c 'create schema if not exists tx'"
psql -c 'create schema if not exists tx'
psql -c 'create table if not exists tx.step (n int primary key, note text)'

echo
echo "== the marker on line 1"
stage V1_0__marker.sql
step "row 10, run with no transaction"

echo
echo "== the marker on line 2, as the shipped example writes it"
stage V1_1__line2.sql
step "row 11, run with no transaction"

echo
echo "== the marker AFTER a statement (derived: still honoured)"
stage V1_2__after-statement.sql
step "rows 12 and 13, run with no transaction"

echo
echo "== the spelling with a space: no match, the transaction is KEPT"
stage V1_3__spelling-space.sql
step "row 14, run inside a transaction"

echo
echo "== the spelling =no: not =false, so the transaction is KEPT"
stage V1_4__spelling-value.sql
step "row 15, run inside a transaction"

rows "after the six passes above"

echo
echo "== and now the cost. The same three statements twice over: once with"
echo "   the transaction, once without."
stage V1_5__half.sql
step "FAILURE, and NOTHING left behind: no row 20"
rows "after V1_5, which kept its transaction"

stage V1_6__half-no-tx.sql
step "FAILURE, and row 30 COMMITTED - the opt-out's whole cost"
rows "after V1_6, which gave its transaction up"

echo
echo "== the second attempt at the same failed file, which is the point"
step "FAILURE AGAIN, and EARLIER: the first statement is now the one that"
echo "           fails, because row 30 is already there"

echo
echo "== the key, which overrides every marker in every V file"
stage V1_0__marker.sql
echo "\$ $SGE -c sge.cfg --version_transaction=single migrate"
"$SGE" -c sge.cfg --version_transaction=single migrate \
	|| echo "   (non-zero: V1_0 is already recorded - use reset.sql first)"
echo "   With the key set, the marker in V1_0 is not read at all, and the"
echo "   file runs inside a transaction. Any value other than 'single'"
echo "   gives the transaction up, a typo included."

echo
echo "== to start again"
echo "\$ psql -f reset.sql"
echo "   (not run here: it drops the schema and the history rows)"

rm -rf ./one
