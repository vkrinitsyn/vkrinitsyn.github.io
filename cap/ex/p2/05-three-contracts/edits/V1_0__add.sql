-- The SAME FILE, edited after it ran. One line added at the end.
--
-- With --checksum=yes (the default) this is SGE-E305 and the migration fails.
-- With --checksum=no it is not an error, and it is not a deployment either:
-- the file is passed over, because the version is already recorded. The
-- second statement never runs under either setting.

ALTER TABLE tc.job ADD COLUMN IF NOT EXISTS lane varchar(8);

INSERT INTO tc.job (name, lane) VALUES ('first', 'a');

INSERT INTO tc.job (name, lane) VALUES ('second', 'b');
