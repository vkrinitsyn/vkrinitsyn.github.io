-- 04-clean-load: the rows that are in the table and not in the files.
--
-- Run after the schema-only migration and before any clean run. Without these
-- there is nothing for a clean to delete, and the two dry runs print the same
-- statement with the same effect of nothing, which proves neither half.
--
-- The tables are empty at this point, by design: run.sh creates the schema with
-- --etl=skip so that no data file is loaded and, more to the point, no data file
-- is RECORDED. sge skips a data file whose checksum matches the one its history
-- holds (sge/src/dbm_etl.rs, the etl.unchanged branch), so a run that loads the
-- files first makes every later run on the same files a no-op.
--
-- items has a composite key (id, code), so its key list is parenthesised in the
-- generated statement; other has a single-column key and is not. That is the
-- (lb, rb) pair in the source, and it is the easiest thing to get wrong when
-- reading a generated DELETE by eye.

INSERT INTO app.items (id, code, name) VALUES
    (3, 'C', 'not in the file'),
    (4, 'D', 'not in the file either')
ON CONFLICT DO NOTHING;

INSERT INTO app.other (id, label) VALUES
    (2, 'not in the file'),
    (3, 'not in the file either')
ON CONFLICT DO NOTHING;

SELECT 'items' AS t, count(*) FROM app.items
UNION ALL
SELECT 'other', count(*) FROM app.other;
