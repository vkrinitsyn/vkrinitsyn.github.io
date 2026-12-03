-- 02-repeatable: the first pass of a repeatable that is not safe to run again.
--
-- Copied over R1__rr.sql by run.sh. It carries the version and ticket
-- comments the author's rule asks for, and is still wrong - the comment habit
-- is about reading the code version back out of a database, not about
-- idempotence, and the two obligations are separate.
--
-- version 1, ticket DEMO-1

insert into rr_demo.setting (name, value) values ('retries', '3');

insert into rr_demo.audit (note) values ('retries set to 3 by DEMO-1');
