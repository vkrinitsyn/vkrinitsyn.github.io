-- 16-lite-migrate - what the node holds after the migration, in SQLite's SQL.
--
-- NOT RUN FOR THE BOOK: no output of any of this is shown anywhere in this directory.
-- Run it against the database file a lite node migrated, with the extension loaded if you
-- want yt_info() as well:
--
--   sqlite3 app.db < read.sql
--
-- On a MySQL lite node the same four tables exist with MySQL's types
-- (yt-cluster-lite/yt-core/src/lite.rs) and the quoting differs.

.mode column
.headers on

-- 1. the history: one row a file, keyed by name, its MD5 as base64 - sge's own encoding.
--    A second migration of the same directory changes nothing because these match.
SELECT name, checksum FROM yt_migrations ORDER BY name;

-- 2. the cluster's types, which are the reason the mapping had to exist. `pg` is the
--    PostgreSQL type the schema declared, kept per local table and column, so a value
--    written here goes up with the type the cluster has rather than the one this engine
--    inferred. Written only when the schema's vendor and the node's differ.
SELECT tbl, col, pg FROM yt_columns ORDER BY tbl, col;

-- 3. what is set up to sync: an A row in module A a table, as yt_setup writes one.
--    `s_app.accounts` should be here and `s_app.notes` should not.
SELECT module, name, value FROM yt_config WHERE module = 'A' ORDER BY name;

-- 4. the capture triggers, three a synced table, and the tables the schema made. The
--    migration's own tables are named with their schema in front, quoted.
SELECT type, name, tbl_name FROM sqlite_schema
 WHERE name NOT LIKE 'sqlite_%' ORDER BY tbl_name, type, name;

-- 5. the rows waiting to go up. The seed of V1_1__seed.sql ran before the triggers were
--    made, so it is not here; a row written after the migration is.
SELECT id, tbl, action FROM yt_outbox ORDER BY id;

-- 6. a row written now, which should appear in yt_outbox above on the next read
INSERT INTO "s_app.accounts" (id, name, at) VALUES (2, 'b', '2026-11-19 11:00:00+00');
SELECT id, tbl, action FROM yt_outbox ORDER BY id;

-- 7. and the rows themselves
SELECT id, name, at FROM "s_app.accounts" ORDER BY id;
