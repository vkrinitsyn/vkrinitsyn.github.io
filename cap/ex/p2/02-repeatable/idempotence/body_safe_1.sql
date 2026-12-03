-- 02-repeatable: the first pass of the same intent, written to be safe.
--
-- Copied over R1__rr.sql by run.sh. The contract the type requires: the SQL
-- is safe to run again, and the body says which version it is.
--
-- version 1, ticket DEMO-1

insert into rr_demo.setting (name, value) values ('retries', '3')
on conflict (name) do update set value = excluded.value;

delete from rr_demo.audit where note like 'retries set to %';
insert into rr_demo.audit (note) values ('retries set to 3 by DEMO-1');
