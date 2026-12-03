--single-transaction=false
-- The same three statements as V1_5__half.sql, with the marker.
--
-- Now the first insert COMMITS and stays committed, the second fails, and the
-- third is never reached. The history row still says `ok` false.
--
-- And then the cost: run the migration again. This file starts at its first
-- line, and the first line is now the statement that fails - so it breaks
-- EARLIER than it did the time before, because what ran before the failure
-- stayed committed. That is why the rule beside the marker is right: a script
-- that gives up its transaction has to be re-runnable.
--
-- Being re-runnable here means `insert ... on conflict do nothing`, or a
-- guard. The author's article's own example of how has the clause backwards -
-- it adds IF NOT EXISTS to a DROP, where PostgreSQL's clause is IF EXISTS.
--
-- That a failed script runs again is TESTED. What it costs is stated only in
-- the article, and nothing here is run, so nothing here shows it.

insert into tx.step values (30, 'V1_6, before the failure - this COMMITS');
insert into tx.step values (30, 'V1_6, the failure: duplicate key');
insert into tx.step values (31, 'V1_6, never reached');
