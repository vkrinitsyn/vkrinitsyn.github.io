-- 02-repeatable: the second pass of the same unsafe repeatable.
--
-- The bytes differ, so the checksum differs, so this runs. Both statements
-- are the same shape as before:
--
--   the keyed insert FAILS on the primary key. The migration fails, the
--   history row is updated with ok false and psql's own words in msg, and
--   the operator finds out at deploy time.
--
--   the unkeyed insert would have SUCCEEDED, leaving two audit rows for one
--   event. In a single transaction it is rolled back with the rest - which
--   is the only thing protecting it, and --version_transaction does not
--   apply to an R file anyway: a P and an R always get the flag.
--
-- Nothing refused this file. There is no lint, no check and no warning: the
-- word idempotence does not appear anywhere in the tool's source, README,
-- man page or documentation.
--
-- version 2, ticket DEMO-2

insert into rr_demo.setting (name, value) values ('retries', '5');

insert into rr_demo.audit (note) values ('retries set to 5 by DEMO-2');
