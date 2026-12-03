#!/bin/sh
# 10-questions - what a plan asks the database, and what survives the asking.
#
# NOT RUN for the book: this machine has no PostgreSQL. No output of this script
# appears in the README. Running it needs the `sge` binary at 2.6.0 or later,
# `psql`, a PostgreSQL reachable by the four lines of sge.cfg, and a user who
# may create a schema, a function, a type, a policy and a sequence in it.
#
#   sh run.sh
#
# It writes only into out/ beside itself. teardown.sql undoes the database side.
set -eu

cd "$(dirname "$0")"
mkdir -p out
SGE="${SGE:-sge}"

echo "== 1. the state the questions will be asked against"
psql -v ON_ERROR_STOP=1 -f setup.sql

echo
echo "== 2. the plan. Every question goes in its own read-only transaction."
: > out/plan.sql
"$SGE" -c sge.cfg --dry_run_to=out/plan.sql --jira_prefix=PROJ plan > out/plan.md
cat out/plan.md

echo
echo "== 3. the questions themselves, as the server logged them"
echo "   (needs log_statement = 'all' on the server, or pg_stat_statements:"
echo "    without one, read the plan page instead and trust check.sql)"
psql -XtAq -c "select 1 from pg_extension where extname = 'pg_stat_statements'" >/dev/null 2>&1 \
  && psql -c "select left(query, 110) as question, calls from pg_stat_statements where query ilike 'select (select count(*)%' or query ilike 'select (%::boolean)%' order by query limit 40" \
  || echo "   pg_stat_statements is not installed: skipped"

echo
echo "== 4. nothing of a question survived it"
psql -v ON_ERROR_STOP=1 -f check.sql

echo
echo "== 5. and the database is as setup.sql left it, by its own count"
psql -XtAq -c "select 'rows t/e/k/a: ' || (select count(*) from ask.t) || '/' || (select count(*) from ask.e) || '/' || (select count(*) from ask.k) || '/' || (select count(*) from ask.a)"

echo
echo "teardown:  psql -f teardown.sql"
