#!/bin/sh
# 16-lite-migrate - the cluster's PostgreSQL schemas deployed into a lite node's own engine.
#
# NOT RUN FOR THE BOOK: the authoring machine has no lite node, no cluster, no MySQL server
# and no built yt-sqlite extension, so no output of any of this is shown.
#
# There are four forms of the same migration and three of them are reachable from a shell.
# All of them need the directory ./migrations, which holds the schemas and the script.
set -u

cd "$(dirname "$0")"

run() { printf '\n$ %s\n' "$*"; "$@"; printf '  -> exit %s\n' "$?"; }

printf '\n=== form 1. the SQLite extension, which needs no service at all\n'
# yt-sqlite built with the lite-migrate feature; the extension file is yt.so, yt.dylib or
# yt.dll. This is the smallest form of the whole subject: one file, one SQL call.
if command -v sqlite3 >/dev/null 2>&1 && [ -n "${YT_EXT:-}" ]; then
    run sqlite3 ./app.db ".load ${YT_EXT}
SELECT yt_migrate('./migrations');
SELECT yt_migrate('./migrations');   -- again: empty, nothing changed"
    run sqlite3 ./app.db ".read read.sql"
else
    printf '  sqlite3 or YT_EXT is missing: skipped. Build the extension and set\n'
    printf '  YT_EXT=/path/to/yt (no extension suffix), e.g.\n'
    printf '  cd yt-cluster-lite/yt-sqlite && cargo build --release --features lite-migrate\n'
fi

printf '\n=== form 2. yt-lite-mysql, the lite node whose store is a MySQL database\n'
if [ -n "${YT_MYSQL_URL:-}" ]; then
    # --once does the schema and stops: no link to a cluster, which is what makes this
    # runnable without one
    run yt-lite-mysql "$YT_MYSQL_URL" --migrate ./migrations --once
    run yt-lite-mysql "$YT_MYSQL_URL" --migrate ./migrations --once   # again: nothing
else
    printf '  YT_MYSQL_URL is not set: skipped. Set it to a MySQL of your own, e.g.\n'
    printf '  YT_MYSQL_URL=mysql://user:pw@host:3306/app sh run.sh\n'
fi

printf '\n=== form 3. yt-lite beside one PostgreSQL, where no mapping runs\n'
# The same directory on the PostgreSQL form, for the contrast: the schemas are already
# PostgreSQL's, so nothing is mapped, nothing is noted, and yt_columns is not written.
#
# yt-lite has no --migrate flag: `migrate` is a SETTING, a key=value line of --file or a
# module-L row of the config table. It has no --once either, so this one starts a service
# and does not return; stop it after the migration lines appear in its log.
if [ -n "${YT_PG_URL:-}" ]; then
    printf 'migrate=%s/migrations\n' "$PWD" > ./lite.cfg
    run yt-lite --db "$YT_PG_URL" --file ./lite.cfg -v
else
    printf '  YT_PG_URL is not set: skipped. yt-lite needs a PostgreSQL with the\n'
    printf '  extension installed and serves it over the unix socket; see\n'
    printf '  yt-cluster-lite/yt-core/README.md. The setting as a config row instead:\n'
    printf "  INSERT INTO yt_config (name, module, value) VALUES ('migrate', 'L', './migrations');\n"
fi

printf '\n=== form 4. inside an application, on Turso: Rust, not a shell\n'
cat <<'EOF'
  let db = turso::Builder::new_local("app.db").build().await?;
  let store = yt_core::turso::Turso::open(&db, "appdb").await?;
  let report = store.migrate_dir(&store, std::path::Path::new("./migrations")).await?;
  for (file, what) in &report.ran { println!("{file}: {what}"); }
  for t in &report.synced { println!("synced: {t}"); }
  for n in &report.notes { println!("note: {n}"); }
EOF

printf '\n=== the assertions, which need no server and no cluster\n'
cat <<'EOF'
  cd yt-cluster-lite && cargo test --features turso \
      a_migration_deploys_the_clusters_schema_and_syncs_its_tables
  cd yt-cluster-lite && cargo test --features turso a_files_md5_is_sges
  cd yt-cluster-lite && YT_MYSQL_URL=mysql://user:pw@host/db cargo test --features mysql \
      --lib on_mysql_a_migration_syncs_up_and_down -- --ignored
EOF

printf '\n=== done. To start over: rm -f app.db\n'
