#!/bin/sh
# 16-rebuild-and-halt - one two-step change on both targets, then two narrowings.
#
# NOT RUN FOR THE BOOK: the authoring machine has no sge-sqlite, no sge-mysql, no MySQL
# server and no PostgreSQL, so the README shows no output for any of this.
#
# The binaries are sge 2.4.0's, built with their features:
#
#   cd sge && cargo build --release --features cli,sqlite --bin sge-sqlite
#   cd sge && cargo build --release --features cli,mysql  --bin sge-mysql
#
# Sections 1 to 4 write to ./rh.db, which this script makes and does not delete. Section 5
# writes to the MySQL server SG_MYSQL_URL names and drops its own database first: give it
# a server of its own.
#
# with_size_cut is NOT reachable from either binary: both deploy with
# MigrationOptions::default() (sge/src/xdb.rs) and the command line has no flag for it
# (sge/src/xdb_cli.rs). Section 6 is where the accepting half lives, as a library test.
set -u

SQLITE=${SGE_SQLITE:-sge-sqlite}
MYSQL=${SGE_MYSQL:-sge-mysql}
DB=${DB:-./rh.db}

run() { printf '\n$ %s\n' "$*"; "$@"; printf '  -> exit %s\n' "$?"; }

cd "$(dirname "$0")"

printf '\n=== 1. SQLite: step 1, then a row to be kept across the rebuild\n'
run "$SQLITE" "$DB" change --plan
run "$SQLITE" "$DB" change
# the row the rebuild has to carry over, and an object the schema never mentions
sqlite3 "$DB" "INSERT INTO t (name, total) VALUES ('a', 1.25);
               ALTER TABLE t ADD COLUMN extra text;
               UPDATE t SET extra = 'kept';
               CREATE INDEX t_extra ON t (extra);" || \
    printf '  sqlite3 is not installed: do the three statements by hand\n'

printf '\n=== 2. SQLite: step 2 - a NOT NULL and a default changed, so a rebuild\n'
# --verbose prints each statement; expect a rebuild of t and a plain ADD COLUMN for note
run "$SQLITE" "$DB" change --verbose

printf '\n=== 3. SQLite: the string narrowing, which it cannot see\n'
# expect exit 0 and no statement at all: after the mapping both lengths are `text`
run "$SQLITE" "$DB" narrow-string --verbose

printf '\n=== 4. SQLite: the number narrowing, which it can\n'
# expect exit 1 and `narrower or incompatible: set with_size_cut`, nothing run
run "$SQLITE" "$DB" narrow-number

printf '\n=== 5. MySQL: the same two steps in place, then the refusal\n'
if [ -z "${SG_MYSQL_URL:-}" ]; then
    printf '  SG_MYSQL_URL is not set: skipped. Set it to a MySQL of your own, e.g.\n'
    printf '  SG_MYSQL_URL=mysql://user:pw@host:3306/rh sh run.sh\n'
else
    run "$MYSQL" "$SG_MYSQL_URL" change --plan
    run "$MYSQL" "$SG_MYSQL_URL" change --verbose
    run "$MYSQL" "$SG_MYSQL_URL" narrow-string         # expect exit 1: a size reduction
    run "$MYSQL" "$SG_MYSQL_URL" narrow-number         # expect exit 1 as well
    # and the live test's own three files, which are MySQL's own dialect
    run "$MYSQL" "$SG_MYSQL_URL" live-mysql --verbose  # S1, S2, then halt at S3
fi

printf '\n=== 6. the halves no binary reaches: with_size_cut, and the rebuild asserted\n'
cat <<'EOF'
  cd schema_guard && cargo test --features sqlite a_narrower_type_needs_with_size_cut
  cd schema_guard && cargo test --features sqlite \
      what_alter_cannot_do_is_a_rebuild_that_keeps_rows_indexes_triggers_and_columns
  cd schema_guard && cargo test --features sqlite a_rebuild_over_a_row_with_no_parent_is_refused
  cd schema_guard && cargo test --features sqlite a_plan_runs_nothing
  cd schema_guard && SG_MYSQL_URL=mysql://user:pw@host/db cargo test --features mysql \
      --test mysql_samples a_change_is_made_in_place -- --ignored
EOF

printf '\n=== done. To start over: rm -f %s\n' "$DB"
