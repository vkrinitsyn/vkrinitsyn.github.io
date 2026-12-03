-- --single-transaction=false
--
-- The opt-out, in the first line, where the reader looks for it: the code
-- reads up to the first SQL line, and a value that is not `false` - or no
-- value at all - means true. So psql runs these three statements one at a
-- time, each committing on its own.
--
-- Statement 2 is written to fail: the column holds nulls, so SET NOT NULL is
-- refused. Statement 1 has already committed by then.
--
-- NONE of the three is guarded. On the next migration this file runs again
-- from the first line - a failed row is logged with ok = false, and the
-- deployed set is read with `and ok` - and statement 1 now fails too, on work
-- this file did itself. It stops EARLIER than it stopped the first time.

ALTER TABLE tc.job ADD COLUMN opt varchar(8);

ALTER TABLE tc.job ALTER COLUMN opt SET NOT NULL;

ALTER TABLE tc.job ADD COLUMN opt2 varchar(8);
