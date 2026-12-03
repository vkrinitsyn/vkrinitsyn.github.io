#!/bin/sh
# 16-source-field - one schema, three targets, from the command line.
#
# NOT RUN FOR THE BOOK: the authoring machine has no sge-sqlite, no sge-mysql and no MySQL
# server, so the README shows no output for any of this.
#
# The schemas in as-written/ and mappable/ are verbatim from the SCHEMA const of
# schema_guard/src/mapping.rs's test module. The library half of the subject - a schema's
# own vendor mapping nothing, and which version case applies - is settled by tests that
# need no database and no feature:
#
#   cd schema_guard && cargo test the_same_vendor_maps_nothing
#   cd schema_guard && cargo test of_its_cases_the_newest_at_or_below_the_version_applies
#   cd schema_guard && cargo test a_version_case_applies_to_its_version_and_every_newer_one
#   cd schema_guard && cargo test a_version_case_goes_before_the_default
#   cd schema_guard && cargo test a_postgres_schema_written_as_mysqls
#   cd schema_guard && cargo test a_postgres_schema_written_as_sqlites
#
# What this script adds is the operator's view of the same rule. The two binaries are sge
# 2.4.0's, built with their features:
#
#   cd sge && cargo build --release --features cli,sqlite --bin sge-sqlite
#   cd sge && cargo build --release --features cli,mysql  --bin sge-mysql
#
# No .sql script is in either directory, so neither sqlite3 nor the mysql client is needed.
set -u

SQLITE=${SGE_SQLITE:-sge-sqlite}
MYSQL=${SGE_MYSQL:-sge-mysql}
DB=${DB:-./sf.db}

run() { printf '\n$ %s\n' "$*"; "$@"; printf '  -> exit %s\n' "$?"; }

cd "$(dirname "$0")"

printf '\n=== 1. SQLite: the mapping runs, because the target is another vendor\n'
# a plan on a database that is not there is a plan on an empty in-memory one
# (sge/src/bin_sqlite.rs), so this makes no file
run "$SQLITE" "$DB" mappable --plan
run "$SQLITE" "$DB" mappable
run "$SQLITE" "$DB" mappable --verbose
run "$SQLITE" "$DB" --snapshot -

printf '\n=== 2. SQLite: the schema as written, with its GIN index\n'
# expect exit 1 and a refusal list, nothing run
run "$SQLITE" "$DB" as-written --plan

printf "\n=== 3. MySQL: the target version is the server's own, not a flag\n"
# sge-mysql takes it from SELECT VERSION(), so which version case applies is decided by
# the server you point it at. Give a server of its own: this writes to it.
if [ -z "${SG_MYSQL_URL:-}" ]; then
    printf '  SG_MYSQL_URL is not set: skipped. Set it to a MySQL of your own, e.g.\n'
    printf '  SG_MYSQL_URL=mysql://user:pw@host:3306/sf sh run.sh\n'
else
    run "$MYSQL" "$SG_MYSQL_URL" mappable --plan
    run "$MYSQL" "$SG_MYSQL_URL" mappable
    run "$MYSQL" "$SG_MYSQL_URL" --snapshot -
    run "$MYSQL" "$SG_MYSQL_URL" as-written --plan
fi

printf '\n=== done. To start over: rm -f %s\n' "$DB"
