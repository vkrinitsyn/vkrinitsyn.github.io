-- --single-transaction=no
-- The value is compared with exactly the five characters `false`, so =no, =off
-- =FALSE and =0 all mean true. This one is the spelling with a test behind it
-- (sge/src/dbm_log.rs, the unit test's `short.sql` case), so the behaviour is
-- TESTED while documented nowhere.
--
-- And the author's own article recommends `--version_transaction=no`, which
-- works - but only because the KEY is compared for equality with `single`
-- rather than for inequality with `false`.

insert into tx.step values (15, 'V1_4, transaction kept: =no is not =false');
