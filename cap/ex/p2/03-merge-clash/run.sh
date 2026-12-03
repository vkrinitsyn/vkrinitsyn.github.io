#!/bin/sh
# 03-merge-clash - the same seven files past the real loader.
#
# merge.py models the parse and needs nothing. This script is the other half:
# it puts each file in front of the product's own loader, one at a time, so
# that the refusal and the five acceptances are the tool's answers rather than
# a model's.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here
# guesses a host - and put the sge binary on PATH. Use a database nobody minds
# it creating a schema called `app` in.
#
# Every command is printed before it runs. The only thing written outside the
# database is the staging directory ./one, which is emptied each time and
# removed at the end.
set -eu

SGE="${SGE:-sge}"

stage() { # stage <file> - the one file this pass loads, named as an S file
	rm -rf ./one
	mkdir ./one
	cp "files/$1" "./one/S1__orders.yaml"
}

pass() { # pass <file> <what to expect>
	stage "$1"
	echo
	echo "== files/$1"
	echo "   expect: $2"
	echo "\$ $SGE -c sge.cfg plan"
	# a refusal is this script's subject, so a non-zero exit is not an error
	"$SGE" -c sge.cfg plan \
		|| echo "   (a non-zero exit is the finding for clash.yaml)"
}

# the state the merged files are applied to
pass base.yaml          "the table created: id, test"
stage base.yaml
echo "\$ $SGE -c sge.cfg migrate"
"$SGE" -c sge.cfg migrate

pass merged-clean.yaml  "two columns added: name, code"
pass clash.yaml         "SG-E040 ... SG-E071 Duplicate name (column 4 of 4)"
pass intent.yaml        "two columns added: total, amount - and no complaint"
pass dropped.yaml       "one column added: name - and nothing about code"
pass wrong-side.yaml    "test widened to varchar(80) - and nothing about 120"

echo
echo "== what the database ended up with"
psql -c '\d app.orders'

rm -rf ./one
