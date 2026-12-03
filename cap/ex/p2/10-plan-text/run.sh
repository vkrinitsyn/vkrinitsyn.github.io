#!/bin/sh
# 10-plan-text - both halves of one dry run's SQL file.
#
# NOT RUN for the book: this machine has no PostgreSQL. No output of this script
# appears in the README. Running it needs the `sge` binary at 2.6.0 or later, a
# PostgreSQL reachable by the four lines of sge.cfg, and a user who may create
# the schema `plan` in it.
#
#   sh run.sh
#
# It writes only into out/ beside itself and drops nothing. Clean up with
#   psql -c 'drop schema plan cascade'
#   rm -rf out
set -eu

cd "$(dirname "$0")"
mkdir -p out
SGE="${SGE:-sge}"

# ---------------------------------------------------------------------------
# 1. The plan, with its SQL file. TRUNCATE FIRST: dry_run_to is APPENDED to,
#    never rewritten (shipped, StatementLog::dry_store opens with
#    .append(true).create(true)), which is why sge's own sample workflow opens
#    with `: > plan.sql`. Leave this out and a second run reads as a plan twice
#    the size.
# ---------------------------------------------------------------------------
: > out/plan.sql
"$SGE" -c sge.cfg --dry_run_to=out/plan.sql --jira_prefix=PROJ plan > out/plan.md

echo "== the Markdown a reviewer reads: out/plan.md"
cat out/plan.md

echo
echo "== the SQL file the double check compares: out/plan.sql"
cat -A out/plan.sql | sed -n '1,200p'   # cat -A: the trailing space of an include line shows

# ---------------------------------------------------------------------------
# 2. The two halves, counted rather than read.
# ---------------------------------------------------------------------------
echo
echo "== include lines (the imperative half: V, R and P, by name alone)"
grep -n '^\\i \[' out/plan.sql || echo "none"

echo
echo "== generated DDL (the declarative half: schema_guard's own statements)"
grep -niE '^(CREATE|ALTER|DROP) ' out/plan.sql || echo "none"

echo
echo "== generated DML (the data file's rows, one statement each)"
grep -ncE '^INSERT INTO' out/plan.sql || true

echo
echo "== the V script's own SQL, which must NOT be here"
grep -nF 'ADD COLUMN note' out/plan.sql && echo "UNEXPECTED: a V script's body in the plan's SQL" || echo "absent, as expected"

# ---------------------------------------------------------------------------
# 3. A plan changes nothing, and takes no lock. Both are the point of the class.
# ---------------------------------------------------------------------------
echo
echo "== the database afterwards: no schema, no history table"
psql -XtAq -c "select count(*) from pg_tables where schemaname = 'plan' or tablename = 'sge_history'"

# ---------------------------------------------------------------------------
# 4. The same plan into a file that is a directory: SGE-E309, not a silent
#    nothing (tested, a_dry_run_appends_what_it_would_run).
# ---------------------------------------------------------------------------
echo
echo "== dry_run_to naming a directory"
"$SGE" -c sge.cfg --dry_run_to=out plan > /dev/null || echo "refused, as expected"
