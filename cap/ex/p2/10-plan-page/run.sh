#!/bin/sh
# 10-plan-page - the same plan printed twice, grouped and ungrouped, with every
# shape of line on it.
#
# NOT RUN for the book: this machine has no PostgreSQL. page.py is what was run
# here, and its output is in the README. No output of this script appears
# anywhere. Running it needs the `sge` binary at 2.6.0 or later, a PostgreSQL
# reachable by sge.cfg, and a user who may create the schemas `page` and
# `page_aux` in it.
#
#   sh run.sh
set -eu

cd "$(dirname "$0")"
mkdir -p out
SGE="${SGE:-sge}"

# A table for V1_2 to alter, and rows for V1_4 to count, so that the page has
# real numbers on it rather than statement counts everywhere.
psql -v ON_ERROR_STOP=1 <<'SQL'
CREATE SCHEMA IF NOT EXISTS page;
CREATE TABLE IF NOT EXISTS page.orders (id serial primary key, customer_id int, total numeric(12,2));
CREATE TABLE IF NOT EXISTS page.customers (id int primary key, name varchar(60));
INSERT INTO page.customers (id, name) VALUES (1, 'acme'), (2, 'globex'), (3, 'initech')
  ON CONFLICT (id) DO NOTHING;
SQL

echo "== 1. with --jira_prefix: grouped by ticket, numerically, No ticket last"
: > out/plan.sql
"$SGE" -c sge.cfg --dry_run_to=out/plan.sql --jira_prefix=PROJ plan | tee out/by-ticket.md

echo
echo "== 2. the same run with no --jira_prefix: by table alone, no groups"
: > out/plain.sql
"$SGE" -c sge.cfg --dry_run_to=out/plain.sql plan | tee out/by-table.md

echo
echo "== 3. a script the tool cannot read at all: its reason on the page"
# A V script whose file is unreadable. The page carries `not read: <err>` in
# the `other` bucket for it; the migration itself would fail on the same file,
# which is why this is its own run.
install -m 000 /dev/null out/V9_0__locked.sql 2>/dev/null || { : > out/V9_0__locked.sql; chmod 000 out/V9_0__locked.sql; }
: > out/locked.sql
"$SGE" -c sge.cfg --source_dir=out --dry_run_to=out/locked.sql --jira_prefix=PROJ plan || true
chmod 600 out/V9_0__locked.sql && rm -f out/V9_0__locked.sql

echo
echo "== 4. the two pages differ only in their grouping"
diff -u out/by-table.md out/by-ticket.md || true

echo
echo "teardown:  psql -c 'drop schema page cascade; drop schema page_aux cascade'"
echo "           rm -rf out"
