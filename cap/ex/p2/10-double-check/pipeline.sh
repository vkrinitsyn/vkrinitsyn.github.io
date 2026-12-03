#!/bin/sh
# 10-double-check - sge's sample workflow as one script, on one machine.
#
# NOT RUN for the book: this machine has no PostgreSQL. gate.py is what was run
# here, and its output is in the README. No output of this script appears
# anywhere. Running it needs the `sge` binary at 2.6.0 or later, `psql`, `cmp`,
# a PostgreSQL reachable by sge.cfg, and a user who may create the schema `app`.
#
# The sample workflow in sge/README.md is three GitHub jobs - plan, approval,
# migrate - with the plan kept as a run artifact and the approval held by an
# environment's required reviewers. Here the artifact is a file in out/ and the
# approval is a prompt, so that the five steps can be watched in order. The
# pinned image of that workflow is dbinvent/sge:2.3.0 while the crate is at
# 2.6.0, and this script runs whatever `sge` is on the path: do not quote the
# two versions in one breath.
#
#   sh pipeline.sh            the pipeline, nothing changed in between
#   sh pipeline.sh edit       the same, with the V script's body swapped after
#                             the approval - the case the gate cannot see
#   sh pipeline.sh add        the same, with a second V script added after it
#   sh pipeline.sh dbchange   the same, with a column added by hand after it
#   sh pipeline.sh checksum   the edited body on a script that has already run
set -eu

cd "$(dirname "$0")"
mkdir -p out
SGE="${SGE:-sge}"
CASE="${1:-none}"

plan_into() {   # plan_into <file.sql> <file.md> [extra sge options...]
	f="$1"; m="$2"; shift 2
	: > "$f"            # dry_run_to is APPENDED to: truncate, as the workflow does
	"$SGE" -c sge.cfg --dry_run_to="$f" --jira_prefix=PROJ "$@" plan > "$m"
}

echo "== 0. the release as the reviewer will see it, and the database as the"
echo "   release finds it"
cp bodies/approved.sql src/V1_1__note.sql
psql -v ON_ERROR_STOP=1 -c "CREATE SCHEMA IF NOT EXISTS app"
psql -XtAq -c "select 'tables in app: ' || count(*) from pg_tables where schemaname = 'app'"

echo
echo "== 1. plan. The Markdown goes to the reviewer, the SQL file is kept."
plan_into out/plan.sql out/plan.md
cat out/plan.md
echo
echo "   out/plan.sql, which is what the gate will compare:"
cat -A out/plan.sql

# The workflow's own condition for asking anybody at all: a plan with nothing
# to change asks for no approval.
if ! grep -q '[^[:space:]]' out/plan.sql; then
	echo
	echo "== nothing to change: no approval asked, no migration run."
	exit 0
fi

echo
echo "== 2. approval. In the workflow this is an environment's required"
echo "   reviewers and no secrets, so an approval costs attention and nothing"
echo "   else. Here it is a prompt."
printf "   approve this plan? [y/N] "
read -r a
case "$a" in y | Y | yes) ;; *) echo "   not approved: stopping."; exit 1;; esac
cp out/plan.sql out/approved.sql

# -------------------------------------------------------------------------
# 3. and now something changes between the approval and the migration.
# -------------------------------------------------------------------------
echo
echo "== 3. what happens in the gap: $CASE"
case "$CASE" in
	none)
		echo "   nothing"
		;;
	edit)
		cp bodies/edited.sql src/V1_1__note.sql
		echo "   src/V1_1__note.sql now holds the edited body:"
		sed -n '$p' src/V1_1__note.sql
		;;
	add)
		printf -- '-- PROJ-2\nDELETE FROM app.orders;\n' > src/V1_2__extra.sql
		echo "   src/V1_2__extra.sql added"
		;;
	dbchange)
		psql -v ON_ERROR_STOP=1 -c \
		  "CREATE TABLE IF NOT EXISTS app.orders (id serial primary key, customer varchar(60))"
		echo "   app.orders created by hand, as the declaration declares it"
		;;
	checksum)
		echo "   the approved body is migrated first, so that it has a history row"
		"$SGE" -c sge.cfg migrate
		cp bodies/edited.sql src/V1_1__note.sql
		echo "   then src/V1_1__note.sql is edited under the same version"
		;;
	*) echo "   unknown case: $CASE"; exit 2;;
esac

# -------------------------------------------------------------------------
# 4. the double check: a fresh plan, cmp against the approved one.
# -------------------------------------------------------------------------
echo
echo "== 4. the double check, which runs BEFORE the migration and not after"
plan_into out/now.sql out/now.md
if cmp -s out/now.sql out/approved.sql; then
	echo "   cmp: the same. The run goes on."
else
	echo "   cmp: differs. the database changed since the plan"
	diff -u out/approved.sql out/now.sql || true
	echo
	echo "   (the sample workflow exits 1 here, with that message as a"
	echo "    GitHub error annotation)"
	exit 1
fi

# -------------------------------------------------------------------------
# 5. migrate, twice: once with checksum off and once with it on.
# -------------------------------------------------------------------------
echo
echo "== 5. migrate, checksum off (the default)"
"$SGE" -c sge.cfg migrate || echo "   the migration failed: read the message"

echo
echo "== 5b. the same again with checksum=true"
"$SGE" -c sge.cfg --checksum=true migrate || echo "   refused: read for SGE-E305"

echo
echo "== 6. what the database and the history say now"
psql -XtAq -c "select 'columns on app.orders: ' || count(*) from information_schema.columns where table_schema = 'app' and table_name = 'orders'"
psql -c "select source_type, version, source, ok, left(coalesce(msg, ''), 40) as msg from public.sge_history order by id"

echo
echo "teardown:  rm -f src/V1_1__note.sql src/V1_2__extra.sql"
echo "           psql -c 'drop schema app cascade; drop table if exists public.sge_history'"
echo "           rm -rf out"
echo "   src/V1_1__note.sql is written by step 0 from bodies/approved.sql, so"
echo "   removing it leaves this directory as it was committed."
