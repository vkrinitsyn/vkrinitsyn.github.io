-- V: immutable, runs once, after the schema file of its own version.
--
-- The S file beside this one does NOT declare `lane`, deliberately: absence
-- means unchanged, so nothing here is undone by the next comparison. A column
-- a V script adds and the S file also declares - with or without the
-- constraint the script added - is the round trip, and it is
-- ex/p2/05-round-trip/ rather than this directory's subject.

ALTER TABLE tc.job ADD COLUMN IF NOT EXISTS lane varchar(8);

INSERT INTO tc.job (name, lane) VALUES ('first', 'a');
