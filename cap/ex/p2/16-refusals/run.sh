#!/bin/sh
# 16-refusals - the refusal list, and the same schema with each refusal answered.
#
# NOT RUN FOR THE BOOK: the authoring machine has no sge-sqlite, no sge-mysql and no MySQL
# server, so the README shows no refusal list as a transcript. What it shows instead are
# the `refuse:` texts of the mapping files and the two format strings that assemble them.
#
# The binaries are sge 2.4.0's, built with their features:
#
#   cd sge && cargo build --release --features cli,sqlite --bin sge-sqlite
#   cd sge && cargo build --release --features cli,mysql  --bin sge-mysql
#
# Every command below is a --plan, so nothing is written anywhere even when a schema is
# accepted. A plan on a SQLite database that is not there is a plan on an empty in-memory
# one (sge/src/bin_sqlite.rs), so no file is made either.
set -u

SQLITE=${SGE_SQLITE:-sge-sqlite}
MYSQL=${SGE_MYSQL:-sge-mysql}

run() { printf '\n$ %s\n' "$*"; "$@"; printf '  -> exit %s\n' "$?"; }

cd "$(dirname "$0")"

printf '\n=== 1. SQLite: four of the six are refused\n'
# expect exit 1, and a list naming app.orders.id, .placed, .tags and .doc - not .code
# and not .total, which SQLite takes
run "$SQLITE" ./r.db refused --plan

printf '\n=== 2. SQLite: the answered schema plans\n'
run "$SQLITE" ./r.db accepted --plan

printf '\n=== 3. MySQL: all six are refused\n'
if [ -z "${SG_MYSQL_URL:-}" ]; then
    printf '  SG_MYSQL_URL is not set: sections 3 and 4 skipped. Set it to a MySQL of\n'
    printf '  your own, e.g. SG_MYSQL_URL=mysql://user:pw@host:3306/r sh run.sh\n'
else
    # expect exit 1 and six lines; a 5.7 server answers section 4 differently
    run "$MYSQL" "$SG_MYSQL_URL" refused --plan
    printf '\n=== 4. MySQL: the answered schema, whose jsonb needs 5.7.8\n'
    run "$MYSQL" "$SG_MYSQL_URL" accepted --plan
fi

printf '\n=== 5. one refusal at a time, which is how to read a long list\n'
# Each file of refused/ is one table; to see a single refusal on its own, copy one column
# into a directory of its own. The library form needs no binary and no server at all:
cat <<'EOF'
  cd schema_guard && cargo test every_refusal_is_listed_at_once
  cd schema_guard && cargo test what_a_target_would_lose_is_refused_or_said
  cd schema_guard && cargo test a_version_case_goes_before_the_default
  cd schema_guard && cargo test every_cell_of_the_matrix_holds
EOF

printf '\n=== done. Nothing was written: every command above is a plan.\n'
