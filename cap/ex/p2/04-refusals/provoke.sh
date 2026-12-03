#!/bin/sh
# 04-refusals - each of the seven numbered refusals, twice.
#
# Pass 1: the defaults. Each file is expected to FAIL, and the message is the
#         evidence - the code, the table, the from and to values, and the
#         statement that was not run.
# Pass 2: the same seven with without_failfast on. Each is expected to SUCCEED
#         while changing nothing it was asked to change.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL, no container
# runtime and no cluster. No output of this script appears anywhere in this
# directory. `codes.py` is the half that was run, and it is a model rather than
# the product.
#
# Requires: psql and the sge binary, a database you may create a schema in, and
# the four connection lines of sge.cfg filled in. No cluster.
#
# HOW THE OPTIONS ARE SET, and this is derived from the code rather than
# documented: `sg_migration` is not an sge option. It is absent from the args
# list of src/i18n/en_clc.yaml, so a `--sg_migration=` flag is an unknown-key
# error and a config-file line of that name is ignored with a message. On a
# cluster the value comes from the `C sg_migration` row. Standalone, the one
# route left is the environment, because ConfigMap::get_opt falls back to the
# uppercase environment variable of whatever name it is asked for
# (src/dbm_cfg.rs). Hence SG_MIGRATION below. If a run shows the defaults in
# force with SG_MIGRATION set, that reading is wrong and pass 2 proves nothing -
# say so rather than working around it.
set -u

SGE="${SGE:-sge}"
CODES="e044 e045 e046 e047 e061 e062 e063"
say() { echo; echo "\$ $*"; }

echo "== the baseline: the table every refusal is a comparison against"
say "psql -f baseline.sql"
psql -f baseline.sql || exit 1

run() {   # run <code> <expected: fail|ok>
	f="each/S1_0__$1.yaml"
	say "$SGE -c sge.cfg --source_dir=./one migrate      # $f"
	rm -rf ./one && mkdir ./one && cp "$f" ./one/
	# the version is the file name's, so each provocation is its own S1_0 in a
	# directory of its own: sge records a version once, and seven files at one
	# version in one directory is a different example (ex/p2/03-s-every-pass)
	"$SGE" -c sge.cfg --source_dir=./one migrate
	rc=$?
	rm -rf ./one
	if [ "$2" = fail ] && [ $rc -eq 0 ]; then
		echo "!! $1 SUCCEEDED under the defaults - that is the finding, not this"
		echo "!! script's expectation. Read the generated SQL before going on."
	fi
	if [ "$2" = ok ] && [ $rc -ne 0 ]; then
		echo "!! $1 still refused with without_failfast on. Check that"
		echo "!! SG_MIGRATION reached the run at all (see the header)."
	fi
	return 0
}

echo
echo "================================================================"
echo "PASS 1 - the defaults. Seven refusals, each naming its statement"
echo "================================================================"
for c in $CODES; do run "$c" fail; done

echo
echo "================================================================"
echo "PASS 2 - without_failfast. Seven successes that change nothing"
echo "================================================================"
# One caveat to read before believing a quiet pass 2: the comment block that
# without_failfast writes instead of raising is printed by an eprintln! under
# #[cfg(not(feature = "slog"))], and sge builds schema_guard_tokio WITH slog
# (sge/Cargo.toml). Nothing stands in for the print when the feature is on, so
# through sge the skipped statements may go nowhere at all. A silent pass 2 is
# therefore the expected outcome and not a sign the script failed to set the
# option - which is why the check below is on the database and not on the output.
export SG_MIGRATION=without_failfast
for c in $CODES; do run "$c" ok; done
unset SG_MIGRATION

echo
echo "================================================================"
echo "AFTER - the table, which must be the baseline's in every respect"
echo "================================================================"
say "psql -c '\\d rf.t' and the grants and the index"
psql -c '\d rf.t'
psql -c "select grantee, privilege_type from information_schema.table_privileges
           where table_schema = 'rf' and table_name = 't' order by 1, 2"
psql -c "select indexname, indexdef from pg_indexes
           where schemaname = 'rf' order by 1"
psql -c "select source, version, ok, msg from sge_history
           where source_type = 'S' order by id"

echo
echo "name is still varchar(20), note still varchar(50), the key still (id),"
echo "t_ref_idx still not unique, rf_report still has SELECT and INSERT:"
echo "fourteen runs, seven of them reported as successes, nothing changed."
