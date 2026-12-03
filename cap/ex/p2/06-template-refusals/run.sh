#!/bin/sh
# 06-template-refusals - the two coded refusals and the two row-security ones,
# each in front of the real tool.
#
# Run on any host with psql and the sge binary; no cluster, no container
# runtime. Fill the four connection lines in sge.cfg first - nothing here
# guesses a host - and put the sge binary on PATH. Use a database nobody minds
# it creating the schemas `tmplx` and `public` tables in.
#
# `plan` is enough for all four: a template refusal fails the parse before a
# statement is generated, so there is nothing to apply and nothing to undo.
# Only the fixed sample is migrated, and only so that the accepted case can be
# read out of the catalog.
#
# Every command is printed before it runs. The only thing written outside the
# database is the staging directory ./one, which is emptied each time and
# removed at the end.
#
# READ THE LAST TWO CASES WITH THE README OPEN. They are refused by the
# library's own tests and NOT by sge, because sge links a parsed file with the
# file-traversal checks off. A clean plan there is the finding, not a failure
# of this script.
set -eu

SGE="${SGE:-sge}"

stage() { # stage <file> - the one file this pass loads
	rm -rf ./one
	mkdir ./one
	cp "each/$1" "./one/$1"
}

pass() { # pass <file> <what to expect>
	stage "$1"
	echo
	echo "== each/$1"
	echo "   expect: $2"
	echo "\$ $SGE -c sge.cfg plan"
	# a refusal is this script's subject, so a non-zero exit is not an error
	"$SGE" -c sge.cfg plan \
		|| echo "   (a non-zero exit is the expected outcome for this case)"
}

pass S1_0__e032.yaml \
	"SG-E032 ... references 'base_table' as template, but it is not marked"
pass S1_0__e033.yaml \
	"SG-E033 ... references template 'audit_template' which does not exist"
pass S1_0__e033-fixed.yaml \
	"a clean plan: four tables declared, two created - users and orders"

echo
echo "== and the fixed sample applied, so the column order can be read back"
stage S1_0__e033-fixed.yaml
echo "\$ $SGE -c sge.cfg migrate"
"$SGE" -c sge.cfg migrate
echo "\$ psql -c (the column order of tmplx.orders)"
psql -c "select ordinal_position, column_name
         from information_schema.columns
         where table_schema = 'tmplx' and table_name = 'orders'
         order by ordinal_position"
echo "\$ psql -c '\\dt tmplx.*'"
psql -c '\dt tmplx.*'

pass S1_0__outside-path.yaml \
	"through sge: a CLEAN plan, with the checks off. See the README."
pass S1_0__alias-clash.yaml \
	"through sge: a CLEAN plan, with the checks off. See the README."

rm -rf ./one
